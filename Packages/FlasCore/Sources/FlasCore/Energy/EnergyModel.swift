/// Power first, heart rate as the correction. All rates in kcal per minute.
public struct EnergyModel: Sendable {
    public let profile: RiderProfile

    public init(profile: RiderProfile) {
        self.profile = profile
    }

    /// ACSM leg-cycling equation, absolute form. The 7·mass term covers resting
    /// burn plus the cost of moving the legs. Valid for roughly 50–200 W.
    public static func vo2LitresPerMinute(power: Double, massKg: Double) -> Double {
        (10.8 * power + 7 * massKg) / 1000
    }

    /// Weir: energy per litre of oxygen for a given respiratory exchange ratio.
    public static func kcalPerLitre(rer: Double) -> Double {
        3.941 + 1.106 * rer
    }

    /// Total (gross) energy rate while pedalling. A measured lab efficiency
    /// replaces the ACSM step.
    public func totalKcalPerMinute(power: Double, rer: Double) -> Double {
        if let efficiency = profile.labEfficiency, efficiency > 0 {
            return max(power, 0) * 60 / 4184 / efficiency
        }
        return Self.vo2LitresPerMinute(power: max(power, 0), massKg: profile.massKg) * Self.kcalPerLitre(rer: rer)
    }

    /// Katch–McArdle resting burn from lean mass.
    public func restingKcalPerMinute() -> Double {
        (370 + 21.6 * profile.leanMassKg) / 1440
    }

    /// Keytel et al. 2005 (J Sports Sci 23:289), heart-rate-only, for seconds
    /// without power. Never below resting.
    public func heartRateKcalPerMinute(heartRate: Double) -> Double {
        let mass = profile.massKg
        let age = Double(profile.age)
        let kJ: Double = switch profile.sex {
        case .male: -55.0969 + 0.6309 * heartRate + 0.1988 * mass + 0.2017 * age
        case .female: -20.4022 + 0.4472 * heartRate - 0.1263 * mass + 0.074 * age
        }
        return max(kJ / 4.184, restingKcalPerMinute())
    }

    /// Model part of the uncertainty band for power-based energy, as a fraction:
    /// 7 % (3 % with a lab efficiency), plus 2 points when body fat is a default.
    public var modelBandFraction: Double {
        (profile.labEfficiency != nil ? 0.03 : 0.07) + (profile.bodyFatPercent == nil ? 0.02 : 0)
    }

    /// Heart-rate energy (Keytel) is good to about ±20 %.
    public static let heartRateBandFraction = 0.20

    /// Band in kcal: power-based energy at the model fraction, estimated energy at ±20 %.
    public func band(totalKcal: Double, estimatedKcal: Double) -> Double {
        let estimated = min(max(estimatedKcal, 0), totalKcal)
        return (totalKcal - estimated) * modelBandFraction + estimated * Self.heartRateBandFraction
    }
}
