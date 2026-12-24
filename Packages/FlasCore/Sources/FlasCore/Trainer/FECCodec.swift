// ANT+ FE-C pages tunnelled over Tacx's Bluetooth service, for Tacx trainers without
// the standard Fitness Machine Service (NEO 2T and older). Pure bytes in, values out.
// Frame: A4, length 9, message type, channel 5, an 8-byte page, XOR checksum.

public enum FECUUID {
    public static let service = "6E40FEC1-B5A3-F393-E0A9-E50E24DCCA9E"
    /// Trainer to app.
    public static let notify = "6E40FEC2-B5A3-F393-E0A9-E50E24DCCA9E"
    /// App to trainer.
    public static let write = "6E40FEC3-B5A3-F393-E0A9-E50E24DCCA9E"
}

private enum FECFrame {
    static let sync: UInt8 = 0xA4
    static let length: UInt8 = 0x09
    static let acknowledged: UInt8 = 0x4F
    static let channel: UInt8 = 0x05
}

/// Commands to the trainer. FE-C has no control handshake: the last one written holds.
public enum FECCommand: Equatable, Sendable {
    case setTargetPower(Int)
    /// A simulated hill, in percent, with rolling resistance 0.004.
    case setGrade(Double)
    /// No resistance: FE-C has no reset, so this is how the trainer is let go.
    case release

    public var bytes: [UInt8] {
        let page: [UInt8]
        switch self {
        case .setTargetPower(let watts):
            let raw = UInt16(min(max(watts, 0), 4000) * 4)              // 0.25 W
            page = [0x31, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, UInt8(raw & 0xFF), UInt8(raw >> 8)]
        case .setGrade(let percent):
            let raw = UInt16(((min(max(percent, -200), 200) + 200) * 100).rounded())   // 0.01 %, offset −200 %
            page = [0x33, 0xFF, 0xFF, 0xFF, 0xFF, UInt8(raw & 0xFF), UInt8(raw >> 8), 80]   // Crr in 5e-5
        case .release:
            page = [0x30, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0]
        }
        let body = [FECFrame.sync, FECFrame.length, FECFrame.acknowledged, FECFrame.channel] + page
        return body + [body.reduce(0, ^)]
    }
}

/// Page 25, Specific Trainer Data: the only page Flås reads.
public struct FECTrainerData: Equatable, Sendable {
    public var cadenceRpm: Int?
    public var powerWatts: Int?

    public init(cadenceRpm: Int?, powerWatts: Int?) {
        self.cadenceRpm = cadenceRpm
        self.powerWatts = powerWatts
    }

    /// Nil for any other page, and for a frame that is short or fails its checksum.
    public static func parse(_ bytes: [UInt8]) -> FECTrainerData? {
        guard bytes.count >= 13, bytes[0] == FECFrame.sync, bytes[1] == FECFrame.length, bytes[4] == 0x19,
              bytes[0..<13].reduce(0, ^) == 0 else { return nil }
        let cadence = bytes[6]
        let power = Int(bytes[9]) | Int(bytes[10] & 0x0F) << 8
        return FECTrainerData(cadenceRpm: cadence == 0xFF ? nil : Int(cadence), powerWatts: power == 0xFFF ? nil : power)
    }
}
