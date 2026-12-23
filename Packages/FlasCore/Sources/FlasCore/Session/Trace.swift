import Foundation

/// One second of a ride, 12 bytes on disk. 0 means missing.
public struct TraceRecord: Equatable, Sendable {
    public var t: UInt32
    public var power: Int16
    public var cadence: UInt8
    public var heartRate: UInt8
    public var target: Int16
    public var phase: UInt8
    /// Bit 0: trainer connected. Bit 1: heart rate present. Bit 2: a guard was active.
    public var flags: UInt8

    public init(t: UInt32, power: Int16, cadence: UInt8, heartRate: UInt8, target: Int16, phase: UInt8, flags: UInt8) {
        self.t = t
        self.power = power
        self.cadence = cadence
        self.heartRate = heartRate
        self.target = target
        self.phase = phase
        self.flags = flags
    }
}

/// Little-endian fixed-size records, so a replay can read any second directly.
public enum TraceCodec {
    public static let recordSize = 12

    public static func encode(_ records: [TraceRecord]) -> Data {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(records.count * recordSize)
        for r in records {
            bytes += [UInt8(r.t & 0xFF), UInt8(r.t >> 8 & 0xFF), UInt8(r.t >> 16 & 0xFF), UInt8(r.t >> 24)]
            let power = UInt16(bitPattern: r.power)
            bytes += [UInt8(power & 0xFF), UInt8(power >> 8)]
            bytes += [r.cadence, r.heartRate]
            let target = UInt16(bitPattern: r.target)
            bytes += [UInt8(target & 0xFF), UInt8(target >> 8)]
            bytes += [r.phase, r.flags]
        }
        return Data(bytes)
    }

    public static func decode(_ data: Data) -> [TraceRecord] {
        let bytes = [UInt8](data)
        var records: [TraceRecord] = []
        var i = 0
        while i + recordSize <= bytes.count {
            let t = UInt32(bytes[i]) | UInt32(bytes[i + 1]) << 8 | UInt32(bytes[i + 2]) << 16 | UInt32(bytes[i + 3]) << 24
            let power = Int16(bitPattern: UInt16(bytes[i + 4]) | UInt16(bytes[i + 5]) << 8)
            let target = Int16(bitPattern: UInt16(bytes[i + 8]) | UInt16(bytes[i + 9]) << 8)
            records.append(TraceRecord(t: t, power: power, cadence: bytes[i + 6], heartRate: bytes[i + 7],
                                       target: target, phase: bytes[i + 10], flags: bytes[i + 11]))
            i += recordSize
        }
        return records
    }
}
