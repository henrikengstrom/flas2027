import XCTest
@testable import FlasCore

final class CadenceTests: XCTestCase {
    /// Crank data only: revolutions, then the event time in 1/1024 s.
    private func crank(_ revs: UInt16, _ time: UInt16) -> [UInt8] {
        [0x02, UInt8(revs & 0xFF), UInt8(revs >> 8), UInt8(time & 0xFF), UInt8(time >> 8)]
    }

    func testCadenceFromTwoCrankEvents() {
        var meter = CrankCadence()
        meter.update(crank(10, 0), at: 0)
        XCTAssertNil(meter.rpm(at: 0))
        meter.update(crank(13, 2048), at: 2)          // 3 turns in 2 s
        XCTAssertEqual(meter.rpm(at: 2) ?? 0, 90, accuracy: 0.01)
    }

    func testCountersWrapAround() {
        var meter = CrankCadence()
        meter.update(crank(65535, 65024), at: 0)
        meter.update(crank(1, 512), at: 1)            // 2 turns in 1 s
        XCTAssertEqual(meter.rpm(at: 1) ?? 0, 120, accuracy: 0.01)
    }

    func testWheelDataIsSkipped() {
        var meter = CrankCadence()
        meter.update([0x03, 9, 9, 9, 9, 9, 9, 0, 0, 0, 0], at: 0)
        meter.update([0x03, 9, 9, 9, 9, 9, 9, 1, 0, 0, 4], at: 1)
        XCTAssertEqual(meter.rpm(at: 1) ?? 0, 60, accuracy: 0.01)
    }

    /// Some sensors stop sending when the crank stops. That must read as 0, or the
    /// guards that ease the load never see the legs fail.
    func testStoppedLegsReadZeroEvenWhenTheSensorGoesQuiet() {
        var meter = CrankCadence()
        meter.update(crank(10, 0), at: 0)
        meter.update(crank(11, 1024), at: 1)
        for t in 2...4 { meter.update(crank(11, 1024), at: Double(t)) }
        XCTAssertEqual(meter.rpm(at: 4), 0)
        XCTAssertEqual(meter.rpm(at: 9), 0)
        meter.update(crank(12, 9000), at: 20)         // the first turn after a gap is no rate
        XCTAssertEqual(meter.rpm(at: 20), 0)
        meter.update(crank(13, 10024), at: 21)
        XCTAssertEqual(meter.rpm(at: 21) ?? 0, 60, accuracy: 0.01)
    }

    func testWheelOnlySensorGivesNoCadence() {
        var meter = CrankCadence()
        meter.update([0x01, 9, 9, 9, 9, 9, 9], at: 0)
        XCTAssertNil(meter.rpm(at: 0))
    }

    // MARK: Which source

    func testAPairedSensorWins() {
        var picker = CadencePicker()
        XCTAssertEqual(picker.pick(sensor: 85, trainer: 90, trainerCrank: 91), 85)
        XCTAssertEqual(picker.pick(sensor: nil, trainer: 90, trainerCrank: 91), 90)
    }

    /// Some trainers send a cadence field that is always 0. Taken at face value it
    /// would end a ramp test five seconds in.
    func testATrainerThatOnlySendsZeroHasNoCadence() {
        var picker = CadencePicker()
        XCTAssertNil(picker.pick(sensor: nil, trainer: 0, trainerCrank: nil))
        XCTAssertEqual(picker.pick(sensor: nil, trainer: 0, trainerCrank: 88), 88)
    }

    func testZeroCountsOnceTheTrainerHasShownCadence() {
        var picker = CadencePicker()
        _ = picker.pick(sensor: nil, trainer: 80, trainerCrank: nil)
        XCTAssertEqual(picker.pick(sensor: nil, trainer: 0, trainerCrank: nil), 0)
    }

    // MARK: Warning

    func testWarnsOnceAfterFifteenSecondsOfPowerWithoutCadence() {
        var watch = CadenceWatch()
        let warnings = (0..<60).filter { _ in watch.update(power: 120, cadence: nil) }
        XCTAssertEqual(warnings, [14])
    }

    func testNoWarningWithCadenceOrWithoutPower() {
        var watch = CadenceWatch()
        for _ in 0..<60 {
            XCTAssertFalse(watch.update(power: 120, cadence: 88))
            XCTAssertFalse(watch.update(power: nil, cadence: nil))
            XCTAssertFalse(watch.update(power: 5, cadence: nil))
        }
    }
}
