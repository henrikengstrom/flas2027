import Foundation
import Observation
import SwiftData
import FlasCore

/// Wires the app together: profile, trainer, Health and the session engine.
@MainActor
@Observable
final class AppModel {
    let profiles: ProfileStore
    let trainer: any TrainerLink
    let health: HealthProfileReader
    let engine: SessionEngine
    let ramp: RampEngine
    let intervals: IntervalEngine
    let container: ModelContainer
    let simulated: Bool

    init() {
        let process = ProcessInfo.processInfo
        // The watch simulator has no Bluetooth: always simulate there.
        let simulated = process.environment["SIMULATOR_DEVICE_NAME"] != nil
            || process.arguments.contains("-FlasSimulatedTrainer")
        self.simulated = simulated
        let options = SimulationOptions(arguments: process.arguments)
        let tick = Duration.seconds(1) / options.speed
        profiles = ProfileStore()
        if simulated {
            let simulator = SimulatedTrainer(stepInterval: tick)
            simulator.capacityWatts = options.capacityWatts
            simulator.hidesCadence = process.arguments.contains("-FlasSimNoCadence")
            trainer = simulator
        } else {
            trainer = BluetoothTrainer()
        }
        health = HealthProfileReader()
        do {
            container = try ModelContainer(for: SessionRecord.self)
        } catch {
            // History is a convenience; never block a ride on it.
            container = try! ModelContainer(for: SessionRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        engine = SessionEngine(trainer: trainer, profiles: profiles, container: container, health: health,
                               simulated: simulated, tickInterval: tick)
        ramp = RampEngine(trainer: trainer, profiles: profiles, health: health, simulated: simulated, tickInterval: tick)
        intervals = IntervalEngine(trainer: trainer, profiles: profiles, health: health, simulated: simulated, tickInterval: tick)
        autoWorkout = simulated ? options.autoWorkout : nil
        autoStartMinutes = simulated ? options.autoStartMinutes : nil
        autoRamp = simulated && options.autoRamp
    }

    /// Set by `-FlasAutoRamp` in the simulator: run a ramp test without touching the screen.
    let autoRamp: Bool

    /// Set by `-FlasAutoWorkout <id>` in the simulator: ride an interval workout unattended.
    let autoWorkout: IntervalWorkout?

    /// Busy with a ride, a test or a workout: the others can't start.
    var isBusy: Bool { engine.stage != .idle || ramp.stage != .idle || intervals.stage != .idle }

    /// Set by `-FlasAutoStart <minutes>` in the simulator: ride without touching the screen.
    let autoStartMinutes: Int?

    /// Seeds the example rider if there is none and starts a ride.
    func autoStart() async {
        if autoRamp, !isBusy {
            if profiles.profile == nil { profiles.profile = .example }
            profiles.firstRunDone = true
            ramp.start()
            return
        }
        if let autoWorkout, !isBusy {
            if profiles.profile == nil { profiles.profile = .example }
            profiles.firstRunDone = true
            intervals.autoAnswer = true
            let level = profiles.progress(for: autoWorkout)?.level ?? 1
            intervals.start(autoWorkout, level: level, easy: false)
            return
        }
        guard let minutes = autoStartMinutes, !engine.isRunning, engine.summary == nil else { return }
        if profiles.profile == nil { profiles.profile = .example }
        profiles.firstRunDone = true
        await engine.start(plan: SessionPlan(durationSeconds: Double(minutes) * 60, position: profiles.settings.position))
    }
}

/// Simulator-only launch arguments for unattended runs and screenshots.
struct SimulationOptions {
    /// `-FlasSpeed <n>`: n session seconds per wall second (1…60).
    var speed: Double = 1
    var autoStartMinutes: Int?
    var autoRamp = false
    var autoWorkout: IntervalWorkout?
    /// `-FlasSimCapacity <watts>`: the simulated rider's limit in a ramp test.
    var capacityWatts: Double = 320

    init(arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        if let text = value(after: "-FlasSpeed"), let speed = Double(text) { self.speed = min(max(speed, 1), 60) }
        if let text = value(after: "-FlasAutoStart"), let minutes = Int(text) { autoStartMinutes = minutes }
        autoRamp = arguments.contains("-FlasAutoRamp")
        if let text = value(after: "-FlasAutoWorkout") { autoWorkout = IntervalWorkout(rawValue: text) }
        if let text = value(after: "-FlasSimCapacity"), let watts = Double(text) { capacityWatts = watts }
    }
}
