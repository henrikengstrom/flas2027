import XCTest
@testable import FlasCore

final class FECCodecTests: XCTestCase {
    /// Published 100 W frame: A4 09 4E 05 31 FF FF FF FF FF 90 01 B9. Flås sends it as an
    /// acknowledged message (4F, as pycycling does for Tacx), which flips the checksum's last bit.
    func testTargetPowerMatchesAPublishedFrame() {
        XCTAssertEqual(FECCommand.setTargetPower(100).bytes,
                       [0xA4, 0x09, 0x4F, 0x05, 0x31, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x90, 0x01, 0xB8])
    }

    func testTargetPowerIsClampedToWhatTheMessageHolds() {
        XCTAssertEqual(Array(FECCommand.setTargetPower(-5).bytes[10...11]), [0x00, 0x00])
        XCTAssertEqual(Array(FECCommand.setTargetPower(9000).bytes[10...11]), [0x80, 0x3E])   // 4000 W
    }

    func testGradeIsOffsetBy200InHundredths() {
        let bytes = FECCommand.setGrade(8).bytes
        // (8 + 200) / 0.01 = 20800 = 0x5140; Crr 0.004 / 5e-5 = 80
        XCTAssertEqual(Array(bytes[4...11]), [0x33, 0xFF, 0xFF, 0xFF, 0xFF, 0x40, 0x51, 0x50])
        XCTAssertEqual(bytes.reduce(0, ^), 0)   // XOR over a whole frame, checksum included
    }

    func testReleaseIsZeroBasicResistance() {
        XCTAssertEqual(Array(FECCommand.release.bytes[4...11]), [0x30, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00])
    }

    private func frame(_ page: [UInt8]) -> [UInt8] {
        let body = [0xA4, 0x09, 0x4E, 0x05] + page
        return body + [body.reduce(0, ^)]
    }

    func testParsesTrainerData() {
        // Page 25: count, cadence 90, accumulated power, power 0x12C = 300 with status bits in the high nibble.
        let data = FECTrainerData.parse(frame([0x19, 0x07, 90, 0x00, 0x10, 0x2C, 0x31, 0x30]))
        XCTAssertEqual(data, FECTrainerData(cadenceRpm: 90, powerWatts: 300))
    }

    func testInvalidMarkersAreNil() {
        XCTAssertEqual(FECTrainerData.parse(frame([0x19, 0x07, 0xFF, 0x00, 0x10, 0xFF, 0x0F, 0x30])),
                       FECTrainerData(cadenceRpm: nil, powerWatts: nil))
    }

    func testOtherPagesAndBrokenFramesAreIgnored() {
        XCTAssertNil(FECTrainerData.parse(frame([0x10, 0x19, 0, 0, 0, 0, 0, 0x30])))
        var corrupt = frame([0x19, 0x07, 90, 0x00, 0x10, 0x2C, 0x01, 0x30])
        corrupt[6] = 20
        XCTAssertNil(FECTrainerData.parse(corrupt))
        XCTAssertNil(FECTrainerData.parse([0xA4, 0x09, 0x4E]))
    }
}
