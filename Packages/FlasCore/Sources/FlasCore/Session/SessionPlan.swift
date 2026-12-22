import Foundation

public enum HoldMode: Codable, Equatable, Sendable {
    /// Hold heart rate on target by steering watts.
    case heartRate
    /// Hold fixed watts; nil means prefill from history.
    case power(Double?)

    public var isPower: Bool {
        if case .power = self { return true }
        return false
    }
}

public enum ZonePosition: String, Codable, CaseIterable, Sendable {
    case low, middle, high

    /// Where in Zone 2 to sit: 0 is the floor, 1 the ceiling.
    public var fraction: Double {
        switch self {
        case .low: 1.0 / 3.0
        case .middle: 0.5
        case .high: 2.0 / 3.0
        }
    }

    public var label: String {
        switch self {
        case .low: "Low"
        case .middle: "Middle"
        case .high: "High"
        }
    }
}

/// What the rider asked for. The duration is the whole ride, warm-up and
/// cool-down included.
public struct SessionPlan: Codable, Equatable, Sendable {
    public static let warmUpSeconds = 540.0
    public static let coolDownSeconds = 300.0
    public static let minimumSeconds = 1800.0

    public var durationSeconds: Double
    public var mode: HoldMode
    public var position: ZonePosition

    public init(durationSeconds: Double, mode: HoldMode = .heartRate, position: ZonePosition = .high) {
        self.durationSeconds = max(durationSeconds, Self.minimumSeconds)
        self.mode = mode
        self.position = position
    }

    public var holdSeconds: Double { durationSeconds - Self.warmUpSeconds - Self.coolDownSeconds }
    public var holdStart: Double { Self.warmUpSeconds }
    public var holdEnd: Double { durationSeconds - Self.coolDownSeconds }

    public func phase(at t: Double) -> Phase {
        if t < holdStart { return .warmUp }
        if t < holdEnd { return .hold }
        if t < durationSeconds { return .coolDown }
        return .finished
    }
}

public enum Phase: String, Codable, Sendable {
    case warmUp, hold, coolDown, finished

    public var rawByte: UInt8 {
        switch self {
        case .warmUp: 0
        case .hold: 1
        case .coolDown: 2
        case .finished: 3
        }
    }
}

/// One second of sensor data, as the engine sees it.
public struct SecondInput: Sendable {
    /// Active seconds since the start (pauses excluded).
    public var t: Double
    public var power: Double?
    public var cadence: Double?
    public var heartRate: Double?
    public var trainerConnected: Bool

    public init(t: Double, power: Double?, cadence: Double?, heartRate: Double?, trainerConnected: Bool) {
        self.t = t
        self.power = power
        self.cadence = cadence
        self.heartRate = heartRate
        self.trainerConnected = trainerConnected
    }
}

public enum SessionEvent: Equatable, Sendable {
    case powerChanged(Int)
    case leftZone(ZoneState)
    case backInZone
    case guardRaised(GuardKind)
    case guardCleared(GuardKind)
    case phaseChanged(Phase)
    case talkTestDue(step: Int)
}

/// What one session teaches the next. Persisted by the app.
public struct LearnedValues: Codable, Equatable, Sendable {
    public var lastWarmUpStart: Double?
    public var lastSlope: Double?
    public var lastHoldPower: Double?
    public var lastSag: Double?
    public var talkTestPassedWatts: Double?
    public var zone2CeilingAdjustment: Int = 0

    public init(
        lastWarmUpStart: Double? = nil, lastSlope: Double? = nil, lastHoldPower: Double? = nil,
        lastSag: Double? = nil, talkTestPassedWatts: Double? = nil, zone2CeilingAdjustment: Int = 0
    ) {
        self.lastWarmUpStart = lastWarmUpStart
        self.lastSlope = lastSlope
        self.lastHoldPower = lastHoldPower
        self.lastSag = lastSag
        self.talkTestPassedWatts = talkTestPassedWatts
        self.zone2CeilingAdjustment = zone2CeilingAdjustment
    }
}
