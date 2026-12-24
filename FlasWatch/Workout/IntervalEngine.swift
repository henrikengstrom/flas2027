import Foundation
import HealthKit
import Observation
import os
import WatchKit
import FlasCore

private let log = Logger(subsystem: "app.flas.watch", category: "intervals")

enum ReadinessAnswer: String {
    case lower, easy, asPlanned
}

/// Runs an interval workout (PRD 003): a 1 Hz tick into `IntervalSession`, its
/// targets to the trainer (watts in ERG, a resistance for sprints), and a Health
/// cycling workout through `WorkoutRecorder`. After the ride the rider rates the
/// effort, which moves the workout's progress.
@MainActor
@Observable
final class IntervalEngine {
    enum Stage { case idle, running, rating }
    private(set) var stage: Stage = .idle
    private(set) var snapshot: IntervalSnapshot?
    private(set) var workout: IntervalWorkout?
    private(set) var level = 1
    /// Non-nil while the readiness question is unanswered.
    private(set) var readinessPrompt: (bpm: Double, baseline: Double)?
    /// "Felt easy? Turn the Crown up", shown through the recovery after a too-easy bout.
    private(set) var tooEasyVisible = false
    /// The saved session, shown until the rider closes it.
    private(set) var summary: IntervalRecord?
    /// Next session's work target, for the summary.
    private(set) var nextTargetWatts: Int?
    private(set) var sprintLoad: SprintLoad?
    var errorMessage: String?

    @ObservationIgnored let trainer: any TrainerLink
    @ObservationIgnored private let profiles: ProfileStore
    @ObservationIgnored private let health: HealthProfileReader
    @ObservationIgnored private let simulated: Bool
    @ObservationIgnored private let tickInterval: Duration
    /// Unattended simulator runs answer every question themselves.
    @ObservationIgnored var autoAnswer = false

    @ObservationIgnored private var session: IntervalSession?
    @ObservationIgnored private var progress: IntervalProgress?
    @ObservationIgnored private var recorder: WorkoutRecorder?
    @ObservationIgnored private var heartSource: HeartRateSource = LiveHeartRate()
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var activeSeconds = 0.0
    @ObservationIgnored private var startDate = Date.now
    @ObservationIgnored private var pendingPower: [Double] = []
    @ObservationIgnored private var pendingCadence: [Double] = []
    @ObservationIgnored private var lastSampleDate = Date.now
    @ObservationIgnored private var inSprint = false
    @ObservationIgnored private var readinessBaseline: Double?
    @ObservationIgnored private var readinessAnswer: String?
    @ObservationIgnored private var reachedWork = false
    @ObservationIgnored private var lastKind: StepKind?
    @ObservationIgnored private var linkWatch = LinkWatch()
    @ObservationIgnored private var cadenceWatch = CadenceWatch()
    /// Saved when the ride ends, before the effort answer, so a watch that ends
    /// Flås meanwhile loses only the answer.
    @ObservationIgnored private var saved: IntervalRecord?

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

    func start(_ workout: IntervalWorkout, level: Int, easy: Bool) {
        guard stage == .idle, let profile = profiles.profile, let anchor = profiles.intervalAnchor,
              let progress = profiles.progress(for: workout) else {
            log.error("interval start refused")
            return
        }
        log.info("start \(workout.rawValue) level \(level) at P15 \(anchor.watts) W, offset \(progress.offset)\(easy ? ", easy" : "")")
        self.workout = workout
        self.level = level
        self.progress = progress
        session = IntervalSession(workout: workout, level: level, anchor: anchor, startOffset: progress.offset, easy: easy,
                                  maxHR: profile.maxHR.map(Double.init), todaysFormEnabled: !profile.onHRMedication)
        sprintLoad = progress.sprintGrade.map { .grade($0) } ?? progress.sprintFraction.map { .fraction($0) }
        summary = nil
        nextTargetWatts = nil
        errorMessage = nil
        readinessPrompt = nil
        readinessBaseline = nil
        readinessAnswer = nil
        tooEasyVisible = false
        reachedWork = false
        linkWatch = LinkWatch()
        cadenceWatch = CadenceWatch()
        lastKind = nil
        saved = nil
        inSprint = false
        activeSeconds = 0
        startDate = .now
        lastSampleDate = startDate
        pendingPower = []
        pendingCadence = []
        heartSource = simulated ? SimulatedHeartRate() : LiveHeartRate()
        snapshot = nil
        stage = .running
        trainer.start()

        let recorder = makeRecorder()
        self.recorder = recorder
        let date = startDate
        Task { await startWorkout(recorder, at: date) }
        startTicking()
        if !simulated {
            Task { [weak self, weak recorder] in
                try? await Task.sleep(for: .seconds(15))
                guard let self, self.isRunning, self.recorder === recorder,
                      !(recorder?.collecting ?? false) else { return }
                self.errorMessage = "Health workout isn't running. Keep your wrist up: the watch may pause Flås and the workout."
            }
        }
    }

