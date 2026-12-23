import XCTest
@testable import FlasCore

final class IntervalProgressTests: XCTestCase {
    private func record(_ workout: IntervalWorkout = .fourByFour, level: Int = 3, easy: Bool = false, endOffset: Int = 0,
                        drops: Int = 0, effort: Int? = 15, done: Double = 960, planned: Double = 960,
                        readiness: Double? = nil, warmUpWatts: Int? = 180, date: Date = .now) -> IntervalRecord {
        IntervalRecord(date: date, workout: workout, catalogVersion: 1, level: level, easy: easy,
                       anchor: Anchor(watts: 300, source: .ramp), startOffset: 0, endOffset: endOffset, drops: drops,
                       bouts: [], effort: effort, maxHR: nil, secondsAbove90: nil, workSecondsDone: done,
                       workSecondsPlanned: planned, completed: done >= planned, warmUpWatts: warmUpWatts,
                       readinessBPM: readiness, readinessBaseline: nil, readinessAnswer: nil, tooEasyPrompts: 0,
                       sprintLoad: nil)
    }

    private func progress(level: Int, offset: Int = 0, count: Int = 0) -> IntervalProgress {
        IntervalProgress(anchorWatts: 300, offset: offset, level: level, completedAtLevel: count)
    }

    // MARK: Initial and rebasing

    func testInitialLevels() {
        XCTAssertEqual(IntervalProgress.initial(.fourByFour, anchorSource: .estimate).level, 1)
        XCTAssertEqual(IntervalProgress.initial(.fourByFour, anchorSource: .ramp).level, 3)
        XCTAssertEqual(IntervalProgress.initial(.fourByFour, anchorSource: .ftp).level, 3)
        XCTAssertEqual(IntervalProgress.initial(.rehit, anchorSource: .ramp).level, 1)
        XCTAssertEqual(IntervalProgress.initial(.fourByEight, anchorSource: .ramp).level, 1)
        XCTAssertEqual(IntervalProgress.initial(.fourByEight, anchorSource: .ramp).offset, 0)
    }

    func testNewAnchorResetsTheOffsetAndKeepsTheLevel() {
        let p = progress(level: 2, offset: 6).rebased(to: Anchor(watts: 320, source: .ramp))
        XCTAssertEqual(p.offset, 0)
        XCTAssertEqual(p.level, 2)
        XCTAssertEqual(p.anchorWatts, 320)
        XCTAssertEqual(progress(level: 2, offset: 6).rebased(to: Anchor(watts: 300, source: .ramp)).offset, 6)
    }

    // MARK: Offset

    func testEasyEnoughCompletedSessionAddsTwo() {
        XCTAssertEqual(progress(level: 3).after(record(effort: 15)).offset, 2)
        XCTAssertEqual(progress(level: 3).after(record(effort: 16)).offset, 0)
        XCTAssertEqual(progress(level: 3).after(record(effort: nil)).offset, 0)
    }

    func testADropCarriesTheLowerOffsetWithoutTwo() {
        XCTAssertEqual(progress(level: 3).after(record(endOffset: -5, drops: 1, effort: 12)).offset, -5)
    }

    func testEndedBeforeHalfChangesNothing() {
        let p = progress(level: 3, offset: 4)
        XCTAssertEqual(p.after(record(endOffset: -3, effort: 12, done: 384)), p)
    }

    func testEndedAfterHalfCarriesTheOffsetOnly() {
        let p = progress(level: 2, offset: 0)
        let next = p.after(record(level: 2, endOffset: 3, effort: 12, done: 432, planned: 720))
        XCTAssertEqual(next.offset, 3)
        XCTAssertEqual(next.level, 2)
    }

    func testEasySessionChangesNothing() {
        let p = progress(level: 1, offset: 2)
        XCTAssertEqual(p.after(record(level: 1, easy: true, endOffset: -5, effort: 10)), p)
    }

    func testOffsetClampsAtTwenty() {
        XCTAssertEqual(progress(level: 3, offset: 19).after(record(endOffset: 19, effort: 13)).offset, 20)
    }

    // MARK: Levels

    func testFourByFourLevelUpTakesPrecedenceOverPlusTwo() {
        let next = progress(level: 1).after(record(level: 1, endOffset: 0, effort: 15, done: 540, planned: 540))
        XCTAssertEqual(next.level, 2)
        XCTAssertEqual(next.completedAtLevel, 0)
        XCTAssertEqual(next.offset, 0)
    }

    func testFourByFourNoLevelUpWhenTooHardOrUnrated() {
        let hard = progress(level: 2).after(record(level: 2, endOffset: 1, effort: 18, done: 720, planned: 720))
        XCTAssertEqual(hard.level, 2)
        XCTAssertEqual(hard.offset, 1)
        XCTAssertEqual(progress(level: 2).after(record(level: 2, effort: nil, done: 720, planned: 720)).level, 2)
    }

    func testFourByFourNoLevelUpWithADrop() {
        XCTAssertEqual(progress(level: 1).after(record(level: 1, endOffset: -5, drops: 1, effort: 14, done: 540, planned: 540)).level, 1)
    }

    func testREHITLevelsUpAfterTwoCompletedSessions() {
        let one = progress(level: 1).after(record(.rehit, level: 1, effort: nil, done: 20, planned: 20))
        XCTAssertEqual(one.level, 1)
        XCTAssertEqual(one.completedAtLevel, 1)
        let two = one.after(record(.rehit, level: 1, effort: 19, done: 20, planned: 20))
        XCTAssertEqual(two.level, 2)
        XCTAssertEqual(two.completedAtLevel, 0)
        let stopped = progress(level: 1).after(record(.rehit, level: 1, effort: nil, done: 12, planned: 20))
        XCTAssertEqual(stopped.completedAtLevel, 0)
    }

    func testREHITStopsAtLevelThree() {
        let p = progress(level: 3, count: 1).after(record(.rehit, level: 3, effort: nil, done: 40, planned: 40))
        XCTAssertEqual(p.level, 3)
    }

    // MARK: Readiness

    private func readings(_ values: [Double], watts: Int = 180) -> [IntervalRecord] {
        values.enumerated().map { record(readiness: $0.element, warmUpWatts: watts, date: Date(timeIntervalSince1970: Double($0.offset) * 86_400)) }
    }

    func testBaselineNeedsThreeReadings() {
        XCTAssertNil(Readiness.baseline(readings([140, 143]), workout: .fourByFour, warmUpWatts: 180))
        XCTAssertEqual(Readiness.baseline(readings([140, 143, 146]), workout: .fourByFour, warmUpWatts: 180), 143)
    }

    func testBaselineIsTheMedianOfTheLastFive() {
        let records = readings([200, 140, 143, 145, 150, 141])
        XCTAssertEqual(Readiness.baseline(records, workout: .fourByFour, warmUpWatts: 180), 143)
    }

    func testBaselineOnlyCountsMatchingWarmUpsAndWorkouts() {
        var records = readings([140, 143, 146])
        records += readings([170, 170, 170], watts: 200)
        records.append(record(easy: true, readiness: 170))
        records.append(record(.fourByEight, readiness: 170))
        XCTAssertEqual(Readiness.baseline(records, workout: .fourByFour, warmUpWatts: 184), 143)
    }

    func testHighIsFivePercentOverBaseline() {
        XCTAssertTrue(Readiness.isHigh(151, baseline: 143))
        XCTAssertFalse(Readiness.isHigh(150, baseline: 143))
    }
}
