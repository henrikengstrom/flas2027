/// Fixed watts for testing days or riders whose heart rate is altered by
/// medication. Heart rate is only watched: 90 s above the Zone 2 ceiling trims
/// 5 W, repeating every 90 s while it stays above.
public struct HoldPower: Sendable, Equatable {
    public static let trimWatts = 5.0
    public static let trimAfterSeconds = 90.0

    public var watts: Double
    private var aboveSince: Double?

    public init(watts: Double) {
        self.watts = watts
    }

    public mutating func evaluate(t: Double, heartRate: Double?, zone2Ceiling: Int) -> Double {
        guard let hr = heartRate, hr > Double(zone2Ceiling) else {
            aboveSince = nil
            return watts
        }
        aboveSince = aboveSince ?? t
        if t - aboveSince! >= Self.trimAfterSeconds {
            watts -= Self.trimWatts
            aboveSince = t
        }
        return watts
    }
}
