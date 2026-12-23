/// Three steps of three minutes at rising power. The heart rate at the end of
/// each step gives today's slope in bpm per watt.
public struct WarmUpPlan: Sendable, Equatable, Codable {
    public var startWatts: Double
    public var stepWatts: Double = 25
    public var stepSeconds: Double = 180
    public var steps: Int = 3

    public init(startWatts: Double) {
        self.startWatts = startWatts
    }

    public var totalSeconds: Double { stepSeconds * Double(steps) }

    public func step(at elapsed: Double) -> Int {
        min(max(Int(elapsed / stepSeconds), 0), steps - 1)
    }

    public func watts(at elapsed: Double) -> Double {
        startWatts + stepWatts * Double(step(at: elapsed))
    }

    public var finalStepWatts: Double { watts(at: totalSeconds - 1) }

    /// Last session's start if known, else 1.1 W/kg (+10 W for 5 h a week or
    /// more), rounded to 5 W.
    public static func startWatts(profile: RiderProfile, lastSessionStart: Double?) -> Double {
        if let lastSessionStart { return lastSessionStart }
        let raw = 1.1 * profile.massKg + (profile.hoursPerWeek >= 5 ? 10 : 0)
        return (raw / 5).rounded() * 5
    }
}

public enum WarmUpAnalysis {
    public static let plausibleSlopes = 0.12...0.9

    /// Least-squares slope of heart rate against power; nil when the data does
    /// not give a plausible slope (noisy, flat, or too few steps).
    public static func slope(stepEnds: [(watts: Double, heartRate: Double)]) -> Double? {
        guard stepEnds.count >= 2 else { return nil }
        let n = Double(stepEnds.count)
        let meanW = stepEnds.map(\.watts).reduce(0, +) / n
        let meanH = stepEnds.map(\.heartRate).reduce(0, +) / n
        let sxy = stepEnds.reduce(0) { $0 + ($1.watts - meanW) * ($1.heartRate - meanH) }
        let sxx = stepEnds.reduce(0) { $0 + ($1.watts - meanW) * ($1.watts - meanW) }
        guard sxx > 0 else { return nil }
        let slope = sxy / sxx
        return plausibleSlopes.contains(slope) ? slope : nil
    }

    /// Feed-forward: the watts that should put heart rate on target.
    public static func firstHoldWatts(lastStep: (watts: Double, heartRate: Double), targetHR: Double, slope: Double) -> Double {
        lastStep.watts + (targetHR - lastStep.heartRate) / slope
    }
}
