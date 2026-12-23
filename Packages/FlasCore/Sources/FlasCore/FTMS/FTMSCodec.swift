// Fitness Machine Service (Bluetooth SIG FTMS 1.0) byte encoding and parsing.
// Pure bytes in, values out, so it is testable without CoreBluetooth.

/// 16-bit UUID strings, as CoreBluetooth's `CBUUID(string:)` accepts them.
public enum FTMSUUID {
    public static let service = "1826"
    public static let feature = "2ACC"
    public static let indoorBikeData = "2AD2"
    public static let supportedPowerRange = "2AD8"
    public static let resistanceRange = "2AD6"
    public static let controlPoint = "2AD9"
    public static let machineStatus = "2ADA"
}

/// Little-endian reader that returns nil instead of reading past the end.
struct ByteCursor {
    private let bytes: [UInt8]
    private(set) var offset = 0

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    mutating func uint8() -> UInt8? {
        guard offset < bytes.count else { return nil }
        defer { offset += 1 }
        return bytes[offset]
    }

    mutating func uint16() -> UInt16? {
        guard offset + 2 <= bytes.count else { return nil }
        defer { offset += 2 }
        return UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
    }

    mutating func int16() -> Int16? {
        uint16().map { Int16(bitPattern: $0) }
    }

    mutating func skip(_ count: Int) -> Bool {
        guard offset + count <= bytes.count else { return false }
        offset += count
        return true
    }
}

/// One Indoor Bike Data (0x2AD2) notification. Fields the trainer did not send are nil.
public struct IndoorBikeData: Equatable, Sendable {
    public var speedKmh: Double?
    public var cadenceRpm: Double?
    public var powerWatts: Int?
    public var heartRate: Int?

    public init(speedKmh: Double? = nil, cadenceRpm: Double? = nil, powerWatts: Int? = nil, heartRate: Int? = nil) {
        self.speedKmh = speedKmh
        self.cadenceRpm = cadenceRpm
        self.powerWatts = powerWatts
        self.heartRate = heartRate
    }

    /// Parses the flags field and every field it announces, in specification order.
    /// Returns nil if the packet is shorter than its flags claim.
    public static func parse(_ bytes: [UInt8]) -> IndoorBikeData? {
        var cursor = ByteCursor(bytes)
        guard let flags = cursor.uint16() else { return nil }
        func has(_ bit: Int) -> Bool { flags & (1 << bit) != 0 }
        var result = IndoorBikeData()

        // Bit 0 is "More Data": instantaneous speed is present when it is clear.
        if !has(0) {
            guard let raw = cursor.uint16() else { return nil }
            result.speedKmh = Double(raw) / 100
        }
        if has(1) { guard cursor.skip(2) else { return nil } }          // average speed
        if has(2) {
            guard let raw = cursor.uint16() else { return nil }
            result.cadenceRpm = Double(raw) / 2
        }
        if has(3) { guard cursor.skip(2) else { return nil } }          // average cadence
        if has(4) { guard cursor.skip(3) else { return nil } }          // total distance
        if has(5) { guard cursor.skip(2) else { return nil } }          // resistance level
        if has(6) {
            guard let raw = cursor.int16() else { return nil }
            result.powerWatts = Int(raw)
        }
        if has(7) { guard cursor.skip(2) else { return nil } }          // average power
        if has(8) { guard cursor.skip(5) else { return nil } }          // expended energy
        if has(9) {
            guard let raw = cursor.uint8() else { return nil }
            result.heartRate = Int(raw)
        }
        if has(10) { guard cursor.skip(1) else { return nil } }         // metabolic equivalent
        if has(11) { guard cursor.skip(2) else { return nil } }         // elapsed time
        if has(12) { guard cursor.skip(2) else { return nil } }         // remaining time
        return result
    }
}

/// Supported Power Range (0x2AD8): the clamps the trainer accepts.
public struct PowerRange: Equatable, Sendable, Codable {
    public var minimum: Int
    public var maximum: Int
    public var increment: Int

    public init(minimum: Int, maximum: Int, increment: Int) {
        self.minimum = minimum
        self.maximum = maximum
        self.increment = increment
    }

    public static func parse(_ bytes: [UInt8]) -> PowerRange? {
        var cursor = ByteCursor(bytes)
        guard let minimum = cursor.int16(), let maximum = cursor.int16(), let increment = cursor.uint16() else {
            return nil
        }
        return PowerRange(minimum: Int(minimum), maximum: Int(maximum), increment: Int(increment))
    }
}

