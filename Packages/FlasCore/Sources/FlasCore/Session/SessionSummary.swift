import Foundation

/// What a finished ride leaves behind. Codable for local history.
public struct SessionSummary: Codable, Equatable, Sendable {
    public var startDate: Date
    public var elapsed: Double
    public var plan: SessionPlan
    public var totalKcal: Double
    public var activeKcal: Double
    /// Model band, kcal either side of the total.
    public var band: Double
    public var fatGrams: Double
    public var carbGrams: Double
    public var workKJ: Double
    public var wahooKcal: Double
    /// Apple's own total for the same workout (filled in by the app).
    public var appleKcal: Double?
    public var inZoneSeconds: Double
    public var driftPercent: Double?
    /// Average power over the hold: the Zone 2 power trend point.
    public var zone2Power: Double?
    public var averageHoldHR: Double?
    public var recoveryBpm: Double?
    public var zoneMethod: ZoneMethod
    public var heartRateEstimatedSeconds: Int
    public var talkTests: [Bool]

    public init(
        startDate: Date, elapsed: Double, plan: SessionPlan, totalKcal: Double, activeKcal: Double,
        band: Double, fatGrams: Double, carbGrams: Double, workKJ: Double, wahooKcal: Double,
        appleKcal: Double? = nil, inZoneSeconds: Double, driftPercent: Double?, zone2Power: Double?,
        averageHoldHR: Double?, recoveryBpm: Double?, zoneMethod: ZoneMethod,
        heartRateEstimatedSeconds: Int, talkTests: [Bool]
    ) {
        self.startDate = startDate
        self.elapsed = elapsed
        self.plan = plan
        self.totalKcal = totalKcal
        self.activeKcal = activeKcal
        self.band = band
        self.fatGrams = fatGrams
        self.carbGrams = carbGrams
        self.workKJ = workKJ
        self.wahooKcal = wahooKcal
        self.appleKcal = appleKcal
        self.inZoneSeconds = inZoneSeconds
        self.driftPercent = driftPercent
        self.zone2Power = zone2Power
        self.averageHoldHR = averageHoldHR
        self.recoveryBpm = recoveryBpm
        self.zoneMethod = zoneMethod
        self.heartRateEstimatedSeconds = heartRateEstimatedSeconds
        self.talkTests = talkTests
    }

    /// Band as a whole percentage of the total, for the summary line.
    public var bandPercent: Int {
        totalKcal > 0 ? Int((band / totalKcal * 100).rounded()) : 0
    }
}
