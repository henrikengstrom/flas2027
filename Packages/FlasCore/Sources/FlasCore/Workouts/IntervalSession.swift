import Foundation

public enum IntervalTarget: Equatable, Sendable {
    case watts(Int)
    /// All out in resistance mode: the engine sets the sprint load.
    case sprint
}

public enum IntervalEvent: Equatable, Sendable {
    case stepChanged
    /// Seconds until a hard step starts: 3, 2, 1. Not before recoveries, or
    /// into work straight after a surge (the rider is already going).
    case countdown(Int)
    case dropped(newOffset: Int)
    case readinessReading(bpm: Double)
    case tooEasy
    case finished
}

/// Each second of an interval workout, for the screen and the trainer.
public struct IntervalSnapshot: Equatable, Sendable {
    public var elapsed: Double
    public var stepIndex: Int
    public var step: WorkoutStep
    public var stepSecondsLeft: Double
    /// What the trainer should hold now; already includes the 2-second lead.
    public var target: IntervalTarget
    public var next: WorkoutStep?
    public var power: Int?
    public var cadence: Double?
    public var heartRate: Double?
    public var nudge: Int
    /// Total offset in points of P15, as applied to work and surge steps.
    public var offset: Int
    public var events: [IntervalEvent]
}

public struct BoutResult: Codable, Equatable, Sendable {
    public var bout: Int
    public var targetAverage: Double
    public var actualAverage: Double?
    /// No drop happened during the bout.
    public var held: Bool
    /// Highest power: recorded for sprints.
    public var peak: Int?

    public init(bout: Int, targetAverage: Double, actualAverage: Double?, held: Bool, peak: Int?) {
        self.bout = bout
        self.targetAverage = targetAverage
        self.actualAverage = actualAverage
        self.held = held
        self.peak = peak
    }
}

/// One interval session, kept on the watch.
public struct IntervalRecord: Codable, Equatable, Sendable {
    public var date: Date
    public var workout: IntervalWorkout
    public var catalogVersion: Int
    public var level: Int
    public var easy: Bool
    public var anchor: Anchor
    public var startOffset: Int
    /// Offset at the end, without the readiness "ride lower today".
    public var endOffset: Int
    public var drops: Int
    public var bouts: [BoutResult]
    public var effort: Int?
    public var maxHR: Double?
    /// Seconds at or above 90% of max HR; long formats only.
    public var secondsAbove90: Double?
    public var workSecondsDone: Double
    public var workSecondsPlanned: Double
    public var completed: Bool
    /// Watts of the warm-up's 60% step, which the readiness baseline is matched on.
    public var warmUpWatts: Int?
    public var readinessBPM: Double?
    public var readinessBaseline: Double?
    /// "lower", "easy", "asPlanned" or "none"; nil when the check didn't fire.
    public var readinessAnswer: String?
    public var tooEasyPrompts: Int
    public var sprintLoad: Double?
}

/// Runs any workout from the catalog, one second at a time (PRD 003).
public struct IntervalSession: Sendable {
    public static let leadSeconds = 2.0
    public static let lowCadence = 60.0
    public static let lowCadenceSeconds = 5
    public static let dropPoints = 5
    public static let maxDrops = 3
    public static let pauseAfterDrop = 10.0
    /// A cadence gap this long (or any trainer dropout) pauses the check like a drop:
    /// the reconnected trainer reapplies the load while the legs spin back up.
    public static let gapSeconds = 3
    public static let nudgeLimit = 5
    public static let offsetLimit = 20
    public static let readinessWindow = 60.0
    public static let readinessEndsBefore = 30.0
    public static let minimumHeartSeconds = 45
    public static let tooEasyShare = 0.88
    public static let maxTooEasyPrompts = 2

    public let workout: IntervalWorkout
    public let level: Int
    public let anchor: Anchor
    public let startOffset: Int
    public let maxHR: Double?
    public let todaysFormEnabled: Bool
    public let steps: [WorkoutStep]
    private let starts: [Double]
    private let total: Double
    private let lastBout: Int

    public private(set) var finished = false
    private var easy: Bool
    private var nudgeValue = 0
    private var dropOffset = 0
    private var drops = 0
    private var readinessOffset = 0
    private var lowSeconds = 0
    private var pauseUntil: Double?
    /// Seconds in a row without cadence, and whether the trainer was gone in them.
    private var gapSeconds = 0
    private var gapDisconnected = false
    private var lastIndex: Int?
    private var reached = 0.0

    private struct BoutSums {
        var targetSum = 0.0, targetCount = 0, powerSum = 0.0, powerCount = 0, held = true, peak: Int?
        var lowSecond = false
        var heart: [Double?] = []
    }
    private var bouts: [Int: BoutSums] = [:]

    private var readinessSum = 0.0
    private var readinessCount = 0
    private var readinessLow = false
    private var readinessCadenceCount = 0
    private var readinessDone = false
    private var readinessBPM: Double?
    private var tooEasyPrompts = 0
    private var maxSeen: Double?
    private var above90 = 0.0

