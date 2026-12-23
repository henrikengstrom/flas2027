import Foundation

/// The five interval workouts (PRD 003). Each is data: a list of steps whose
/// targets are shares of P15, the peak watts of a 15 W/min ramp.
public enum IntervalWorkout: String, Codable, CaseIterable, Sendable {
    case fourByFour, fourByEight, thirtyFifteen, fiveByFiveSurge, rehit
}

public enum StepKind: String, Codable, Sendable {
    case warmUp, work, surge, recovery, sprint, coolDown

    /// Steps the offset, the failure check and the bout record apply to.
    public var isEffort: Bool { self == .work || self == .surge }
}

public struct WorkoutStep: Equatable, Sendable {
    public var kind: StepKind
    public var seconds: Double
    /// Share of P15 in percent; nil for an all-out sprint.
    public var percent: Double?
    /// 1-based work-bout number for work, surge and sprint steps. A surge bout's parts share it.
    public var bout: Int?
    /// 30/15 only: the set, 1...3.
    public var set: Int?

    public init(kind: StepKind, seconds: Double, percent: Double?, bout: Int? = nil, set: Int? = nil) {
        self.kind = kind
        self.seconds = seconds
        self.percent = percent
        self.bout = bout
        self.set = set
    }
}

/// Version 1 of the workouts. Changing any number means a new version.
public enum IntervalCatalog {
    public static let version = 1

    public static func levels(_ workout: IntervalWorkout) -> ClosedRange<Int> {
        switch workout {
        case .fourByFour, .rehit: 1...3
        default: 1...1
        }
    }

    public static func steps(_ workout: IntervalWorkout, level: Int) -> [WorkoutStep] {
        let level = min(max(level, levels(workout).lowerBound), levels(workout).upperBound)
        switch workout {
        case .fourByFour:
            let (bouts, seconds) = [(3, 180.0), (4, 180.0), (4, 240.0)][level - 1]
            return warmUp(easy: 300) + repeated(bouts, work: { [WorkoutStep(kind: .work, seconds: seconds, percent: 80, bout: $0)] },
                                                recovery: WorkoutStep(kind: .recovery, seconds: 180, percent: 40)) + coolDown
        case .fourByEight:
            return warmUp(easy: 600) + repeated(4, work: { [WorkoutStep(kind: .work, seconds: 480, percent: 73, bout: $0)] },
                                                recovery: WorkoutStep(kind: .recovery, seconds: 120, percent: 40)) + coolDown
        case .thirtyFifteen:
            var steps = warmUp(easy: 600)
            for set in 1...3 {
                for rep in 1...13 {
                    let bout = (set - 1) * 13 + rep
                    steps.append(WorkoutStep(kind: .work, seconds: 30, percent: 85, bout: bout, set: set))
                    steps.append(WorkoutStep(kind: .recovery, seconds: 15, percent: 42, set: set))
                }
                if set < 3 { steps.append(WorkoutStep(kind: .recovery, seconds: 180, percent: 40)) }
            }
            return steps + coolDown
        case .fiveByFiveSurge:
            return warmUp(easy: 600) + repeated(5, work: { bout in
                [(StepKind.surge, 30.0), (.work, 60), (.surge, 30), (.work, 60), (.surge, 30), (.work, 90)].map {
                    WorkoutStep(kind: $0.0, seconds: $0.1, percent: $0.0 == .surge ? 92 : 71, bout: bout)
                }
            }, recovery: WorkoutStep(kind: .recovery, seconds: 150, percent: 35)) + coolDown
        case .rehit:
            let sprint = [10.0, 15, 20][level - 1]
            return [
                WorkoutStep(kind: .warmUp, seconds: 180, percent: 30),
                WorkoutStep(kind: .sprint, seconds: sprint, percent: nil, bout: 1),
                WorkoutStep(kind: .recovery, seconds: 180, percent: 30),
                WorkoutStep(kind: .sprint, seconds: sprint, percent: nil, bout: 2),
                WorkoutStep(kind: .coolDown, seconds: 180, percent: 30),
            ]
        }
    }

    /// Seconds of work, surge and sprint.
    public static func workSeconds(_ steps: [WorkoutStep]) -> Double {
        steps.filter { $0.kind.isEffort || $0.kind == .sprint }.reduce(0) { $0 + $1.seconds }
    }

    private static func warmUp(easy seconds: Double) -> [WorkoutStep] {
        [WorkoutStep(kind: .warmUp, seconds: seconds, percent: 45), WorkoutStep(kind: .warmUp, seconds: 300, percent: 60)]
    }

    private static let coolDown = [WorkoutStep(kind: .coolDown, seconds: 300, percent: 35)]

    private static func repeated(_ bouts: Int, work: (Int) -> [WorkoutStep], recovery: WorkoutStep) -> [WorkoutStep] {
        (1...bouts).flatMap { bout in work(bout) + (bout < bouts ? [recovery] : []) }
    }
}

public enum AnchorSource: String, Codable, Sendable {
    case ramp, ftp, estimate
}

/// P15 and where it came from.
public struct Anchor: Codable, Equatable, Sendable {
    public var watts: Int
    public var source: AnchorSource

    public init(watts: Int, source: AnchorSource) {
        self.watts = watts
        self.source = source
    }
}

public enum IntervalAnchor {
    /// FTP is about 0.70 × P15 (research: 0.63–0.78).
    public static let ftpShareOfPeak = 0.70

    public static func resolve(lastPeak: Int?, ftp: Int?, massKg: Double, sex: Sex) -> Anchor {
        if let lastPeak { return Anchor(watts: lastPeak, source: .ramp) }
        if let ftp { return Anchor(watts: Int((Double(ftp) / ftpShareOfPeak).rounded()), source: .ftp) }
        return Anchor(watts: Int((massKg * (sex == .male ? 2.5 : 2.0)).rounded()), source: .estimate)
    }
}

/// An ERG target: a share of P15 plus offset points, scaled to 65% when easy,
/// rounded to the nearest 5 W (half up).
public func ergWatts(percent: Double, anchor: Int, offset: Int, easy: Bool) -> Int {
    let watts = Double(anchor) * (percent + Double(offset)) / 100 * (easy ? 0.65 : 1)
    return Int((watts / 5).rounded(.toNearestOrAwayFromZero)) * 5
}
