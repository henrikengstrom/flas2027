/// Where heart rate sits relative to Zone 2.
public enum ZoneState: String, Codable, Sendable {
    case below, inZone, above
}

public enum ZoneMethod: String, Codable, Sendable {
    case ageFormula, heartRateReserve, lthr, custom

    /// Shown under the zones so the rider can tell a guess from a measurement.
    public var label: String {
        switch self {
        case .ageFormula: "Age formula"
        case .heartRateReserve: "Heart rate reserve"
        case .lthr: "Threshold heart rate"
        case .custom: "Set by you"
        }
    }
}

/// Five heart-rate zones. Each zone runs from its lower bound to one below the
/// next zone's lower bound; Zone 5 runs to max HR.
public struct ZoneTable: Codable, Equatable, Sendable {
    /// Lower bounds of Z1…Z5 before any drift adjustment.
    public var lowerBounds: [Int]
    public var maxHR: Int
    public var method: ZoneMethod
    /// Learned nudge to the Zone 2 ceiling (moves the Z3 lower bound).
    public var ceilingAdjustment: Int

    public init(lowerBounds: [Int], maxHR: Int, method: ZoneMethod, ceilingAdjustment: Int = 0) {
        precondition(lowerBounds.count == 5, "five zones")
        self.lowerBounds = lowerBounds
        self.maxHR = maxHR
        self.method = method
        self.ceilingAdjustment = ceilingAdjustment
    }

    private var effectiveLowerBounds: [Int] {
        var bounds = lowerBounds
        bounds[2] += ceilingAdjustment
        return bounds
    }

    /// Zone 1…5 as a closed range of whole beats.
    public func range(zone: Int) -> ClosedRange<Int> {
        let bounds = effectiveLowerBounds
        let index = min(max(zone, 1), 5) - 1
        let lower = bounds[index]
        let upper = index == 4 ? max(maxHR, lower) : max(bounds[index + 1] - 1, lower)
        return lower...upper
    }

    public var zone2: ClosedRange<Int> { range(zone: 2) }

    /// Zone number for a heart rate; anything under Z1 counts as Z1, over max as Z5.
    public func zone(for hr: Double) -> Int {
        let beats = Int(hr.rounded())
        let bounds = effectiveLowerBounds
        var zone = 1
        for (index, lower) in bounds.enumerated() where beats >= lower {
            zone = index + 1
        }
        return zone
    }

    public func state(for hr: Double) -> ZoneState {
        let beats = Int(hr.rounded())
        if beats < zone2.lowerBound { return .below }
        if beats > zone2.upperBound { return .above }
        return .inZone
    }

    /// A target inside Zone 2: 0 is the floor, 1 the ceiling.
    public func target(position: Double) -> Int {
        let z2 = zone2
        return Int((Double(z2.lowerBound) + position * Double(z2.upperBound - z2.lowerBound)).rounded())
    }
}
