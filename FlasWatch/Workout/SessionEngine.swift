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
    /// Where the ride is in its life. Only `idle` accepts Start.
    enum Stage { case idle, starting, running, ending }
    private(set) var stage: Stage = .idle
    var isRunning: Bool { stage == .running }
    private(set) var isPaused = false
    /// Warm-up step whose talk-test question is on screen.
    var pendingTalkTest: Int?
    var errorMessage: String?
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
    /// This ride's Health workout; a new one each ride.
    @ObservationIgnored private var recorder: WorkoutRecorder?
    @ObservationIgnored private var heartSource: HeartRateSource = LiveHeartRate()
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var activeSeconds = 0.0
    @ObservationIgnored private var linkWatch = LinkWatch()
    @ObservationIgnored private var cadenceWatch = CadenceWatch()
    @ObservationIgnored private var calorieMode: CalorieMode = .shadow
    @ObservationIgnored private var pendingPower: [Double] = []
    @ObservationIgnored private var pendingCadence: [Double] = []
    @ObservationIgnored private var lastSampleDate = Date.now
    @ObservationIgnored private var kcalAtLastSample = (total: 0.0, active: 0.0)
    /// This ride's id: its trace file, checkpoint and history record share it.
    @ObservationIgnored private var rideID = UUID()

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
        guard stage == .idle, var profile = profiles.profile else {
            log.error("start refused: stage=\(String(describing: self.stage)) profile=\(self.profiles.profile != nil)")
            return
        }
        stage = .starting
        log.info("start \(Int(plan.durationSeconds)) s")
        errorMessage = nil
        summary = nil
        if !simulated, let mass = await health.latestMass() {
            profile.massKg = mass
            profiles.profile = profile
        }
        let startDate = Date.now
        rideID = UUID()
        previousZone2Power = lastZone2Power()
        session = ZoneSession(plan: plan, profile: profile, learned: profiles.learned,
                              trainerRange: trainer.powerRange, startDate: startDate)
        calorieMode = profiles.settings.calorieMode
        activeSeconds = 0
        linkWatch = LinkWatch()
        cadenceWatch = CadenceWatch()
        burnHistory = [0]
        pendingPower = []
        pendingCadence = []
        kcalAtLastSample = (0, 0)
        lastSampleDate = startDate
        heartSource = simulated ? SimulatedHeartRate() : LiveHeartRate()
        trainer.start()

        // The ride never waits on HealthKit: a missing authorization or a slow
        // health daemon would otherwise leave Start doing nothing.
        stage = .running
        isPaused = false
        let recorder = makeRecorder()
        self.recorder = recorder
        startTicking()
        log.info("ticking")
        Task { await startWorkout(recorder, at: startDate) }
        if !simulated {
            let id = rideID
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(15))
                guard let self, self.isRunning, self.rideID == id, !(self.recorder?.collecting ?? false) else { return }
                self.errorMessage = "Health workout isn't running. The watch may pause Flås when your wrist is down."
            }
        }
    }

    func pause() {
        guard isRunning, !isPaused else { return }
        isPaused = true
        recorder?.pause()
        // Let the legs off: the trainer's lowest target until resumed.
        trainer.setTargetPower(trainer.powerRange?.minimum ?? 0)
    }

    func resume() {
        guard isRunning, isPaused else { return }
        isPaused = false
        recorder?.resume()
        if let watts = snapshot?.targetWatts { trainer.setTargetPower(watts) }
    }

    func end() async {
        guard stage == .running, var session else { return }
        stage = .ending
        tickTask?.cancel()
        tickTask = nil
        isPaused = false
        let finished = session.end(at: activeSeconds)
        self.session = session

        // Legs and data first: free the trainer and save the ride before any
        // HealthKit work, which can stall.
        trainer.releaseControl()
        let id = rideID
        let traceName = (try? TraceStore.write(session.trace, id: id)) ?? ""
        let context = container.mainContext
        let record = SessionRecord(id: id, summary: finished, traceFile: traceName)
        context.insert(record)
        try? context.save()
        Checkpoint.clear()
        profiles.learned = session.updatedLearnedValues()

        flushSamples(force: true)
        let recorder = self.recorder
        self.recorder = nil
        summary = finished
        stage = .idle
        log.info("ride saved; finishing workout")

        // The workout belongs to this ride only, so a new ride started meanwhile is untouched.
        if let apple = await finishWorkout(recorder,
                                           summary: finished, calorieMode: calorieMode) {
            record.summaryJSON = (try? JSONEncoder().encode({ var s = finished; s.appleKcal = apple; return s }())) ?? record.summaryJSON
            try? context.save()
            if summary?.startDate == finished.startDate { summary?.appleKcal = apple }
        }
    }

    /// A ride the app never got to end (crash, killed, battery): its last
    /// checkpoint goes into history.
    func recoverUnfinishedRide() {
        guard stage == .idle, let checkpoint = Checkpoint.load() else { return }
        let context = container.mainContext
        let id = checkpoint.id
        let existing = (try? context.fetch(FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.id == id }))) ?? []
        if existing.isEmpty {
            context.insert(SessionRecord(id: id, summary: checkpoint.summary, traceFile: checkpoint.traceFile))
            try? context.save()
            log.info("recovered an unfinished ride of \(Int(checkpoint.summary.elapsed)) s")
        }
        Checkpoint.clear()
    }

    /// Once a minute: what `end()` would save, so a lost app loses at most a minute.
    private func writeCheckpoint() {
        guard var copy = session else { return }
        let summary = copy.end(at: activeSeconds)
        let traceName = (try? TraceStore.write(copy.trace, id: rideID)) ?? ""
        Checkpoint.save(Checkpoint(id: rideID, summary: summary, traceFile: traceName))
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
                // Suspended by the system: don't replay the gap as a burst of ticks on
                // stale readings. The ride carries on from now, as after a pause.
                let behind = clock.now - next
                if behind > max(interval * 2, .seconds(2)) {
                    log.error("ticks resumed \(String(describing: behind)) late; skipping the gap")
                    self.errorMessage = "The watch paused Flås for \(Int(behind.components.seconds)) s."
                    next = clock.now
                }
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
        if let link = linkWatch.update(connected: controlling) {
            // Long buzz when the trainer is gone, a happy one when it's back.
            log.info("trainer link \(link == .lost ? "lost" : "back")")
            WKInterfaceDevice.current().play(link == .lost ? .failure : .success)
        }
        if cadenceWatch.update(power: power, cadence: cadence) {
            errorMessage = "No cadence from the trainer, so Flås can't ease off if your legs slow down. You can add a sensor in Settings."
        }
        if let power { pendingPower.append(power) }
        if let cadence { pendingCadence.append(cadence) }
        if Int(activeSeconds) % 60 == 0 {
            burnHistory.append(snap.totalKcal)
            writeCheckpoint()
        }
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
            case .phaseChanged(let next) where haptic != .failure:
                // Hold starts, cool-down starts, ride done: stronger than a power tap.
                switch next {
                case .hold: haptic = .start
                case .coolDown: haptic = .stop
                case .finished: haptic = .success
                case .warmUp: break
                }
            default:
                break
            }
        }
        if let haptic { device.play(haptic) }
    }

    // MARK: - HealthKit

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
            log.error("workout ended by the system; ending the ride")
            self.errorMessage = "The watch ended the workout, so Flås ended the ride."
            Task { await self.end() }
        }
        return recorder
    }

    private func startWorkout(_ recorder: WorkoutRecorder, at date: Date) async {
        do {
            try await recorder.start(at: date, collectEnergy: calorieMode != .takeover)
        } catch {
            log.error("workout failed: \(error.localizedDescription)")
            if self.recorder === recorder { errorMessage = Self.workoutError(error) }
        }
    }

    /// Words a rider can act on; the ride itself carries on either way.
    static func workoutError(_ error: Error) -> String {
        if let error = error as? HKError,
           error.code == .errorAuthorizationDenied || error.code == .errorAuthorizationNotDetermined {
            return "Health access is off, so this ride won't reach Health or your rings. Allow Flås in the iPhone Health app: profile → Apps."
        }
        return "Health workout didn't start (\(error.localizedDescription)). The ride still counts in Flås."
    }

    /// Ends the workout and returns Apple's own total (active + basal) in shadow mode.
    private func finishWorkout(_ recorder: WorkoutRecorder?, summary: SessionSummary,
                               calorieMode: CalorieMode) async -> Double? {
        guard let recorder else { return nil }
        do {
            return try await recorder.finish(metadata: [
                "FlasTotalKcal": summary.totalKcal,
                "FlasActiveKcal": summary.activeKcal,
                "FlasWahooKcal": summary.wahooKcal,
                "FlasBand": summary.band,
                "FlasCalorieMode": calorieMode.rawValue,
            ]) { recorder -> Double? in
                guard calorieMode == .shadow else { return nil }
                let kcal = HKUnit.kilocalorie()
                guard let active = recorder.sum(HKQuantityType(.activeEnergyBurned), unit: kcal) else { return nil }
                return active + (recorder.sum(HKQuantityType(.basalEnergyBurned), unit: kcal) ?? 0)
            }
        } catch {
            errorMessage = "Workout could not be saved: \(error.localizedDescription)"
            return nil
        }
    }

    /// Every 10 s: cycling power and cadence; in takeover mode also Flås's energy.
    private func flushSamples(force: Bool) {
        guard let recorder, recorder.collecting, let snapshot else { return }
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
        recorder.add(samples)
    }
}
