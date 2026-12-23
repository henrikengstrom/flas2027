public enum Sex: String, Codable, Sendable, CaseIterable {
    case female, male
}

/// Everything about the rider the models need. Filled from Health on first
/// run, confirmed or edited by the rider.
public struct RiderProfile: Codable, Equatable, Sendable {
    public var massKg: Double
    public var heightCm: Double
    public var age: Int
    public var sex: Sex
    public var bodyFatPercent: Double?
    public var restingHR: Int?
    public var maxHR: Int?
    public var lthr: Int?
    public var ftp: Int?
    /// Gross efficiency from a lab test, as a fraction (0.2 = 20 %).
    public var labEfficiency: Double?
    public var onHRMedication: Bool
    public var hoursPerWeek: Double
    /// Zone 2 set by the rider, e.g. the top from a talk test (the highest
    /// heart rate at which they can still talk in full sentences). Beats every
    /// formula when set; the bottom is optional.
    public var zone2Floor: Int?
    public var zone2Ceiling: Int?

    public init(
        massKg: Double, heightCm: Double, age: Int, sex: Sex, bodyFatPercent: Double? = nil,
        restingHR: Int? = nil, maxHR: Int? = nil, lthr: Int? = nil, ftp: Int? = nil,
        labEfficiency: Double? = nil, onHRMedication: Bool = false, hoursPerWeek: Double = 3,
        zone2Floor: Int? = nil, zone2Ceiling: Int? = nil
    ) {
        self.massKg = massKg
        self.heightCm = heightCm
        self.age = age
        self.sex = sex
        self.bodyFatPercent = bodyFatPercent
        self.restingHR = restingHR
        self.maxHR = maxHR
        self.lthr = lthr
        self.ftp = ftp
        self.labEfficiency = labEfficiency
        self.onHRMedication = onHRMedication
        self.hoursPerWeek = hoursPerWeek
        self.zone2Floor = zone2Floor
        self.zone2Ceiling = zone2Ceiling
    }

    /// Body fat if known, otherwise a population default (25 % female, 18 % male).
    public var effectiveBodyFatPercent: Double {
        bodyFatPercent ?? (sex == .female ? 25 : 18)
    }

    public var leanMassKg: Double {
        massKg * (1 - effectiveBodyFatPercent / 100)
    }

    /// The analysis's example rider (its placeholder numbers).
    public static let example = RiderProfile(
        massKg: 85, heightCm: 182, age: 45, sex: .male, bodyFatPercent: 20,
        restingHR: 52, maxHR: 176, hoursPerWeek: 4
    )
}
