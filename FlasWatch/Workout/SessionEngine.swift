import Foundation
import HealthKit
import Observation
import os
import SwiftData
import WatchKit
import FlasCore

/// Runs a ride: the HealthKit workout (which keeps the app alive wrist-down and
/// the Bluetooth link up), a 1 Hz tick into `ZoneSession`, ERG targets to the
/// trainer, haptics, and Health samples.
private let log = Logger(subsystem: "app.flas.watch", category: "session")

@MainActor
@Observable
final class SessionEngine: NSObject {
    private(set) var snapshot: SessionSnapshot?
    private(set) var summary: SessionSummary?
    private(set) var isRunning = false
    private(set) var isPaused = false
    /// Warm-up step whose talk-test question is on screen.
    var pendingTalkTest: Int?
    private(set) var errorMessage: String?
    /// Total kcal at the end of each minute, for the Burn chart.
    private(set) var burnHistory: [Double] = []
    /// When the current snapshot arrived, so the elapsed clock can run between ticks.
    private(set) var snapshotDate: Date?
    /// Zone 2 power of the last ride that had one, for the Engine screen.
    private(set) var previousZone2Power: Double?

    @ObservationIgnored let trainer: any TrainerLink
    @ObservationIgnored private let profiles: ProfileStore
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let health: HealthProfileReader
    @ObservationIgnored private let simulated: Bool

    @ObservationIgnored private var session: ZoneSession?
    @ObservationIgnored private var workout: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    /// True once the builder is collecting; Health samples wait until then.
    @ObservationIgnored private var collecting = false
    @ObservationIgnored private var heartSource: HeartRateSource = LiveHeartRate()
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var activeSeconds = 0.0
    @ObservationIgnored private var calorieMode: CalorieMode = .shadow
    @ObservationIgnored private var pendingPower: [Double] = []
    @ObservationIgnored private var pendingCadence: [Double] = []
    @ObservationIgnored private var lastSampleDate = Date.now
    @ObservationIgnored private var kcalAtLastSample = (total: 0.0, active: 0.0)

    /// Samples go to Health in blocks of this many seconds.
    static let sampleInterval = 10

    /// Wall time per session second: one second, except in a sped-up simulation.
    @ObservationIgnored private let tickInterval: Duration

    init(trainer: any TrainerLink, profiles: ProfileStore, container: ModelContainer, health: HealthProfileReader,
         simulated: Bool, tickInterval: Duration = .seconds(1)) {
        self.trainer = trainer
        self.profiles = profiles
        self.container = container
        self.health = health
        self.simulated = simulated
        self.tickInterval = simulated ? tickInterval : .seconds(1)
    }

    // MARK: - Control

    func start(plan: SessionPlan) async {
        guard !isRunning, var profile = profiles.profile else {
            log.error("start refused: running=\(self.isRunning) profile=\(self.profiles.profile != nil)")
            return
        }
        log.info("start \(Int(plan.durationSeconds)) s")
        errorMessage = nil
        summary = nil
        if !simulated, let mass = await health.latestMass() {
            profile.massKg = mass
            profiles.profile = profile
        }
        let startDate = Date.now
        previousZone2Power = lastZone2Power()
        session = ZoneSession(plan: plan, profile: profile, learned: profiles.learned,
                              trainerRange: trainer.powerRange, startDate: startDate)
        calorieMode = profiles.settings.calorieMode
        activeSeconds = 0
        burnHistory = [0]
        pendingPower = []
        pendingCadence = []
        kcalAtLastSample = (0, 0)
        lastSampleDate = startDate
        heartSource = simulated ? SimulatedHeartRate() : LiveHeartRate()
        trainer.start()

        // The ride never waits on HealthKit: a missing authorization or a slow
        // health daemon would otherwise leave Start doing nothing.
        isRunning = true
        isPaused = false
        collecting = false
        startTicking()
        log.info("ticking")
        Task { await startWorkout(at: startDate) }
    }

    func pause() {
        guard isRunning, !isPaused else { return }
        isPaused = true
        workout?.pause()
        // Let the legs off: the trainer's lowest target until resumed.
        trainer.setTargetPower(trainer.powerRange?.minimum ?? 0)
    }

