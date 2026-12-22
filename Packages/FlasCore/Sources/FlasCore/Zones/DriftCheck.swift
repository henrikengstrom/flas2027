/// Zone method 3: after a steady ride, how far heart rate drifted against
/// power tells whether the Zone 2 ceiling was safe.
public enum DriftCheck {
    /// Cumulative limit on the learned ceiling adjustment, in bpm.
    public static let adjustmentLimit = 8
    /// Decoupling under this means the ceiling was safe.
    public static let goodBelow = 3.5
    /// Decoupling over this means the ceiling was too high.
    public static let tooHighAbove = 5.0
    /// Fewer seconds than this give no verdict.
    public static let minimumSamples = 600

    /// Power-to-heart-rate decoupling between the first and second half, in percent.
    /// Positive means the second half needed more beats per watt.
    public static func decouplingPercent(power: [Double], heartRate: [Double]) -> Double? {
        let count = min(power.count, heartRate.count)
        guard count >= minimumSamples else { return nil }
        let half = count / 2
        func ratio(_ range: Range<Int>) -> Double? {
            let p = power[range].reduce(0, +) / Double(range.count)
            let h = heartRate[range].reduce(0, +) / Double(range.count)
            return h > 0 ? p / h : nil
        }
        guard let first = ratio(0..<half), let second = ratio(half..<count), first > 0 else { return nil }
        return (first - second) / first * 100
    }

    /// Under 3.5 % the ceiling was safe (+2); over 5 % it was too high (−2).
    public static func ceilingNudge(decoupling: Double) -> Int {
        if decoupling < goodBelow { return 2 }
        if decoupling > tooHighAbove { return -2 }
        return 0
    }

    public static func applying(nudge: Int, to adjustment: Int) -> Int {
        min(max(adjustment + nudge, -adjustmentLimit), adjustmentLimit)
    }
}
