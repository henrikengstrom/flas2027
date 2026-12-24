import XCTest
@testable import FlasCore

final class TrainerDiscoveryTests: XCTestCase {
    private func kind(_ services: [String], data: [UInt8]? = nil, name: String? = nil) -> SensorKind? {
        SensorKind.classify(services: services, fitnessMachineData: data, name: name)
    }

    func testFitnessMachineIsATrainer() {
        XCTAssertEqual(kind(["1826"]), .trainer)
        XCTAssertEqual(kind(["1826"], data: [0x01, 0x20, 0x00]), .trainer)   // indoor bike bit
    }

    func testTreadmillIsNotATrainer() {
        XCTAssertNil(kind(["1826"], data: [0x01, 0x01, 0x00]))
    }

    func testTacxIsFoundByServiceOrByName() {
        XCTAssertEqual(kind([FECUUID.service.lowercased()]), .trainer)
        XCTAssertEqual(kind(["1818"], name: "Tacx Neo 2T 12345"), .trainer)
    }

    func testPowerMeterIsNotATrainer() {
        XCTAssertNil(kind(["1818"], name: "Assioma"))
        XCTAssertNil(kind([], name: nil))
    }

    func testCadenceSensor() {
        XCTAssertEqual(kind(["1816"], name: "Wahoo CADENCE"), .cadence)
        XCTAssertEqual(kind(["1826", "1816"]), .trainer)
    }

    // MARK: Protocol

    func testStandardProtocolWinsWhenBothAreThere() {
        XCTAssertEqual(TrainerProtocol.choose(services: ["1826", FECUUID.service]), .ftms)
        XCTAssertEqual(TrainerProtocol.choose(services: ["1818", FECUUID.service.lowercased()]), .fec)
        XCTAssertNil(TrainerProtocol.choose(services: ["1818"]))
    }

    // MARK: Sprints

    private func mode(_ name: String, resistance: Bool, simulation: Bool) -> SprintMode {
        SprintMode.choose(name: name, features: MachineFeatures(resistanceTarget: resistance, powerTarget: true, simulation: simulation))
    }

    func testKickrBikeSprintsOnResistance() {
        XCTAssertEqual(mode("KICKR BIKE SHIFT 1234", resistance: true, simulation: true), .resistance)
    }

    func testOtherTrainersSprintOnAHill() {
        XCTAssertEqual(mode("KICKR CORE 1234", resistance: true, simulation: true), .simulation)
        XCTAssertEqual(mode("KICKR BIKE", resistance: false, simulation: true), .simulation)
        XCTAssertEqual(mode("VICTORY", resistance: true, simulation: false), .resistance)
        XCTAssertEqual(mode("VICTORY", resistance: false, simulation: false), .unsupported)
    }
}
