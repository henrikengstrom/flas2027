import XCTest
@testable import FlasCore

final class FTMSCodecTests: XCTestCase {
    func testParsesSpeedCadencePower() {
        // flags 0x0044: cadence (bit 2) + power (bit 6); bit 0 clear, so speed present.
        let bytes: [UInt8] = [0x44, 0x00, 0xC4, 0x09, 0xB0, 0x00, 0xB0, 0x00]
        let data = IndoorBikeData.parse(bytes)
        XCTAssertEqual(data?.speedKmh ?? 0, 25.0, accuracy: 0.001)
        XCTAssertEqual(data?.cadenceRpm ?? 0, 88.0, accuracy: 0.001)
        XCTAssertEqual(data?.powerWatts, 176)
        XCTAssertNil(data?.heartRate)
    }

    func testParsesHeartRateAfterEnergy() {
        // flags: bit 0 (no speed), bit 6 power, bit 8 energy, bit 9 heart rate = 0x0341
        let bytes: [UInt8] = [0x41, 0x03,
                              0xC8, 0x00,                    // power 200
                              0x10, 0x00, 0x20, 0x00, 0x05,  // expended energy (skipped)
                              0x85]                          // heart rate 133
        let data = IndoorBikeData.parse(bytes)
        XCTAssertNil(data?.speedKmh)
        XCTAssertEqual(data?.powerWatts, 200)
        XCTAssertEqual(data?.heartRate, 133)
    }

    func testTruncatedPacketReturnsNil() {
        // flags claim power, speed present, but the packet ends after speed.
        XCTAssertNil(IndoorBikeData.parse([0x40, 0x00, 0xC4, 0x09]))
        XCTAssertNil(IndoorBikeData.parse([0x40]))
    }

    func testNegativePowerParses() {
        let bytes: [UInt8] = [0x41, 0x00, 0xFF, 0xFF]
        XCTAssertEqual(IndoorBikeData.parse(bytes)?.powerWatts, -1)
    }

    func testSetTargetPowerBytes() {
        XCTAssertEqual(ControlPointCommand.setTargetPower(176).bytes, [0x05, 0xB0, 0x00])
        XCTAssertEqual(ControlPointCommand.setTargetPower(-1).bytes, [0x05, 0xFF, 0xFF])
        XCTAssertEqual(ControlPointCommand.requestControl.bytes, [0x00])
        XCTAssertEqual(ControlPointCommand.reset.bytes, [0x01])
        XCTAssertEqual(ControlPointCommand.startOrResume.bytes, [0x07])
    }

    func testPowerRange() {
        let range = PowerRange.parse([0x00, 0x00, 0xD0, 0x07, 0x01, 0x00])
        XCTAssertEqual(range, PowerRange(minimum: 0, maximum: 2000, increment: 1))
        XCTAssertNil(PowerRange.parse([0x00, 0x00]))
    }

    func testControlPointResponse() {
        let ok = ControlPointResponse.parse([0x80, 0x05, 0x01])
        XCTAssertEqual(ok?.requestOpCode, 0x05)
        XCTAssertEqual(ok?.isSuccess, true)
        let refused = ControlPointResponse.parse([0x80, 0x00, 0x05])
        XCTAssertEqual(refused?.isSuccess, false)
        XCTAssertNil(ControlPointResponse.parse([0x05, 0x00, 0x01]))
    }

    func testUUIDs() {
        XCTAssertEqual(FTMSUUID.service, "1826")
        XCTAssertEqual(FTMSUUID.controlPoint, "2AD9")
    }
    // MARK: Sprint load (PRD 003)

    func testMachineFeaturesTargetBits() {
        let f = MachineFeatures.parse([0, 0, 0, 0, 0x0C, 0x20, 0, 0])
        XCTAssertEqual(f, MachineFeatures(resistanceTarget: true, powerTarget: true, simulation: true))
        XCTAssertEqual(MachineFeatures.parse([0, 0, 0, 0, 0x08, 0, 0, 0]),
                       MachineFeatures(resistanceTarget: false, powerTarget: true, simulation: false))
        XCTAssertNil(MachineFeatures.parse([0, 0, 0, 0, 0x0C, 0x20, 0]))
    }

    func testResistanceRange() {
        XCTAssertEqual(ResistanceRange.parse([0, 0, 0xE8, 0x03, 0x0A, 0x00]), ResistanceRange(minimum: 0, maximum: 100, increment: 1))
        XCTAssertNil(ResistanceRange.parse([0, 0, 0xE8, 0x03, 0x0A]))
    }

    func testSimulationBytes() {
        XCTAssertEqual(ControlPointCommand.setSimulation(gradePercent: 8).bytes, [0x11, 0x00, 0x00, 0x20, 0x03, 0x28, 0x33])
        XCTAssertEqual(ControlPointCommand.setSimulation(gradePercent: -1).bytes, [0x11, 0x00, 0x00, 0x9C, 0xFF, 0x28, 0x33])
        XCTAssertEqual(ControlPointCommand.setSimulation(gradePercent: 8).opCode, 0x11)
    }

    func testResistanceBytesAreSint16AtOneTenth() {
        XCTAssertEqual(ControlPointCommand.setTargetResistance(12.5).bytes, [0x04, 125, 0x00])
        XCTAssertEqual(ControlPointCommand.setTargetResistance(100).bytes, [0x04, 0xE8, 0x03])
        XCTAssertEqual(ControlPointCommand.setTargetResistance(12.5).opCode, 0x04)
    }

    func testResistanceRangeUUID() {
        XCTAssertEqual(FTMSUUID.resistanceRange, "2AD6")
    }
}
