import Foundation
import HealthKit
import Observation
import os
import WatchKit
import FlasCore

private let log = Logger(subsystem: "app.flas.watch", category: "ramp")

/// How a ramp test ended.
enum RampOutcome: Equatable {
    case measured(RampResult)
    /// Stopped before a minute of ramp: nothing to measure.
    case tooShort
}

/// Runs a ramp test: a 1 Hz tick into `RampTest`, its targets to the trainer,
/// and a Health cycling workout through `WorkoutRecorder`.
@MainActor
@Observable
final class RampEngine {
    enum Stage { case idle, running, ending }
    private(set) var stage: Stage = .idle
    private(set) var snapshot: RampSnapshot?
    /// Shown until the rider closes it.
    private(set) var outcome: RampOutcome?
    var errorMessage: String?
    /// The last result's VO2 max reached Health.
    private(set) var savedToHealth = false

    @ObservationIgnored let trainer: any TrainerLink
    @ObservationIgnored private let profiles: ProfileStore
    @ObservationIgnored private let health: HealthProfileReader
    @ObservationIgnored private let simulated: Bool
    @ObservationIgnored private let tickInterval: Duration

    @ObservationIgnored private var test: RampTest?
    @ObservationIgnored private var recorder: WorkoutRecorder?
    @ObservationIgnored private var heartSource: HeartRateSource = LiveHeartRate()
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var activeSeconds = 0.0
    @ObservationIgnored private var linkWatch = LinkWatch()
    @ObservationIgnored private var cadenceWatch = CadenceWatch()
    @ObservationIgnored private var lastLowSeconds = 0
    @ObservationIgnored private var startDate = Date.now
    @ObservationIgnored private var pendingPower: [Double] = []
    @ObservationIgnored private var pendingCadence: [Double] = []
    @ObservationIgnored private var lastSampleDate = Date.now

    init(trainer: any TrainerLink, profiles: ProfileStore, health: HealthProfileReader,
         simulated: Bool, tickInterval: Duration = .seconds(1)) {
        self.trainer = trainer
        self.profiles = profiles
        self.health = health
        self.simulated = simulated
        self.tickInterval = simulated ? tickInterval : .seconds(1)
    }

    var isRunning: Bool { stage == .running }

    // MARK: - Control

    func start() {
        guard stage == .idle, let profile = profiles.profile, let startWatts = profiles.rampStartWatts else {
            log.error("ramp start refused")
            return
        }
        log.info("ramp start at \(startWatts) W")
        outcome = nil
        errorMessage = nil
        savedToHealth = false
        test = RampTest(startWatts: startWatts, profile: profile)
        activeSeconds = 0
        linkWatch = LinkWatch()
        cadenceWatch = CadenceWatch()
        lastLowSeconds = 0
        startDate = .now
        lastSampleDate = startDate
        pendingPower = []
        pendingCadence = []
        heartSource = simulated ? SimulatedHeartRate() : LiveHeartRate()
        snapshot = nil
        stage = .running
        trainer.start()
        trainer.setTargetPower(startWatts)

        // Nothing waits on HealthKit: the workout and the weight arrive when they do.
        let recorder = makeRecorder()
        self.recorder = recorder
        let date = startDate
        Task { await startWorkout(recorder, at: date) }
        if !simulated {
            Task { [weak self] in
                guard let kg = await self?.health.latestMass(), let self, self.isRunning,
                      self.test?.phase == .warmUp else { return }
                self.test?.profile.massKg = kg
            }
        }
        startTicking()
        if !simulated {
            Task { [weak self, weak recorder] in
                try? await Task.sleep(for: .seconds(15))
                guard let self, self.isRunning, self.recorder === recorder,
                      !(recorder?.collecting ?? false) else { return }
                self.errorMessage = "Health workout isn't running. Keep your wrist up: the watch may pause Flås and the test."
            }
        }
    }