    func resume() {
        guard isRunning, isPaused else { return }
        isPaused = false
        workout?.resume()
        if let watts = snapshot?.targetWatts { trainer.setTargetPower(watts) }
    }

    func end() async {
        guard isRunning, var session else { return }
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
        isPaused = false
        var finished = session.end(at: activeSeconds)
        self.session = session
        flushSamples(force: true)
        finished.appleKcal = await finishWorkout(summary: finished)
        trainer.releaseControl()

        let id = UUID()
        let traceName = (try? TraceStore.write(session.trace, id: id)) ?? ""
        let context = container.mainContext
        context.insert(SessionRecord(id: id, summary: finished, traceFile: traceName))
        try? context.save()
        profiles.learned = session.updatedLearnedValues()
        summary = finished
    }

    private func lastZone2Power() -> Double? {
        var descriptor = FetchDescriptor<SessionRecord>(sortBy: [SortDescriptor(\.startDate, order: .reverse)])
        descriptor.fetchLimit = 20
        let records = (try? container.mainContext.fetch(descriptor)) ?? []
        return records.lazy.compactMap { $0.summary?.zone2Power }.first
    }

    /// Throws away the finished summary once the rider has seen it.
    func clearSummary() {
        summary = nil
        snapshot = nil
    }

    func nudge(steps: Int) {
        session?.nudge(steps: steps)
    }

    func setMode(_ mode: HoldMode) {
        session?.setMode(mode)
    }