    public init(workout: IntervalWorkout, level: Int, anchor: Anchor, startOffset: Int, easy: Bool,
                maxHR: Double?, todaysFormEnabled: Bool) {
        self.workout = workout
        self.level = level
        self.anchor = anchor
        self.startOffset = startOffset
        self.easy = easy
        self.maxHR = maxHR
        self.todaysFormEnabled = todaysFormEnabled
        steps = IntervalCatalog.steps(workout, level: level)
        var t = 0.0
        var starts: [Double] = []
        for step in steps {
            starts.append(t)
            t += step.seconds
        }
        self.starts = starts
        total = t
        lastBout = steps.compactMap(\.bout).max() ?? 0
    }

    // MARK: Offset

    private func clamp(_ value: Int) -> Int { min(max(value, -Self.offsetLimit), Self.offsetLimit) }
    private var offset: Int { clamp(startOffset + nudgeValue + dropOffset + readinessOffset) }
    private var carriedOffset: Int { clamp(startOffset + nudgeValue + dropOffset) }

    public mutating func nudge(_ delta: Int) {
        nudgeValue = min(max(nudgeValue + delta, -Self.nudgeLimit), Self.nudgeLimit)
    }

    public mutating func rideLowerToday() { readinessOffset = -Self.dropPoints }

    public mutating func switchToEasy() { easy = true }

    public mutating func stop(at t: Double) {
        reached = min(max(reached, t), total)
        finished = true
    }

    // MARK: Steps

    private func index(at t: Double) -> Int {
        var i = 0
        while i + 1 < steps.count, starts[i + 1] <= t { i += 1 }
        return i
    }

    private func target(for step: WorkoutStep) -> IntervalTarget {
        guard let percent = step.percent else {
            return easy ? .watts(ergWatts(percent: 65, anchor: anchor.watts, offset: 0, easy: false)) : .sprint
        }
        return .watts(ergWatts(percent: percent, anchor: anchor.watts, offset: step.kind.isEffort ? offset : 0, easy: easy))
    }

    private var warmUpIndex: Int? {
        guard workout != .rehit else { return nil }
        return steps.lastIndex { $0.kind == .warmUp }
    }

    private var tracksTimeNearMax: Bool { [.fourByFour, .fourByEight, .fiveByFiveSurge].contains(workout) }

    // MARK: Tick

    public mutating func tick(_ input: SecondInput) -> IntervalSnapshot {
        let t = input.t
        var events: [IntervalEvent] = []
        if !finished, t >= total {
            finished = true
            reached = total
            events.append(.finished)
        }
        let i = index(at: min(t, max(total - 1, 0)))
        let step = steps[i]
        if !finished {
            reached = max(reached, t + 1)
            if lastIndex != i {
                if let last = lastIndex { endOfStep(last, events: &events) }
                events.append(.stepChanged)
                lastIndex = i
            }
            record(input, step: step, events: &events)
            readiness(input, index: i, events: &events)
            failureCheck(input, step: step, events: &events)
            if let n = countdown(index: i, at: t) { events.append(.countdown(n)) }
        }

        var shown = target(for: step)
        if step.kind != .sprint, t + Self.leadSeconds < total {
            let j = index(at: t + Self.leadSeconds)
            if j != i, steps[j].kind != .sprint { shown = target(for: steps[j]) }
        }
        return IntervalSnapshot(
            elapsed: t, stepIndex: i, step: step, stepSecondsLeft: max(starts[i] + step.seconds - t, 0),
            target: shown, next: i + 1 < steps.count ? steps[i + 1] : nil,
            power: input.power.map { Int($0.rounded()) }, cadence: input.cadence, heartRate: input.heartRate,
            nudge: nudgeValue, offset: offset, events: events)
    }

    public static let countdownSeconds = 3

    private func countdown(index i: Int, at t: Double) -> Int? {
        guard i + 1 < steps.count else { return nil }
        let step = steps[i], next = steps[i + 1]
        let left = starts[i] + step.seconds - t
        guard left >= 1, left <= Double(Self.countdownSeconds), left == left.rounded() else { return nil }
        let hardNow = step.kind.isEffort || step.kind == .sprint
        let intoHard = next.kind == .surge || next.kind == .sprint || (next.kind == .work && !hardNow)
        return intoHard ? Int(left) : nil
    }

    private mutating func record(_ input: SecondInput, step: WorkoutStep, events: inout [IntervalEvent]) {
        if let hr = input.heartRate {
            maxSeen = max(maxSeen ?? hr, hr)
            if let maxHR, hr >= 0.9 * maxHR { above90 += 1 }
        }
        guard let bout = step.bout else { return }
        var sums = bouts[bout] ?? BoutSums()
        if case .watts(let watts) = target(for: step) {
            sums.targetSum += Double(watts)
            sums.targetCount += 1
        }
        if let power = input.power {
            sums.powerSum += power
            sums.powerCount += 1
            if step.kind == .sprint { sums.peak = max(sums.peak ?? 0, Int(power.rounded())) }
        }
        if step.kind.isEffort, let cadence = input.cadence, cadence < Self.lowCadence { sums.lowSecond = true }
        sums.heart.append(input.heartRate)
        if sums.heart.count > Int(Self.readinessWindow) { sums.heart.removeFirst() }
        bouts[bout] = sums
    }

