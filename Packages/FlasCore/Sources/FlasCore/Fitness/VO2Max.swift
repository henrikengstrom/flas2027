/// VO2 max from the peak power of a ramp test.
///
/// Main formula: Storer, Davis & Caiozzo 1990, "Accurate prediction of VO2max
/// in cycle ergometry", Med Sci Sports Exerc 22(5):704–712 (PMID 2233211).
/// 231 healthy adults aged 20–70, cycle ergometer ramp of 15 W/min. Valid only
/// with that ramp: faster ramps raise peak watts and inflate the estimate.
///
/// Cross-check: FRIEND, Kokkinos et al. 2018, Eur J Prev Cardiol, 5,100 tests
/// aged 18–87. Used only to flag results the two formulas disagree on.
public enum VO2MaxFormula {
    /// Storer's standard errors of estimate, ml/min.
    static func standardError(_ sex: Sex) -> Double {
        sex == .male ? 212 : 147
    }

    /// The ages Storer's sample covered.
    public static let formulaAges = 20...70

    /// Two formulas further apart than this, as a share of Storer's value, mark the result uncertain.
    public static let crossCheckTolerance = 0.10

    /// Storer 1990: VO2 max in ml/min (not per kilogram).
    public static func storer(peakWatts: Double, massKg: Double, age: Int, sex: Sex) -> Double {
        let years = Double(age)
        switch sex {
        case .male: return 10.51 * peakWatts + 6.35 * massKg - 10.49 * years + 519.3
        case .female: return 9.39 * peakWatts + 7.7 * massKg - 5.88 * years + 136.7
        }
    }

    /// FRIEND 2018: VO2 max in ml/kg/min. Work rate in kg·m/min is watts × 6.12.
    public static func friend(peakWatts: Double, massKg: Double, sex: Sex) -> Double {
        let slope = sex == .male ? 1.76 : 1.65
        return slope * (peakWatts * 6.12 / massKg) + 3.5
    }

    public static func estimate(peakWatts: Double, massKg: Double, age: Int, sex: Sex) -> VO2MaxEstimate {
        let absolute = storer(peakWatts: peakWatts, massKg: massKg, age: age, sex: sex)
        let relative = absolute / massKg
        let check = friend(peakWatts: peakWatts, massKg: massKg, sex: sex)
        return VO2MaxEstimate(
            mlPerKgMin: relative,
            litresPerMin: absolute / 1000,
            rangeMlPerKgMin: 2 * standardError(sex) / massKg,
            friendMlPerKgMin: check,
            crossCheckAgrees: abs(relative - check) <= crossCheckTolerance * relative,
            outsideFormulaAges: !formulaAges.contains(age),
            formula: "Storer 1990"
        )
    }
}

public struct VO2MaxEstimate: Codable, Equatable, Sendable {
    /// The estimate, ml/kg/min.
    public var mlPerKgMin: Double
    /// The same, absolute: unaffected by weight change.
    public var litresPerMin: Double
    /// Two standard errors either side, ml/kg/min.
    public var rangeMlPerKgMin: Double
    /// FRIEND's figure for the same test.
    public var friendMlPerKgMin: Double
    public var crossCheckAgrees: Bool
    /// The rider's age is outside the ages the formula was built on.
    public var outsideFormulaAges: Bool
    public var formula: String
}