    func answerTalkTest(passed: Bool) {
        if let step = pendingTalkTest { session?.recordTalkTest(step: step, passed: passed) }
        pendingTalkTest = nil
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
                if !self.isPaused { await self.tickOnce() }
            }
        }
    }

    private func tickOnce() async {
        guard var session else { return }
        let now = Date.now
        let controlling = trainer.state.isControlling
        let fresh = trainer.reading.map { now.timeIntervalSince($0.at) <= 3 } ?? false
        let power = controlling && fresh ? trainer.reading?.power.map(Double.init) : nil
        let cadence = controlling && fresh ? trainer.reading?.cadence : nil
        let hr = heartSource.reading(power: power ?? 0, at: now)

        let snap = session.tick(SecondInput(t: activeSeconds, power: power, cadence: cadence,
                                            heartRate: hr, trainerConnected: controlling))
        self.session = session
        activeSeconds += 1

        if snap.phase != .finished, trainer.targetWatts != snap.targetWatts {
            trainer.setTargetPower(snap.targetWatts)
        }
        react(to: snap.events, phase: snap.phase)
        if let power { pendingPower.append(power) }
        if let cadence { pendingCadence.append(cadence) }
        if Int(activeSeconds) % 60 == 0 { burnHistory.append(snap.totalKcal) }
        snapshot = snap
        snapshotDate = now
        flushSamples(force: false)

        if snap.elapsed + 1 >= snap.duration {
            await end()
        }
    }

    private func react(to events: [SessionEvent], phase: Phase) {
        let device = WKInterfaceDevice.current()
        var haptic: WKHapticType?
        for event in events {
            switch event {
            case .powerChanged where phase == .hold:
                haptic = haptic ?? .click                 // one tap: the controller moved the trainer
            case .leftZone:
                if haptic != .failure { haptic = .notification } // two taps: left the zone
            case .guardRaised:
                haptic = .failure                        // long buzz: a guard acted
            case .talkTestDue(let step):
                pendingTalkTest = step
                haptic = haptic ?? .click
            default:
                break
            }
        }
        if let haptic { device.play(haptic) }
    }

    // MARK: - HealthKit

    private func startWorkout(at date: Date) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        if !simulated { try? await health.requestAuthorization() }
        guard isRunning else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .cycling
        configuration.locationType = .indoor
        do {
            let workout = try HKWorkoutSession(healthStore: health.store, configuration: configuration)
            let builder = workout.associatedWorkoutBuilder()
            let source = HKLiveWorkoutDataSource(healthStore: health.store, workoutConfiguration: configuration)
            if calorieMode == .takeover {
                source.disableCollection(for: HKQuantityType(.activeEnergyBurned))
                source.disableCollection(for: HKQuantityType(.basalEnergyBurned))
            }
            builder.dataSource = source
            workout.delegate = self
            builder.delegate = self
            self.workout = workout
            self.builder = builder
            workout.startActivity(with: date)
            log.info("workout activity started; beginning collection")
            try await builder.beginCollection(at: date)
            if isRunning, self.builder === builder {
                collecting = true
                log.info("collecting")
            }
        } catch {
            log.error("workout failed: \(error.localizedDescription)")
            errorMessage = "Workout could not start: \(error.localizedDescription)"
        }
    }

    /// Ends the workout and returns Apple's own total (active + basal) in shadow mode.
    private func finishWorkout(summary: SessionSummary) async -> Double? {
        guard let workout, let builder, collecting else {
            // Collection never began: close the session and keep the ride.
            workout?.end()
            self.workout = nil
            self.builder = nil
            return nil
        }
        collecting = false
        workout.end()
        let end = Date.now
        do {
            try await builder.endCollection(at: end)
            try await builder.addMetadata([
                "FlasTotalKcal": summary.totalKcal,
                "FlasActiveKcal": summary.activeKcal,
                "FlasWahooKcal": summary.wahooKcal,
                "FlasBand": summary.band,
                "FlasCalorieMode": calorieMode.rawValue,
            ])
            var apple: Double?
            if calorieMode == .shadow {
                let kcal = HKUnit.kilocalorie()
                let active = builder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: kcal)
                let basal = builder.statistics(for: HKQuantityType(.basalEnergyBurned))?.sumQuantity()?.doubleValue(for: kcal)
                if let active { apple = active + (basal ?? 0) }
            }
            _ = try await builder.finishWorkout()
            self.workout = nil
            self.builder = nil
            return apple
        } catch {
            errorMessage = "Workout could not be saved: \(error.localizedDescription)"
            self.workout = nil
            self.builder = nil
            return nil
        }
    }

    /// Every 10 s: cycling power and cadence; in takeover mode also Flås's energy.
    private func flushSamples(force: Bool) {
        guard collecting, let builder, let snapshot else { return }
        let now = Date.now
        guard force || pendingPower.count >= Self.sampleInterval || pendingCadence.count >= Self.sampleInterval else { return }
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
        if calorieMode == .takeover {
            let active = snapshot.activeKcal - kcalAtLastSample.active
            let basal = (snapshot.totalKcal - snapshot.activeKcal) - (kcalAtLastSample.total - kcalAtLastSample.active)
            if active > 0 {
                samples.append(HKQuantitySample(type: HKQuantityType(.activeEnergyBurned),
                                                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: active), start: start, end: now))
            }
            if basal > 0 {
                samples.append(HKQuantitySample(type: HKQuantityType(.basalEnergyBurned),
                                                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: basal), start: start, end: now))
            }
        }
        kcalAtLastSample = (snapshot.totalKcal, snapshot.activeKcal)
        lastSampleDate = now
        pendingPower.removeAll()
        pendingCadence.removeAll()
        guard !samples.isEmpty else { return }
        builder.add(samples) { _, _ in }
    }

    fileprivate func heartRateArrived(bpm: Double, at date: Date) {
        (heartSource as? LiveHeartRate)?.update(bpm: bpm, at: date)
    }

    fileprivate func workoutFailed(_ message: String) {
        errorMessage = message
    }
}

extension SessionEngine: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartRate = HKQuantityType(.heartRate)
        guard collectedTypes.contains(heartRate),
              let quantity = workoutBuilder.statistics(for: heartRate)?.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let date = workoutBuilder.statistics(for: heartRate)?.mostRecentQuantityDateInterval()?.end ?? .now
        Task { @MainActor [weak self] in self?.heartRateArrived(bpm: bpm, at: date) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

extension SessionEngine: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in self?.workoutFailed("Workout error: \(message)") }
    }
}