/// Commands written to the Fitness Machine Control Point (0x2AD9).
public enum ControlPointCommand: Equatable, Sendable {
    case requestControl
    case reset
    case setTargetPower(Int)
    /// Unitless resistance level; sent as SINT16 at 0.1 resolution, like 0x2AD6.
    case setTargetResistance(Double)
    /// Indoor Bike Simulation Parameters with no wind, Crr 0.004 and Cw 0.51 kg/m.
    case setSimulation(gradePercent: Double)
    case startOrResume

    /// A target the trainer holds; a newer one makes any queued one moot.
    public var isTarget: Bool {
        switch self {
        case .setTargetPower, .setTargetResistance, .setSimulation: true
        default: false
        }
    }

    public var opCode: UInt8 {
        switch self {
        case .requestControl: 0x00
        case .reset: 0x01
        case .setTargetPower: 0x05
        case .setTargetResistance: 0x04
        case .setSimulation: 0x11
        case .startOrResume: 0x07
        }
    }

    public var bytes: [UInt8] {
        switch self {
        case .setTargetPower(let watts):
            let clamped = Int16(clamping: watts)
            let raw = UInt16(bitPattern: clamped)
            return [opCode, UInt8(raw & 0xFF), UInt8(raw >> 8)]
        case .setTargetResistance(let level):
            return [opCode] + Self.int16((level * 10).rounded())
        case .setSimulation(let grade):
            return [opCode] + Self.int16(0) + Self.int16((grade * 100).rounded()) + [40, 51]
        default:
            return [opCode]
        }
    }
}

extension ControlPointCommand {
    static func int16(_ value: Double) -> [UInt8] {
        let raw = UInt16(bitPattern: Int16(clamping: Int(value)))
        return [UInt8(raw & 0xFF), UInt8(raw >> 8)]
    }
}

/// Fitness Machine Feature (0x2ACC): the target settings the trainer accepts.
public struct MachineFeatures: Equatable, Sendable {
    public var resistanceTarget: Bool
    public var powerTarget: Bool
    public var simulation: Bool

    public init(resistanceTarget: Bool, powerTarget: Bool, simulation: Bool) {
        self.resistanceTarget = resistanceTarget
        self.powerTarget = powerTarget
        self.simulation = simulation
    }

    /// Eight bytes: machine features (UINT32), then target setting features (UINT32).
    public static func parse(_ bytes: [UInt8]) -> MachineFeatures? {
        guard bytes.count >= 8 else { return nil }
        let target = UInt32(bytes[4]) | UInt32(bytes[5]) << 8 | UInt32(bytes[6]) << 16 | UInt32(bytes[7]) << 24
        return MachineFeatures(resistanceTarget: target & (1 << 2) != 0, powerTarget: target & (1 << 3) != 0,
                               simulation: target & (1 << 13) != 0)
    }
}

/// Supported Resistance Level Range (0x2AD6): SINT16, SINT16, UINT16, all at 0.1.
public struct ResistanceRange: Equatable, Sendable {
    public var minimum: Double
    public var maximum: Double
    public var increment: Double

    public init(minimum: Double, maximum: Double, increment: Double) {
        self.minimum = minimum
        self.maximum = maximum
        self.increment = increment
    }

    public static func parse(_ bytes: [UInt8]) -> ResistanceRange? {
        var cursor = ByteCursor(bytes)
        guard let minimum = cursor.int16(), let maximum = cursor.int16(), let increment = cursor.uint16() else { return nil }
        return ResistanceRange(minimum: Double(minimum) / 10, maximum: Double(maximum) / 10, increment: Double(increment) / 10)
    }

    /// The level at a share of the range, snapped to the increment.
    public func level(at fraction: Double) -> Double {
        let raw = minimum + min(max(fraction, 0), 1) * (maximum - minimum)
        guard increment > 0 else { return raw }
        return min(max((raw / increment).rounded() * increment, minimum), maximum)
    }
}

/// The trainer's indication in answer to a control point write: [0x80, request op code, result].
public struct ControlPointResponse: Equatable, Sendable {
    public var requestOpCode: UInt8
    public var result: UInt8

    /// 0x01 success; 0x02 not supported; 0x03 invalid parameter; 0x04 failed; 0x05 control not permitted.
    public var isSuccess: Bool { result == 0x01 }

    public static func parse(_ bytes: [UInt8]) -> ControlPointResponse? {
        guard bytes.count >= 3, bytes[0] == 0x80 else { return nil }
        return ControlPointResponse(requestOpCode: bytes[1], result: bytes[2])
    }
}