    /// Stop: in the ramp it ends the test and starts the cool-down; in the
    /// warm-up or cool-down it ends the session.
    /// `seen` is the phase on screen when the rider tapped: if it has moved on
    /// since (a confirmation was open), the tap is ignored.
    func stop(seen: RampPhase? = nil) {
        guard isRunning, var test else { return }
        if let seen, seen != test.phase { return }
        test.stop(at: activeSeconds)
        self.test = test
        log.info("stop in \(test.phase.rawValue)")
        WKInterfaceDevice.current().play(.stop)
        if test.phase == .finished { Task { await finish() } }
    }

    func closeOutcome() {
        outcome = nil
        snapshot = nil
    }

    // MARK: - Ticking

    private func startTicking() {
        tickTask = Task { @MainActor [weak self] in
            let clock = ContinuousClock()
            var next = clock.now
            let interval = self?.tickInterval ?? .seconds(1)
            while !Task.isCancelled {
                next = next.advanced(by: interval)
                try? await Task.sleep(until: next, clock: clock)
                guard let self, !Task.isCancelled else { return }
                // Suspended by the system: don't replay the gap as a burst of
                // ticks, which would credit targets the rider never rode.
                let behind = clock.now - next
                if behind > max(interval * 2, .seconds(2)) {
                    log.error("ticks resumed \(String(describing: behind)) late; skipping the gap")
                    self.errorMessage = "The watch paused Flås for \(Int(behind.components.seconds)) s. The trainer held its load meanwhile."
                    next = clock.now
                }
                await self.tickOnce()
            }
        }
    }

    private func tickOnce() async {
        guard isRunning, var test else { return }
        let now = Date.now
        let controlling = trainer.state.isControlling
        let fresh = trainer.reading.map { now.timeIntervalSince($0.at) <= 3 } ?? false
        let power = controlling && fresh ? trainer.reading?.power.map(Double.init) : nil
        let cadence = controlling && fresh ? trainer.reading?.cadence : nil
        let hr = heartSource.reading(power: power ?? 0, at: now)

        let snap = test.tick(SecondInput(t: activeSeconds, power: power, cadence: cadence,
                                         heartRate: hr, trainerConnected: controlling))
        self.test = test
        activeSeconds += 1
        snapshot = snap

        if snap.phase != .finished, trainer.targetWatts != snap.targetWatts {
            trainer.setTargetPower(snap.targetWatts)
        }
        if snap.phaseChanged {
            log.info("phase \(snap.phase.rawValue) at \(Int(snap.elapsed)) s, peak \(snap.peakWatts ?? 0) W")
            let haptic: WKHapticType = switch snap.phase {
            case .ramp: .start
            case .finished: .success
            case .warmUp, .coolDown: .stop
            }
            WKInterfaceDevice.current().play(haptic)
        } else if snap.phase == .ramp, snap.lowCadenceSeconds > lastLowSeconds {
            // Under 60 rpm: a strong tap each second of the countdown to the end.
            WKInterfaceDevice.current().play(.notification)
        }
        lastLowSeconds = snap.lowCadenceSeconds
        if let link = linkWatch.update(connected: controlling) {
            // Long buzz when the trainer is gone, a happy one when it's back.
            log.info("trainer link \(link == .lost ? "lost" : "back")")
            WKInterfaceDevice.current().play(link == .lost ? .failure : .success)
        }
        if cadenceWatch.update(power: power, cadence: cadence) {
            errorMessage = "No cadence from the trainer. Tap Stop yourself when you can't hold 60 rpm."
        }
        if let power { pendingPower.append(power) }
        if let cadence { pendingCadence.append(cadence) }
        flushSamples(force: false)
        if snap.phase == .finished { await finish() }
    }

    // MARK: - Ending