    /// The Crown: watts in ERG steps, the load in a sprint.
    func nudge(_ delta: Int) {
        guard isRunning else { return }
        if snapshot?.target == .sprint {
            let load = sprintLoad ?? .default(for: trainer.sprintSupport)
            let next: SprintLoad = switch load {
            case .fraction(let f): .fraction(min(max(f + 0.05 * Double(delta), 0.05), 1))
            case .grade(let g): .grade(min(max(g + Double(delta), 1), 20))
            }
            sprintLoad = next
            trainer.setSprintLoad(next)
        } else {
            session?.nudge(delta)
        }
    }

    func answerReadiness(_ answer: ReadinessAnswer) {
        guard readinessPrompt != nil else { return }
        switch answer {
        case .lower: session?.rideLowerToday()
        case .easy: session?.switchToEasy()
        case .asPlanned: break
        }
        readinessAnswer = answer.rawValue
        readinessPrompt = nil
        log.info("readiness answer \(answer.rawValue)")
    }

    /// The rider confirmed End.
    func end() {
        guard isRunning, var session else { return }
        session.stop(at: activeSeconds)
        self.session = session
        WKInterfaceDevice.current().play(.stop)
        Task { await finishRide() }
    }

    /// The effort answer (6–20), or nil when skipped. The session was saved when the
    /// ride ended; this adds the answer and moves the progress again from where it started.
    func rate(_ effort: Int?) {
        guard stage == .rating, var record = saved, let workout else { return }
        record.effort = effort
        let next = store(record)
        if let work = IntervalCatalog.steps(workout, level: next.level).first(where: { $0.kind == .work }), let percent = work.percent {
            nextTargetWatts = ergWatts(percent: percent, anchor: record.anchor.watts, offset: next.offset, easy: false)
        }
        log.info("rated \(workout.rawValue): effort \(effort ?? 0), next offset \(next.offset), level \(next.level)")
        summary = record
        saved = nil
        session = nil
        stage = .idle
    }

    /// Writes the record (replacing an earlier save of the same session) and the
    /// progress it earns from the progress the session started with.
    @discardableResult
    private func store(_ record: IntervalRecord) -> IntervalProgress {
        if let index = profiles.intervalRecords.lastIndex(where: { $0.date == record.date && $0.workout == record.workout }) {
            profiles.intervalRecords[index] = record
        } else {
            profiles.intervalRecords.append(record)
        }
        guard var progress else { return IntervalProgress.initial(record.workout, anchorSource: record.anchor.source) }
        if let sprintLoad {
            switch sprintLoad {
            case .fraction(let f): progress.sprintFraction = f; progress.sprintGrade = nil
            case .grade(let g): progress.sprintGrade = g; progress.sprintFraction = nil
            }
        }
        let next = progress.after(record)
        profiles.intervalProgress[record.workout.rawValue] = next
        return next
    }

    func closeSummary() {
        summary = nil
        snapshot = nil
        workout = nil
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
                // Suspended by the system: skip the gap instead of replaying it as a
                // burst of ticks that could count drops or skew bout averages.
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
        guard isRunning, var session else { return }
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
        snapshot = snap

        switch snap.target {
        case .watts(let watts):
            if inSprint || trainer.targetWatts != watts { trainer.setTargetPower(watts) }
            inSprint = false
        case .sprint:
            if !inSprint {
                if !trainer.sprintSupport.canSprint {
                    errorMessage = "The trainer won't hold a sprint load, so it stays at the last watts. Sprint as hard as you can anyway."
                }
                let load = sprintLoad ?? .default(for: trainer.sprintSupport)
                sprintLoad = load
                trainer.setSprintLoad(load)
                inSprint = true
            }
        }
        handle(snap)
        if let link = linkWatch.update(connected: controlling) {
            // Long buzz when the trainer is gone, a happy one when it's back.
            log.info("trainer link \(link == .lost ? "lost" : "back")")
            WKInterfaceDevice.current().play(link == .lost ? .failure : .success)
        }
        if cadenceWatch.update(power: power, cadence: cadence) {
            errorMessage = "No cadence from the trainer, so Flås can't lower the watts if your legs slow down. Use the Crown."
        }
        if let power { pendingPower.append(power) }
        if let cadence { pendingCadence.append(cadence) }
        flushSamples(force: false)
        if snap.events.contains(.finished) { await finishRide() }
    }

