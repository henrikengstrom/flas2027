/// Picks the best zone method the profile supports: typed LTHR, then heart
/// rate reserve (resting and max HR known), then the age formula.
public enum ZoneCalculator {
    static let reserveFractions = [0.5, 0.6, 0.7, 0.8, 0.9]
    static let lthrFractions = [0.70, 0.81, 0.90, 0.94, 1.00]
    static let defaultRestingHR = 60

    public static func ageFormulaMaxHR(age: Int) -> Int {
        Int((208 - 0.7 * Double(age)).rounded())
    }

    public static func table(for profile: RiderProfile, ceilingAdjustment: Int) -> ZoneTable {
        let fallbackMax = profile.maxHR ?? ageFormulaMaxHR(age: profile.age)

        if let lthr = profile.lthr {
            let bounds = lthrFractions.map { Int((Double(lthr) * $0).rounded()) }
            return ZoneTable(lowerBounds: bounds, maxHR: max(fallbackMax, lthr), method: .lthr, ceilingAdjustment: ceilingAdjustment)
        }

        if let rest = profile.restingHR, let maxHR = profile.maxHR {
            return reserveTable(rest: rest, max: maxHR, method: .heartRateReserve, ceilingAdjustment: ceilingAdjustment)
        }

        let maxHR = ageFormulaMaxHR(age: profile.age)
        let rest = profile.restingHR ?? defaultRestingHR
        return reserveTable(rest: rest, max: maxHR, method: .ageFormula, ceilingAdjustment: ceilingAdjustment)
    }

    private static func reserveTable(rest: Int, max maxHR: Int, method: ZoneMethod, ceilingAdjustment: Int) -> ZoneTable {
        let reserve = Double(maxHR - rest)
        let bounds = reserveFractions.map { Int((Double(rest) + $0 * reserve).rounded()) }
        return ZoneTable(lowerBounds: bounds, maxHR: maxHR, method: method, ceilingAdjustment: ceilingAdjustment)
    }
}
