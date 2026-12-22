/// Picks the best zone method the profile supports: Zone 2 set by the rider,
/// then typed LTHR, then heart rate reserve (resting and max HR
/// known), then the age formula.
public enum ZoneCalculator {
    static let reserveFractions = [0.5, 0.6, 0.7, 0.8, 0.9]
    static let lthrFractions = [0.70, 0.81, 0.90, 0.94, 1.00]
    static let defaultRestingHR = 60

    public static func ageFormulaMaxHR(age: Int) -> Int {
        Int((208 - 0.7 * Double(age)).rounded())
    }

    /// How far under the age estimate a year's highest heart rate may sit and
    /// still count as a max effort. The estimate's own spread is about ±10 bpm.
    public static let plausibleMaxMargin = 15

    /// A year's highest heart rate far below the age estimate means no
    /// all-out effort was recorded, not a low max: zones from it would be too low.
    public static func isPlausibleMax(observed: Int, age: Int) -> Bool {
        observed >= ageFormulaMaxHR(age: age) - plausibleMaxMargin
    }

    public static func table(for profile: RiderProfile, ceilingAdjustment: Int) -> ZoneTable {
        let fallbackMax = profile.maxHR ?? ageFormulaMaxHR(age: profile.age)

        if let ceiling = profile.zone2Ceiling {
            return customTable(floor: profile.zone2Floor, ceiling: ceiling, rest: profile.restingHR ?? defaultRestingHR,
                               max: fallbackMax, ceilingAdjustment: ceilingAdjustment)
        }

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

    /// Zone 2 as the rider set it. With a bottom too, every zone takes Zone 2's
    /// width; with only a top, the reserve table's widths shift to fit under it.
    /// Zones 4 and 5 stay in order and under max HR.
    private static func customTable(floor: Int?, ceiling: Int, rest: Int, max maxHR: Int, ceilingAdjustment: Int) -> ZoneTable {
        var bounds: [Int]
        if let floor, floor <= ceiling {
            let width = ceiling + 1 - floor
            bounds = [floor - width, floor, ceiling + 1, ceiling + 1 + width, ceiling + 1 + 2 * width]
        } else {
            let reserve = Double(maxHR - rest)
            let shift = Double(ceiling + 1) - (Double(rest) + reserveFractions[2] * reserve)
            bounds = reserveFractions.map { Int((Double(rest) + $0 * reserve + shift).rounded()) }
            bounds[2] = ceiling + 1
        }
        for index in 3...4 {
            bounds[index] = Swift.max(Swift.min(bounds[index], maxHR - (4 - index)), bounds[index - 1] + 1)
        }
        return ZoneTable(lowerBounds: bounds, maxHR: maxHR, method: .custom, ceilingAdjustment: ceilingAdjustment)
    }

    private static func reserveTable(rest: Int, max maxHR: Int, method: ZoneMethod, ceilingAdjustment: Int) -> ZoneTable {
        let reserve = Double(maxHR - rest)
        let bounds = reserveFractions.map { Int((Double(rest) + $0 * reserve).rounded()) }
        return ZoneTable(lowerBounds: bounds, maxHR: maxHR, method: method, ceilingAdjustment: ceilingAdjustment)
    }
}
