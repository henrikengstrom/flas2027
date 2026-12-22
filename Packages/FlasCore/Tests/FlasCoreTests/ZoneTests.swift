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

    func testTalkTestCeilingSetsZone2Top() {
        var rider = profile()
        rider.zone2Ceiling = 130
        let table = ZoneCalculator.table(for: rider, ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .custom)
        // Reserve widths (12.4 bpm) kept, shifted so Zone 3 starts at 131.
        XCTAssertEqual(table.lowerBounds, [106, 119, 131, 143, 156])
        XCTAssertEqual(table.zone2, 119...130)
        XCTAssertEqual(table.range(zone: 5), 156...176)
    }

    func testCustomRangeSetsZone2AndOtherZonesTakeItsWidth() {
        var rider = profile()
        rider.zone2Floor = 115
        rider.zone2Ceiling = 130
        let table = ZoneCalculator.table(for: rider, ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .custom)
        // Zone 2 is 16 beats wide; Z1 below it and Z3, Z4 above it are too.
        XCTAssertEqual(table.lowerBounds, [99, 115, 131, 147, 163])
        XCTAssertEqual(table.zone2, 115...130)
        XCTAssertEqual(table.range(zone: 1), 99...114)
        XCTAssertEqual(table.range(zone: 5), 163...176)
    }

    func testCustomRangeNearMaxKeepsZonesInOrderAndUnderMax() {
        var rider = profile()
        rider.zone2Floor = 150
        rider.zone2Ceiling = 165
        let bounds = ZoneCalculator.table(for: rider, ceilingAdjustment: 0).lowerBounds
        XCTAssertEqual(Array(bounds[1...2]), [150, 166])
        XCTAssertEqual(bounds, bounds.sorted())
        XCTAssertEqual(Set(bounds).count, 5)
        XCTAssertLessThanOrEqual(bounds[4], 176)
    }

    func testTalkTestBeatsLTHR() {
        var rider = profile(lthr: 160)
        rider.zone2Ceiling = 130
        let table = ZoneCalculator.table(for: rider, ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .custom)
        XCTAssertEqual(table.zone2.upperBound, 130)
    }

    func testTalkTestWithoutRestOrMaxUsesAgeFormulaWidths() {
        var rider = profile(rest: nil, max: nil, age: 45)
        rider.zone2Ceiling = 130
        let table = ZoneCalculator.table(for: rider, ceilingAdjustment: 0)
        XCTAssertEqual(table.method, .custom)
        XCTAssertEqual(table.zone2.upperBound, 130)
        XCTAssertEqual(table.maxHR, 177)
    }

    func testTalkTestCeilingNearMaxKeepsZonesInOrderAndUnderMax() {
        var rider = profile()
        rider.zone2Ceiling = 172
        let bounds = ZoneCalculator.table(for: rider, ceilingAdjustment: 0).lowerBounds
        XCTAssertEqual(bounds[2], 173)
        XCTAssertEqual(bounds, bounds.sorted())
        XCTAssertEqual(Set(bounds).count, 5)
        XCTAssertLessThanOrEqual(bounds[4], 176)
    }

    func testDriftAdjustmentStillMovesATalkTestCeiling() {
        var rider = profile()
        rider.zone2Ceiling = 130
        XCTAssertEqual(ZoneCalculator.table(for: rider, ceilingAdjustment: -2).zone2, 119...128)
    }

    func testObservedMaxFarBelowAgeEstimateIsNotAMax() {
        // Age 45: 208 − 0.7·45 ≈ 177. A year's highest of 136 is no max effort.
        XCTAssertFalse(ZoneCalculator.isPlausibleMax(observed: 136, age: 45))
        XCTAssertFalse(ZoneCalculator.isPlausibleMax(observed: 161, age: 45))
        XCTAssertTrue(ZoneCalculator.isPlausibleMax(observed: 162, age: 45))
        XCTAssertTrue(ZoneCalculator.isPlausibleMax(observed: 176, age: 45))
        XCTAssertTrue(ZoneCalculator.isPlausibleMax(observed: 192, age: 45))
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