    /// Runs when a step ends: the "too easy" check at the end of a long bout.
    private mutating func endOfStep(_ index: Int, events: inout [IntervalEvent]) {
        let step = steps[index]
        guard todaysFormEnabled, !easy, [.fourByFour, .fourByEight].contains(workout), step.kind == .work,
              let bout = step.bout, bout < lastBout, let maxHR, let sums = bouts[bout],
              tooEasyPrompts < Self.maxTooEasyPrompts, nudgeValue < Self.nudgeLimit, !sums.lowSecond else { return }
        let heart = sums.heart.compactMap { $0 }
        guard heart.count >= Self.minimumHeartSeconds else { return }
        if heart.reduce(0, +) / Double(heart.count) < Self.tooEasyShare * maxHR {
            tooEasyPrompts += 1
            events.append(.tooEasy)
        }
    }

    private mutating func readiness(_ input: SecondInput, index i: Int, events: inout [IntervalEvent]) {
        guard todaysFormEnabled, !easy, !readinessDone, let w = warmUpIndex else { return }
        let end = starts[w] + steps[w].seconds - Self.readinessEndsBefore
        let t = input.t
        if t >= end - Self.readinessWindow, t < end {
            if let hr = input.heartRate {
                readinessSum += hr
                readinessCount += 1
            }
            if let cadence = input.cadence, input.trainerConnected {
                readinessCadenceCount += 1
                if cadence < Self.lowCadence { readinessLow = true }
            }
        } else if t >= end {
            readinessDone = true
            if readinessCount >= Self.minimumHeartSeconds, readinessCadenceCount >= Self.minimumHeartSeconds, !readinessLow {
                let bpm = readinessSum / Double(readinessCount)
                readinessBPM = bpm
                events.append(.readinessReading(bpm: bpm))
            }
        }
    }

    private mutating func failureCheck(_ input: SecondInput, step: WorkoutStep, events: inout [IntervalEvent]) {
        guard step.kind.isEffort else {
            lowSeconds = 0
            gapSeconds = 0
            gapDisconnected = false
            return
        }
        guard input.trainerConnected, let cadence = input.cadence else {
            gapSeconds += 1
            if !input.trainerConnected { gapDisconnected = true }
            return
        }
        if gapDisconnected || gapSeconds >= Self.gapSeconds {
            lowSeconds = 0
            pauseUntil = input.t + Self.pauseAfterDrop
        }
        gapSeconds = 0
        gapDisconnected = false
        if let pauseUntil, input.t < pauseUntil { return }
        lowSeconds = cadence < Self.lowCadence ? lowSeconds + 1 : 0
        guard lowSeconds >= Self.lowCadenceSeconds, drops < Self.maxDrops else { return }
        drops += 1
        dropOffset -= Self.dropPoints
        lowSeconds = 0
        pauseUntil = input.t + Self.pauseAfterDrop
        if let bout = step.bout { bouts[bout, default: BoutSums()].held = false }
        events.append(.dropped(newOffset: offset))
    }

    // MARK: Result

    public func record(date: Date, effort: Int?) -> IntervalRecord {
        var done = 0.0
        for (step, start) in zip(steps, starts) where step.kind.isEffort || step.kind == .sprint {
            done += max(0, min(reached, start + step.seconds) - start)
        }
        let planned = IntervalCatalog.workSeconds(steps)
        let results = bouts.keys.sorted().map { bout -> BoutResult in
            let sums = bouts[bout]!
            return BoutResult(bout: bout,
                              targetAverage: sums.targetCount > 0 ? sums.targetSum / Double(sums.targetCount) : 0,
                              actualAverage: sums.powerCount > 0 ? sums.powerSum / Double(sums.powerCount) : nil,
                              held: sums.held, peak: sums.peak)
        }
        let warmUpWatts = warmUpIndex.flatMap { steps[$0].percent }.map {
            ergWatts(percent: $0, anchor: anchor.watts, offset: 0, easy: false)
        }
        return IntervalRecord(
            date: date, workout: workout, catalogVersion: IntervalCatalog.version, level: level, easy: easy,
            anchor: anchor, startOffset: startOffset, endOffset: carriedOffset, drops: drops, bouts: results,
            effort: effort, maxHR: maxSeen, secondsAbove90: tracksTimeNearMax && maxHR != nil ? above90 : nil,
            workSecondsDone: done, workSecondsPlanned: planned, completed: done >= planned,
            warmUpWatts: warmUpWatts, readinessBPM: readinessBPM, readinessBaseline: nil, readinessAnswer: nil,
            tooEasyPrompts: tooEasyPrompts, sprintLoad: nil)
    }
}
