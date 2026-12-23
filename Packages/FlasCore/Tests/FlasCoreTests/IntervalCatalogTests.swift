import XCTest
@testable import FlasCore

final class IntervalCatalogTests: XCTestCase {
    // MARK: Anchor

    func testAnchorPrefersTheRampPeak() {
        XCTAssertEqual(IntervalAnchor.resolve(lastPeak: 321, ftp: 220, massKg: 80, sex: .male), Anchor(watts: 321, source: .ramp))
    }

    func testAnchorFromFTPDividesBySeventyPercent() {
        XCTAssertEqual(IntervalAnchor.resolve(lastPeak: nil, ftp: 220, massKg: 80, sex: .male), Anchor(watts: 314, source: .ftp))
    }

    func testAnchorEstimateFromBodyMass() {
        XCTAssertEqual(IntervalAnchor.resolve(lastPeak: nil, ftp: nil, massKg: 80, sex: .male), Anchor(watts: 200, source: .estimate))
        XCTAssertEqual(IntervalAnchor.resolve(lastPeak: nil, ftp: nil, massKg: 60, sex: .female), Anchor(watts: 120, source: .estimate))
    }

    // MARK: Watts

    func testWattsRoundToNearestFive() {
        XCTAssertEqual(ergWatts(percent: 80, anchor: 300, offset: 0, easy: false), 240)
        XCTAssertEqual(ergWatts(percent: 73, anchor: 300, offset: 0, easy: false), 220)
        XCTAssertEqual(ergWatts(percent: 42, anchor: 300, offset: 0, easy: false), 125)
        XCTAssertEqual(ergWatts(percent: 71, anchor: 300, offset: 0, easy: false), 215)
        XCTAssertEqual(ergWatts(percent: 92, anchor: 300, offset: 0, easy: false), 275)
    }

    func testOffsetAndEasyScaling() {
        XCTAssertEqual(ergWatts(percent: 80, anchor: 300, offset: 2, easy: false), 245)
        XCTAssertEqual(ergWatts(percent: 80, anchor: 300, offset: 0, easy: true), 155)
    }

    func testHalfRoundsUp() {
        XCTAssertEqual(ergWatts(percent: 82.5, anchor: 300, offset: 0, easy: false), 250)
    }

    // MARK: Workouts

    private func total(_ steps: [WorkoutStep]) -> Double { steps.reduce(0) { $0 + $1.seconds } }

    func testFourByFourLevelThree() {
        let steps = IntervalCatalog.steps(.fourByFour, level: 3)
        XCTAssertEqual(total(steps), 2400)
        XCTAssertEqual(steps[0], WorkoutStep(kind: .warmUp, seconds: 300, percent: 45))
        XCTAssertEqual(steps[1], WorkoutStep(kind: .warmUp, seconds: 300, percent: 60))
        let work = steps.filter { $0.kind == .work }
        XCTAssertEqual(work.count, 4)
        XCTAssertEqual(work.map(\.bout), [1, 2, 3, 4])
        XCTAssertTrue(work.allSatisfy { $0.seconds == 240 && $0.percent == 80 })
        let recoveries = steps.filter { $0.kind == .recovery }
        XCTAssertEqual(recoveries.count, 3)
        XCTAssertTrue(recoveries.allSatisfy { $0.seconds == 180 && $0.percent == 40 })
        XCTAssertEqual(steps.last, WorkoutStep(kind: .coolDown, seconds: 300, percent: 35))
        XCTAssertEqual(IntervalCatalog.workSeconds(steps), 960)
    }

    func testFourByFourLowerLevels() {
        let one = IntervalCatalog.steps(.fourByFour, level: 1)
        XCTAssertEqual(one.filter { $0.kind == .work }.count, 3)
        XCTAssertTrue(one.filter { $0.kind == .work }.allSatisfy { $0.seconds == 180 })
        XCTAssertEqual(one.filter { $0.kind == .recovery }.count, 2)
        XCTAssertEqual(total(one), 1800)
        XCTAssertEqual(total(IntervalCatalog.steps(.fourByFour, level: 2)), 2160)
    }

