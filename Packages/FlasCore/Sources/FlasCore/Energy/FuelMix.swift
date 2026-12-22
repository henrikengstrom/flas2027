/// Fuel mix from where heart rate sits against the zones. Grams are estimates.
public enum FuelMix {
    public static let fatKcalPerGram = 9.4
    public static let carbKcalPerGram = 4.1
    public static let unknownRER = 0.88

    /// 0.82 below Zone 2; 0.85 → 0.90 across Zone 2; 0.90 → 0.95 up to the
    /// Zone 3 ceiling; 0.95 above.
    public static func rer(heartRate: Double?, zones: ZoneTable) -> Double {
        guard let hr = heartRate else { return unknownRER }
        let z2 = zones.zone2
        let z3Ceiling = Double(zones.range(zone: 3).upperBound)
        let floor = Double(z2.lowerBound)
        let ceiling = Double(z2.upperBound)
        if hr < floor { return 0.82 }
        if hr <= ceiling {
            return 0.85 + 0.05 * fraction(hr, from: floor, to: ceiling)
        }
        if hr <= z3Ceiling {
            return 0.90 + 0.05 * fraction(hr, from: ceiling, to: z3Ceiling)
        }
        return 0.95
    }

    /// Share of energy from fat for a non-protein RER (0.7 all fat, 1.0 none).
    public static func fatFraction(rer: Double) -> Double {
        min(max((1 - rer) / 0.3, 0), 1)
    }

    private static func fraction(_ x: Double, from a: Double, to b: Double) -> Double {
        b > a ? (x - a) / (b - a) : 0
    }
}