    private func handle(_ snap: IntervalSnapshot) {
        let device = WKInterfaceDevice.current()
        if snap.step.kind.isEffort || snap.step.kind == .sprint { reachedWork = true }
        for event in snap.events {
            switch event {
            case .stepChanged:
                log.info("step \(snap.stepIndex) \(snap.step.kind.rawValue) at \(Int(snap.elapsed)) s")
                let kind = snap.step.kind
                // A buzz at every change: go for a surge, a sprint or a bout; ease off
                // from a surge back to the bout; stop for recoveries.
                switch kind {
                case .surge, .sprint: device.play(.start)
                case .work: device.play(lastKind == .surge ? .directionDown : .start)
                case .recovery, .coolDown: device.play(.stop)
                case .warmUp: device.play(.click)
                }
                lastKind = kind
                if kind.isEffort || kind == .sprint { tooEasyVisible = false }
                // The readiness question stays up to the end of the first bout.
                if readinessPrompt != nil, snap.step.kind == .recovery || snap.step.kind == .coolDown {
                    readinessPrompt = nil
                    readinessAnswer = "none"
                }
            case .countdown(let n):
                // 3, 2, 1 taps, then the step's own buzz.
                log.info("countdown \(n) at \(Int(snap.elapsed)) s")
                device.play(.click)
            case .dropped(let offset):
                log.info("dropped to offset \(offset) at \(Int(snap.elapsed)) s")
                device.play(.failure)
            case .readinessReading(let bpm):
                guard let workout, let warmUp = IntervalCatalog.steps(workout, level: session?.level ?? 1)
                    .last(where: { $0.kind == .warmUp })?.percent, let anchor = session?.anchor else { break }
                let watts = ergWatts(percent: warmUp, anchor: anchor.watts, offset: 0, easy: false)
                readinessBaseline = Readiness.baseline(profiles.intervalRecords, workout: workout, warmUpWatts: watts)
                log.info("readiness \(bpm, format: .fixed(precision: 0)) bpm vs \(self.readinessBaseline ?? 0, format: .fixed(precision: 0))")
                if let baseline = readinessBaseline, Readiness.isHigh(bpm, baseline: baseline) {
                    readinessPrompt = (bpm, baseline)
                    device.play(.notification)
                    if autoAnswer { answerReadiness(.asPlanned) }
                }
            case .tooEasy:
                log.info("too easy at \(Int(snap.elapsed)) s")
                tooEasyVisible = true
                device.play(.directionUp)
            case .finished:
                device.play(.success)
            }
        }
    }

    // MARK: - Ending

    /// Legs first, then Health; the effort question comes after.
    private func finishRide() async {
        guard stage == .running else { return }
        tickTask?.cancel()
        tickTask = nil
        trainer.releaseControl()
        flushSamples(force: true)
        if readinessPrompt != nil { readinessAnswer = "none" }
        readinessPrompt = nil
        tooEasyVisible = false
        let worked = reachedWork
        var metadata: [String: Any] = [
            "FlasWorkout": workout?.rawValue ?? "",
            "FlasWorkoutVersion": IntervalCatalog.version,
            "FlasWorkoutLevel": session?.level ?? 1,
        ]
        if session?.record(date: startDate, effort: nil).easy == true { metadata["FlasEasy"] = 1 }
        if worked, let session {
            var record = session.record(date: startDate, effort: nil)
            record.readinessBaseline = readinessBaseline
            record.readinessAnswer = readinessAnswer
            if let sprintLoad {
                switch sprintLoad {
                case .fraction(let f): record.sprintLoad = f
                case .grade(let g): record.sprintLoad = g
                }
            }
            saved = record
            store(record)
            stage = .rating
            log.info("ride over and saved; asking for effort")
        } else {
            // Stopped in the warm-up: nothing to rate or to learn from.
            log.info("ended before the first bout; no record")
            session = nil
            snapshot = nil
            workout = nil
            stage = .idle
        }
        let recorder = self.recorder
        self.recorder = nil
        do {
            _ = try await recorder?.finish(metadata: metadata) { _ -> Bool? in nil }
        } catch {
            errorMessage = "Workout could not be saved: \(error.localizedDescription)"
        }
        if worked, autoAnswer { rate(15) }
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
            self.errorMessage = "The watch ended the workout, so Flås ended it too."
            self.end()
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
