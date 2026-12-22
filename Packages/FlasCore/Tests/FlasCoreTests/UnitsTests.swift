import XCTest
@testable import FlasCore

final class UnitsTests: XCTestCase {
    func testPoundsRoundTrip() {
        XCTAssertEqual(UnitSystem.imperial.display(85, .weight), 187.39, accuracy: 0.01)
        XCTAssertEqual(UnitSystem.imperial.metric(187.39, .weight), 85, accuracy: 0.01)
        XCTAssertEqual(UnitSystem.metric.display(85, .weight), 85)
    }

    func testInchesRoundTrip() {
        XCTAssertEqual(UnitSystem.imperial.display(38, .length), 14.96, accuracy: 0.01)
        XCTAssertEqual(UnitSystem.imperial.metric(72, .height), 182.88, accuracy: 0.001)
    }

    func testMetricFormats() {
        XCTAssertEqual(UnitSystem.metric.format(85, .weight), "85.0 kg")
        XCTAssertEqual(UnitSystem.metric.format(182.4, .height), "182 cm")
        XCTAssertEqual(UnitSystem.metric.format(38, .length), "38 cm")
    }

    func testImperialFormats() {
        XCTAssertEqual(UnitSystem.imperial.format(85, .weight), "187 lb")
        XCTAssertEqual(UnitSystem.imperial.format(180, .height), "5′11″")
        XCTAssertEqual(UnitSystem.imperial.format(38, .length), "15.0 in")
    }

    func testUnitNames() {
        XCTAssertEqual(UnitSystem.metric.unit(.height), "cm")
        XCTAssertEqual(UnitSystem.imperial.unit(.height), "ft")
        XCTAssertEqual(UnitSystem.imperial.unit(.length), "in")
        XCTAssertEqual(UnitSystem.imperial.unit(.weight), "lb")
    }

    func testHeightCarriesTwelveInchesIntoAFoot() {
        // 182 cm is 71.65 in: rounds to 72, which is 6′0″, never 5′12″.
        XCTAssertEqual(UnitSystem.imperial.format(182, .height), "6′0″")
    }

    func testDisplayRangeIsWholeSoTheCrownLandsOnRoundNumbers() {
        XCTAssertEqual(UnitSystem.imperial.displayRange(35...200, .weight), 77...441)
        XCTAssertEqual(UnitSystem.imperial.displayRange(130...215, .height), 51...85)
        XCTAssertEqual(UnitSystem.metric.displayRange(35...200, .weight), 35...200)
    }

    func testStepsSuitEachUnit() {
        XCTAssertEqual(UnitSystem.metric.step(.weight), 0.5)
        XCTAssertEqual(UnitSystem.imperial.step(.weight), 1)
        XCTAssertEqual(UnitSystem.imperial.step(.length), 0.5)
        XCTAssertEqual(UnitSystem.metric.step(.height), 1)
    }

    func testLocaleDefault() {
        XCTAssertEqual(UnitSystem(locale: Locale(identifier: "en_US")), .imperial)
        XCTAssertEqual(UnitSystem(locale: Locale(identifier: "sv_SE")), .metric)
        XCTAssertEqual(UnitSystem(locale: Locale(identifier: "en_GB")), .metric)
    }
}
