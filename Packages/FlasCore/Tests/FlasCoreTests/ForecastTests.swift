import XCTest
@testable import FlasCore

final class ForecastTests: XCTestCase {
    private let model = EnergyModel(profile: .example)

    func testTheilSenIgnoresOutlier() {
        var points = (0..<10).map { (x: Double($0), y: 2 * Double($0)) }
        points[4].y = 100
        XCTAssertEqual(TheilSen.slope(points) ?? 0, 2, accuracy: 1e-9)
        XCTAssertNil(TheilSen.slope([(x: 1, y: 1), (x: 1, y: 3)]))
        XCTAssertNil(TheilSen.slope([(x: 1, y: 1)]))
    }

    func testProjectedPowerDamped() {
        XCTAssertEqual(Projection.projectedPower(now: 176, sagPerMinute: 1, minutesAhead: 10), 176 - 8.753, accuracy: 0.001)
        XCTAssertEqual(Projection.projectedPower(now: 176, sagPerMinute: 0, minutesAhead: 30), 176, accuracy: 1e-9)
    }

    func testFinishFlatEqualsRate() {
        let perMinute = model.totalKcalPerMinute(power: 176, rer: 0.88)
        let result = Projection.finish(
            burned: 400, powerNow: 176, sagPerMinute: 0, residualSigmaWatts: 0,
            holdMinutesLeft: 20, coolDownPowers: [], model: model, rer: 0.88, bandFraction: 0
        )
        XCTAssertEqual(result.kcal, 400 + 20 * perMinute, accuracy: 1e-6)
        XCTAssertEqual(result.band, 0, accuracy: 1e-9)
    }

    func testFinishIncludesCoolDown() {
        let result = Projection.finish(
            burned: 0, powerNow: 176, sagPerMinute: 0, residualSigmaWatts: 0,
            holdMinutesLeft: 0, coolDownPowers: [150, 120], model: model, rer: 0.88, bandFraction: 0
        )
        let expected = model.totalKcalPerMinute(power: 150, rer: 0.88) + model.totalKcalPerMinute(power: 120, rer: 0.88)
        XCTAssertEqual(result.kcal, expected, accuracy: 1e-6)
    }

    func testSagLowersFinish() {
        let flat = Projection.finish(burned: 0, powerNow: 176, sagPerMinute: 0, residualSigmaWatts: 0,
                                     holdMinutesLeft: 30, coolDownPowers: [], model: model, rer: 0.88, bandFraction: 0.07)
        let sagging = Projection.finish(burned: 0, powerNow: 176, sagPerMinute: 0.5, residualSigmaWatts: 0,
                                        holdMinutesLeft: 30, coolDownPowers: [], model: model, rer: 0.88, bandFraction: 0.07)
        XCTAssertLessThan(sagging.kcal, flat.kcal)
        XCTAssertEqual(flat.band, 0.07 * flat.kcal, accuracy: 1e-6)
    }

    func testBandNarrowsAsTimePasses() {
        let early = Projection.finish(burned: 100, powerNow: 176, sagPerMinute: 0, residualSigmaWatts: 10,
                                      holdMinutesLeft: 40, coolDownPowers: [], model: model, rer: 0.88, bandFraction: 0)
        let late = Projection.finish(burned: 500, powerNow: 176, sagPerMinute: 0, residualSigmaWatts: 10,
                                     holdMinutesLeft: 10, coolDownPowers: [], model: model, rer: 0.88, bandFraction: 0)
        XCTAssertGreaterThan(early.band, late.band)
        XCTAssertGreaterThan(late.band, 0)
    }

    func testRatePerHour() {
        let rate = Projection.ratePerHour(powers30s: Array(repeating: 176, count: 30), model: model, rer: 0.88)
        XCTAssertEqual(rate, model.totalKcalPerMinute(power: 176, rer: 0.88) * 60, accuracy: 1e-6)
        XCTAssertEqual(Projection.ratePerHour(powers30s: [], model: model, rer: 0.88), 0)
    }

    func testHourPace() {
        let soFar = Array(repeating: 10.0, count: 20)
        XCTAssertEqual(Projection.hourPace(kcalPerMinuteSoFar: soFar) { _ in 12 }, 200 + 40 * 12, accuracy: 1e-9)
        let long = Array(repeating: 10.0, count: 50) + Array(repeating: 11.0, count: 30)
        XCTAssertEqual(Projection.hourPace(kcalPerMinuteSoFar: long) { _ in 99 }, 30 * 10 + 30 * 11, accuracy: 1e-9)
    }
}
