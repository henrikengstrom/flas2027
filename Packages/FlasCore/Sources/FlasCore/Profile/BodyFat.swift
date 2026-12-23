import Foundation

public enum BodyFat {
    /// US Navy tape method (Hodgdon & Beckett 1984), measurements in cm.
    /// Female needs the hip. Nil when the measurements cannot be right.
    public static func navy(sex: Sex, heightCm: Double, neckCm: Double, waistCm: Double, hipCm: Double?) -> Double? {
        let inch = 2.54
        let height = heightCm / inch, neck = neckCm / inch, waist = waistCm / inch
        let percent: Double
        switch sex {
        case .male:
            guard waist > neck else { return nil }
            percent = 86.010 * log10(waist - neck) - 70.041 * log10(height) + 36.76
        case .female:
            guard let hipCm else { return nil }
            let hip = hipCm / inch
            guard waist + hip > neck else { return nil }
            percent = 163.205 * log10(waist + hip - neck) - 97.684 * log10(height) - 78.387
        }
        return (2...60).contains(percent) ? percent : nil
    }
}