    func testFourByEight() {
        let steps = IntervalCatalog.steps(.fourByEight, level: 1)
        XCTAssertEqual(steps[0], WorkoutStep(kind: .warmUp, seconds: 600, percent: 45))
        XCTAssertEqual(steps[1], WorkoutStep(kind: .warmUp, seconds: 300, percent: 60))
        let work = steps.filter { $0.kind == .work }
        XCTAssertEqual(work.count, 4)
        XCTAssertTrue(work.allSatisfy { $0.seconds == 480 && $0.percent == 73 })
        XCTAssertEqual(steps.filter { $0.kind == .recovery }.map(\.seconds), [120, 120, 120])
        XCTAssertEqual(total(steps), 3480)
    }

    func testThirtyFifteen() {
        let steps = IntervalCatalog.steps(.thirtyFifteen, level: 1)
        let work = steps.filter { $0.kind == .work }
        XCTAssertEqual(work.count, 39)
        XCTAssertTrue(work.allSatisfy { $0.seconds == 30 && $0.percent == 85 })
        XCTAssertEqual(work.map(\.bout), Array(1...39))
        XCTAssertEqual(Set(work.map(\.set)), [1, 2, 3])
        let short = steps.filter { $0.kind == .recovery && $0.seconds == 15 }
        XCTAssertEqual(short.count, 39)
        XCTAssertTrue(short.allSatisfy { $0.percent == 42 })
        let between = steps.filter { $0.kind == .recovery && $0.seconds == 180 }
        XCTAssertEqual(between.count, 2)
        XCTAssertTrue(between.allSatisfy { $0.percent == 40 })
        XCTAssertEqual(total(steps), 3315)
    }

    func testFiveByFiveSurge() {
        let steps = IntervalCatalog.steps(.fiveByFiveSurge, level: 1)
        let bout1 = steps.filter { $0.bout == 1 }
        XCTAssertEqual(bout1.map(\.kind), [.surge, .work, .surge, .work, .surge, .work])
        XCTAssertEqual(bout1.map(\.seconds), [30, 60, 30, 60, 30, 90])
        XCTAssertEqual(bout1.map(\.percent), [92, 71, 92, 71, 92, 71])
        XCTAssertEqual(Set(steps.compactMap(\.bout)), [1, 2, 3, 4, 5])
        let recoveries = steps.filter { $0.kind == .recovery }
        XCTAssertEqual(recoveries.count, 4)
        XCTAssertTrue(recoveries.allSatisfy { $0.seconds == 150 && $0.percent == 35 })
        XCTAssertEqual(total(steps), 3300)
    }

    func testREHITLevels() {
        for (level, sprint) in [(1, 10.0), (2, 15.0), (3, 20.0)] {
            let steps = IntervalCatalog.steps(.rehit, level: level)
            XCTAssertEqual(steps.map(\.kind), [.warmUp, .sprint, .recovery, .sprint, .coolDown])
            XCTAssertEqual(steps.filter { $0.kind == .sprint }.map(\.seconds), [sprint, sprint])
            XCTAssertEqual(steps.filter { $0.kind == .sprint }.map(\.bout), [1, 2])
            XCTAssertTrue(steps.filter { $0.kind == .sprint }.allSatisfy { $0.percent == nil })
            XCTAssertTrue(steps.filter { $0.kind != .sprint }.allSatisfy { $0.seconds == 180 && $0.percent == 30 })
        }
        XCTAssertEqual(total(IntervalCatalog.steps(.rehit, level: 3)), 580)
    }

    func testLevels() {
        XCTAssertEqual(IntervalCatalog.levels(.fourByFour), 1...3)
        XCTAssertEqual(IntervalCatalog.levels(.rehit), 1...3)
        XCTAssertEqual(IntervalCatalog.levels(.fourByEight), 1...1)
        XCTAssertEqual(IntervalCatalog.levels(.thirtyFifteen), 1...1)
        XCTAssertEqual(IntervalCatalog.levels(.fiveByFiveSurge), 1...1)
    }
}
