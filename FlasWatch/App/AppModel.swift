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
        trainer = simulated ? SimulatedTrainer(stepInterval: tick) : BluetoothTrainer()
        health = HealthProfileReader()
        do {
            container = try ModelContainer(for: SessionRecord.self)
        } catch {
            // History is a convenience; never block a ride on it.
            container = try! ModelContainer(for: SessionRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        engine = SessionEngine(trainer: trainer, profiles: profiles, container: container, health: health,
                               simulated: simulated, tickInterval: tick)
        autoStartMinutes = simulated ? options.autoStartMinutes : nil
    }

    /// Set by `-FlasAutoStart <minutes>` in the simulator: ride without touching the screen.
    let autoStartMinutes: Int?

    /// Seeds the example rider if there is none and starts a ride.
    func autoStart() async {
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

    init(arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        if let text = value(after: "-FlasSpeed"), let speed = Double(text) { self.speed = min(max(speed, 1), 60) }
        if let text = value(after: "-FlasAutoStart"), let minutes = Int(text) { autoStartMinutes = minutes }
    }
}