    private func finish() async {
        guard stage == .running, let test else { return }
        stage = .ending
        tickTask?.cancel()
        tickTask = nil
        // Legs first: let go of the trainer before any HealthKit work.
        trainer.releaseControl()
        flushSamples(force: true)

        let result = test.result(date: startDate)
        if let result {
            profiles.rampResults.append(result)
            outcome = .measured(result)
            log.info("ramp result: \(result.peakWatts) W, VO2 max \(result.estimate.mlPerKgMin, format: .fixed(precision: 1))")
        } else {
            outcome = .tooShort
            log.info("ramp too short for a result")
        }
        let recorder = self.recorder
        self.recorder = nil
        self.test = nil
        stage = .idle

        // VO2 max goes to Health only when the rider asked for it, and before
        // the workout save, which can stall.
        let saveVO2 = profiles.settings.saveVO2MaxToHealth
        if let result, saveVO2 {
            do {
                try await health.saveVO2Max(result)
                if outcome == .measured(result) { savedToHealth = true }
            } catch {
                errorMessage = "VO2 max could not be saved to Health: \(error.localizedDescription)"
            }
        }
        var metadata: [String: Any] = ["FlasRampProtocol": RampProtocol.version]
        if let result {
            metadata["FlasRampPeakWatts"] = result.peakWatts
            if saveVO2 {
                metadata["FlasVO2Max"] = result.estimate.mlPerKgMin
                metadata["FlasVO2MaxFormula"] = result.estimate.formula
            }
        }
        do {
            _ = try await recorder?.finish(metadata: metadata) { _ -> Bool? in nil }
        } catch {
            errorMessage = "Workout could not be saved: \(error.localizedDescription)"
        }
    }

    // MARK: - Health

    private func makeRecorder() -> WorkoutRecorder {
        let recorder = WorkoutRecorder(health: health)
        recorder.onHeartRate = { [weak self, weak recorder] bpm, date in
            guard let self, self.recorder === recorder else { return }
            (self.heartSource as? LiveHeartRate)?.update(bpm: bpm, at: date)
        }
        recorder.onFailure = { [weak self, weak recorder] message in
            guard let self, self.recorder === recorder else { return }
            self.errorMessage = message
        }
        recorder.onSystemEnd = { [weak self, weak recorder] in
            guard let self, self.isRunning, self.recorder === recorder else { return }
            self.errorMessage = "The watch ended the workout, so Flås ended the test."
            // End the ramp (if in it), then the cool-down: the test is over.
            while let phase = self.test?.phase, phase != .finished { self.test?.stop(at: self.activeSeconds) }
            Task { await self.finish() }
        }
        return recorder
    }

    private func startWorkout(_ recorder: WorkoutRecorder, at date: Date) async {
        do {
            try await recorder.start(at: date, collectEnergy: true)
        } catch {
            log.error("workout failed: \(error.localizedDescription)")
            if self.recorder === recorder { errorMessage = SessionEngine.workoutError(error) }
        }
    }

    /// Every 10 s: cycling power and cadence to Health.
    private func flushSamples(force: Bool) {
        guard let recorder, recorder.collecting else { return }
        guard force || pendingPower.count >= SessionEngine.sampleInterval
                || pendingCadence.count >= SessionEngine.sampleInterval else { return }
        let now = Date.now
        let start = lastSampleDate
        guard now > start else { return }
        var samples: [HKSample] = []
        if !pendingPower.isEmpty {
            let watts = pendingPower.reduce(0, +) / Double(pendingPower.count)
            samples.append(HKQuantitySample(type: HKQuantityType(.cyclingPower),
                                            quantity: HKQuantity(unit: .watt(), doubleValue: watts), start: start, end: now))
        }
        if !pendingCadence.isEmpty {
            let rpm = pendingCadence.reduce(0, +) / Double(pendingCadence.count)
            samples.append(HKQuantitySample(type: HKQuantityType(.cyclingCadence),
                                            quantity: HKQuantity(unit: .count().unitDivided(by: .minute()), doubleValue: rpm),
                                            start: start, end: now))
        }
        lastSampleDate = now
        pendingPower.removeAll()
        pendingCadence.removeAll()
        recorder.add(samples)
    }
}
