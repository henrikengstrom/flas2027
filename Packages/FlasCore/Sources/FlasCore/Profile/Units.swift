import Foundation

/// What a body measurement is, so each gets its own unit, step and format.
public enum BodyMeasure: Sendable {
    /// Body weight: kg or lb.
    case weight
    /// Standing height: cm, or feet and inches.
    case height
    /// A tape measurement (neck, waist, hip): cm or in.
    case length
}

/// How the rider reads body measurements. Values are always stored metric;
/// this only changes what is shown and what the crown steps through.
public enum UnitSystem: String, Codable, CaseIterable, Sendable {
    case metric, imperial

    public static let poundsPerKilogram = 2.204_622_62
    public static let centimetresPerInch = 2.54

    /// The region's habit: pounds and inches in the US, metric elsewhere.
    public init(locale: Locale) {
        self = locale.measurementSystem == .us ? .imperial : .metric
    }

    /// Metric value → the value shown.
    public func display(_ metric: Double, _ measure: BodyMeasure) -> Double {
        guard self == .imperial else { return metric }
        switch measure {
        case .weight: return metric * Self.poundsPerKilogram
        case .height, .length: return metric / Self.centimetresPerInch
        }
    }

    /// Shown value → metric, for storing.
    public func metric(_ display: Double, _ measure: BodyMeasure) -> Double {
        guard self == .imperial else { return display }
        switch measure {
        case .weight: return display / Self.poundsPerKilogram
        case .height, .length: return display * Self.centimetresPerInch
        }
    }

    public func unit(_ measure: BodyMeasure) -> String {
        switch (self, measure) {
        case (.metric, .weight): "kg"
        case (.metric, _): "cm"
        case (.imperial, .weight): "lb"
        case (.imperial, .height): "ft"
        case (.imperial, _): "in"
        }
    }

    /// One crown detent.
    public func step(_ measure: BodyMeasure) -> Double {
        switch (self, measure) {
        case (.metric, .weight): 0.5
        case (.imperial, .length): 0.5
        default: 1
        }
    }

    /// A metric range in shown units, widened to whole numbers so the crown's
    /// detents land on round values.
    public func displayRange(_ metric: ClosedRange<Double>, _ measure: BodyMeasure) -> ClosedRange<Double> {
        display(metric.lowerBound, measure).rounded(.down)...display(metric.upperBound, measure).rounded(.up)
    }

    /// The number alone, as the editor shows it: 85.0, 187, 5′11″, 15.0.
    public func number(_ metric: Double, _ measure: BodyMeasure) -> String {
        let value = display(metric, measure)
        switch (self, measure) {
        case (.metric, .weight), (.imperial, .length): return String(format: "%.1f", value)
        case (.imperial, .height):
            let inches = Int(value.rounded())
            return "\(inches / 12)′\(inches % 12)″"
        default: return String(format: "%.0f", value)
        }
    }

    /// With its unit, for a row: 85.0 kg, 187 lb, 182 cm, 5′11″, 15.0 in.
    public func format(_ metric: Double, _ measure: BodyMeasure) -> String {
        let text = number(metric, measure)
        return self == .imperial && measure == .height ? text : "\(text) \(unit(measure))"
    }
}
