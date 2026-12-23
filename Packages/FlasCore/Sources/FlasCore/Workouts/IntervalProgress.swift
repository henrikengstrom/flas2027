import Foundation

/// Where one workout stands for the rider: its offset, its level, and the
/// sprint load (REHIT). Moved after each session by `after(_:)` (PRD 003).
public struct IntervalProgress: Codable, Equatable, Sendable {
    public static let plusTwoEffort = 15
    public static let fourByFourLevelUpEffort = 17
    public static let rehitSessionsPerLevel = 2

    /// The P15 the offset was tuned against.
    public var anchorWatts: Int?
    public var offset: Int
    public var level: Int
    public var completedAtLevel: Int
    /// Remembered sprint load: a share of the resistance range, or a grade in percent.
    public var sprintFraction: Double?
    public var sprintGrade: Double?

    public init(anchorWatts: Int?, offset: Int, level: Int, completedAtLevel: Int,
                sprintFraction: Double? = nil, sprintGrade: Double? = nil) {
        self.anchorWatts = anchorWatts
        self.offset = offset
        self.level = level
        self.completedAtLevel = completedAtLevel
        self.sprintFraction = sprintFraction
        self.sprintGrade = sprintGrade
    }

    /// 4×4 starts at 3×3 for a rider whose watts are only an estimate.
    public static func initial(_ workout: IntervalWorkout, anchorSource: AnchorSource) -> IntervalProgress {
        let level = workout == .fourByFour && anchorSource != .estimate ? 3 : 1
        return IntervalProgress(anchorWatts: nil, offset: 0, level: level, completedAtLevel: 0)
    }

    /// A new P15 already measures today's fitness: start the offset again. Levels stay.
    public func rebased(to anchor: Anchor) -> IntervalProgress {
        var next = self
        if anchorWatts != anchor.watts {
            next.offset = 0
            next.anchorWatts = anchor.watts
        }
        return next
    }

    public func after(_ record: IntervalRecord) -> IntervalProgress {
        guard !record.easy, record.workSecondsDone * 2 >= record.workSecondsPlanned else { return self }
        var next = self
        if record.level != level {
            next.level = record.level
            next.completedAtLevel = 0
        }
        next.offset = Self.clamp(record.endOffset)
        let qualifies = record.completed && record.drops == 0
        guard qualifies else { return next }

        var levelledUp = false
        let top = IntervalCatalog.levels(record.workout).upperBound
        switch record.workout {
        case .fourByFour:
            if let effort = record.effort, effort <= Self.fourByFourLevelUpEffort, next.level < top {
                next.level += 1
                next.completedAtLevel = 0
                levelledUp = true
            }
        case .rehit:
            if next.level < top {
                next.completedAtLevel += 1
                if next.completedAtLevel >= Self.rehitSessionsPerLevel {
                    next.level += 1
                    next.completedAtLevel = 0
                    levelledUp = true
                }
            }
        default:
            break
        }
        if !levelledUp, let effort = record.effort, effort <= Self.plusTwoEffort {
            next.offset = Self.clamp(next.offset + 2)
        }
        return next
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, -IntervalSession.offsetLimit), IntervalSession.offsetLimit)
    }
}

/// The warm-up readiness check: today's warm-up heart rate against the rider's
/// usual for the same workout at the same watts (Buchheit 2014).
public enum Readiness {
    public static let flagRatio = 1.05
    public static let minimumReadings = 3
    public static let readingsKept = 5
    public static let wattsTolerance = 5

    public static func baseline(_ records: [IntervalRecord], workout: IntervalWorkout, warmUpWatts: Int) -> Double? {
        let matching = records
            .filter { $0.workout == workout && !$0.easy && $0.readinessBPM != nil }
            .filter { $0.warmUpWatts.map { abs($0 - warmUpWatts) <= wattsTolerance } ?? false }
            .sorted { $0.date < $1.date }
            .suffix(readingsKept)
            .compactMap(\.readinessBPM)
        guard matching.count >= minimumReadings else { return nil }
        let sorted = matching.sorted()
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }

    public static func isHigh(_ bpm: Double, baseline: Double) -> Bool {
        bpm >= baseline * flagRatio
    }
}
