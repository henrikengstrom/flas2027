/// Incremental PI controller from heart-rate error to an ERG target change.
///
/// Gains scale with the rider's measured slope (bpm per watt), so the loop has
/// the same feel whatever the rider's fitness: Ki = 0.25/slope and
/// Kp = 0.5/slope, both in watts per bpm per decision. With the analysis's
/// heart model (35 s, 0.33 bpm/W, 0.13 bpm/min drift) these hold heart rate
/// within ±3 bpm of target for well over 90 % of a 46-minute hold.
public struct HRController: Sendable, Equatable {
    public var targetHR: Double
    public let slopeBpmPerWatt: Double
    public let config: ControllerConfig
    private var previousError: Double?
    private var recentChanges: [Double] = []

    public init(targetHR: Double, slopeBpmPerWatt: Double, config: ControllerConfig = .init()) {
        self.targetHR = targetHR
        self.slopeBpmPerWatt = max(slopeBpmPerWatt, 0.05)
        self.config = config
    }

    var ki: Double { 0.25 / slopeBpmPerWatt }
    var kp: Double { 0.5 / slopeBpmPerWatt }

    /// Decisions per minute, used for the per-minute limit.
    private var windowLength: Int { max(Int((60 / config.loopInterval).rounded()), 1) }

    /// One decision. Returns the new target, which may equal `currentTarget`.
    public mutating func decide(averageHR: Double, currentTarget: Double) -> Double {
        let error = targetHR - averageHR
        defer { previousError = error }

        var change = 0.0
        if abs(error) > config.deadBand {
            let proportional = kp * (error - (previousError ?? error))
            change = proportional + ki * error
            change = min(max(change, -config.maxStepWatts), config.maxStepWatts)
            // Keep any minute's worth of decisions within the per-minute limit.
            let recent = recentChanges.suffix(windowLength - 1).reduce(0, +)
            change = min(max(change, -config.maxWattsPerMinute - recent), config.maxWattsPerMinute - recent)
        }
        recentChanges.append(change)
        if recentChanges.count > windowLength { recentChanges.removeFirst(recentChanges.count - windowLength) }
        return currentTarget + change
    }

    /// Forget the error history, for example after a guard changed power.
    public mutating func reset() {
        previousError = nil
        recentChanges.removeAll()
    }
}
