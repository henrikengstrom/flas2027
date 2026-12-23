import XCTest
@testable import FlasCore

/// Storer, Davis & Caiozzo 1990 (Med Sci Sports Exerc 22:704–712), checked
/// against the published abstract; FRIEND from Kokkinos et al. 2018.
final class VO2MaxTests: XCTestCase {
    func testStorerMan() {
        // 10.51·300 + 6.35·75 − 10.49·45 + 519.3
        XCTAssertEqual(VO2MaxFormula.storer(peakWatts: 300, massKg: 75, age: 45, sex: .male), 3676.5, accuracy: 0.001)
    }

    func testStorerWoman() {
        // 9.39·200 + 7.7·60 − 5.88·40 + 136.7
        XCTAssertEqual(VO2MaxFormula.storer(peakWatts: 200, massKg: 60, age: 40, sex: .female), 2241.5, accuracy: 0.001)
    }

    func testFriendMan() {
        // 1.76·(300·6.12/75) + 3.5
        XCTAssertEqual(VO2MaxFormula.friend(peakWatts: 300, massKg: 75, sex: .male), 46.5848, accuracy: 0.0001)
    }

    func testFriendWoman() {
        // 1.65·(200·6.12/60) + 3.5
        XCTAssertEqual(VO2MaxFormula.friend(peakWatts: 200, massKg: 60, sex: .female), 37.16, accuracy: 0.0001)
    }

    func testEstimateIsPerKilogramWithTwoSEERange() {
        let estimate = VO2MaxFormula.estimate(peakWatts: 300, massKg: 75, age: 45, sex: .male)
        XCTAssertEqual(estimate.mlPerKgMin, 3676.5 / 75, accuracy: 0.001)
        XCTAssertEqual(estimate.litresPerMin, 3.6765, accuracy: 0.00001)
        XCTAssertEqual(estimate.rangeMlPerKgMin, 2 * 212 / 75, accuracy: 0.001)
        XCTAssertEqual(estimate.friendMlPerKgMin, 46.5848, accuracy: 0.0001)
        XCTAssertEqual(estimate.formula, "Storer 1990")
    }

    func testWomanRangeUsesHerSEE() {
        let estimate = VO2MaxFormula.estimate(peakWatts: 200, massKg: 60, age: 40, sex: .female)
        XCTAssertEqual(estimate.rangeMlPerKgMin, 4.9, accuracy: 0.001)
    }

    func testCrossCheckAgreesWithinTenPercent() {
        // 49.02 vs 46.58: 5 % apart.
        XCTAssertTrue(VO2MaxFormula.estimate(peakWatts: 300, massKg: 75, age: 45, sex: .male).crossCheckAgrees)
    }

    func testCrossCheckDisagreesBeyondTenPercent() {
        // A young light rider: Storer 3843.5/60 = 64.1, FRIEND 1.76·(300·6.12/60)+3.5 = 57.4 → 10.5 % apart.
        let estimate = VO2MaxFormula.estimate(peakWatts: 300, massKg: 60, age: 20, sex: .male)
        XCTAssertFalse(estimate.crossCheckAgrees)
    }

    func testAgesOutsideTheFormulasSampleAreFlagged() {
        func outside(_ age: Int) -> Bool {
            VO2MaxFormula.estimate(peakWatts: 250, massKg: 75, age: age, sex: .male).outsideFormulaAges
        }
        XCTAssertTrue(outside(19))
        XCTAssertFalse(outside(20))
        XCTAssertFalse(outside(70))
        XCTAssertTrue(outside(71))
    }
}
