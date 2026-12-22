/// Running energy totals, fed once a second.
public struct EnergyLedger: Sendable, Equatable {
    public let model: EnergyModel
    public private(set) var workKJ: Double = 0
    public private(set) var totalKcal: Double = 0
    public private(set) var activeKcal: Double = 0
    public private(set) var fatGrams: Double = 0
    public private(set) var carbGrams: Double = 0
    /// Seconds whose energy came from heart rate (no power: coasting, dropped link).
    public private(set) var heartRateEstimatedSeconds: Int = 0
    /// Energy booked from heart rate or resting burn rather than measured power.
    public private(set) var estimatedKcal: Double = 0
    /// The energy rate of the last added second, kcal per minute.
    public private(set) var lastRate: Double = 0

    public init(model: EnergyModel) {
        self.model = model
    }

    /// Wahoo's convention: 1 kJ of work printed as 1 kcal.
    public var wahooKcal: Double { workKJ }

    public mutating func add(power: Double?, heartRate: Double?, rer: Double, seconds: Double = 1) {
        let resting = model.restingKcalPerMinute()
        let rate: Double
        if let power, power > 0 {
            workKJ += power * seconds / 1000
            rate = model.totalKcalPerMinute(power: power, rer: rer)
        } else if let heartRate {
            heartRateEstimatedSeconds += Int(seconds.rounded())
            rate = model.heartRateKcalPerMinute(heartRate: heartRate)
        } else {
            if power == nil { heartRateEstimatedSeconds += Int(seconds.rounded()) }
            rate = resting
        }
        let kcal = rate * seconds / 60
        if !(power.map { $0 > 0 } ?? false) { estimatedKcal += kcal }
        lastRate = rate
        totalKcal += kcal
        activeKcal += max(rate - resting, 0) * seconds / 60
        let fat = FuelMix.fatFraction(rer: rer)
        fatGrams += kcal * fat / FuelMix.fatKcalPerGram
        carbGrams += kcal * (1 - fat) / FuelMix.carbKcalPerGram
    }
}

extension EnergyModel: Equatable {
    public static func == (lhs: EnergyModel, rhs: EnergyModel) -> Bool { lhs.profile == rhs.profile }
}
