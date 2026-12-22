import XCTest
@testable import FlasCore

final class ZoneTests: XCTestCase {
    private func profile(rest: Int? = 52, max: Int? = 176, lthr: Int? = nil, age: Int = 45) -> RiderProfile {
        var p = RiderProfile.example
        p.restingHR = rest
        p.maxHR = max
        p.lthr = lthr
        p.age = age
        return p
    }

    func testHeartRateReserveTable() {
        let table = ZoneCalculator.table(for: profile(), ceilingAdjustment: 0)
        XCTAssertEqual(table.lowerBounds, [114, 126, 139, 151, 164])
        XCTAssertEqual(table.zone2, 126...138)
        XCTAssertEqual(table.method, .heartRateReserve)
        XCTAssertEqual(table.range(zone: 5), 164...176)
        XCTAssertEqual(table.range(zone: 1), 114...125)
    }

    func testZonesFallBackToAgeFormula() {
        let table = ZoneCalculator.table(for: profile(rest: nil, max: nil, age: 45), ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .ageFormula)
        XCTAssertEqual(table.maxHR, 177)          // 208 − 0.7·45 = 176.5 → 177
        // rest 60 default: reserve 117 → Z2 lower 60 + 0.6·117 = 130.2 → 130
        XCTAssertEqual(table.zone2.lowerBound, 130)
    }

    func testLTHRTable() {
        let table = ZoneCalculator.table(for: profile(lthr: 160), ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .lthr)
        XCTAssertEqual(table.zone2, 130...143)
    }

    func testTargetPosition() {
        let table = ZoneCalculator.table(for: profile(), ceilingAdjustment: 0)
        XCTAssertEqual(table.target(position: 2.0 / 3.0), 134)
        XCTAssertEqual(table.target(position: 0.5), 132)
    }

    func testCeilingAdjustment() {
        let table = ZoneCalculator.table(for: profile(), ceilingAdjustment: 2)
        XCTAssertEqual(table.zone2, 126...140)
        XCTAssertEqual(table.range(zone: 3).lowerBound, 141)
    }

    func testZoneStateAndNumber() {
        let table = ZoneCalculator.table(for: profile(), ceilingAdjustment: 0)
        XCTAssertEqual(table.state(for: 120), .below)
        XCTAssertEqual(table.state(for: 130), .inZone)
        XCTAssertEqual(table.state(for: 138.4), .inZone)
        XCTAssertEqual(table.state(for: 139.6), .above)
        XCTAssertEqual(table.zone(for: 100), 1)
        XCTAssertEqual(table.zone(for: 145), 3)
        XCTAssertEqual(table.zone(for: 190), 5)
    }

    func testDecoupling() {
        let power = Array(repeating: 180.0, count: 1200)
        let hr = Array(repeating: 130.0, count: 600) + Array(repeating: 134.0, count: 600)
        let drift = DriftCheck.decouplingPercent(power: power, heartRate: hr)
        XCTAssertEqual(drift ?? 0, 2.985, accuracy: 0.01)
        XCTAssertEqual(DriftCheck.ceilingNudge(decoupling: 2.985), 2)
        XCTAssertEqual(DriftCheck.ceilingNudge(decoupling: 4.2), 0)
        XCTAssertEqual(DriftCheck.ceilingNudge(decoupling: 6), -2)
        XCTAssertNil(DriftCheck.decouplingPercent(power: Array(power.prefix(500)), heartRate: Array(hr.prefix(500))))
    }

    func testDriftAdjustmentIsClamped() {
        XCTAssertEqual(DriftCheck.applying(nudge: 2, to: 7), 8)
        XCTAssertEqual(DriftCheck.applying(nudge: -2, to: -8), -8)
    }
}
