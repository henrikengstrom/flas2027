import XCTest
@testable import FlasCore

final class IntervalSessionTests: XCTestCase {
    private let anchor = Anchor(watts: 300, source: .ramp)

    private func make(_ workout: IntervalWorkout = .fourByFour, level: Int = 3, startOffset: Int = 0, easy: Bool = false,
                      maxHR: Double? = 190, todaysForm: Bool = true) -> IntervalSession {
        IntervalSession(workout: workout, level: level, anchor: anchor, startOffset: startOffset, easy: easy,
                        maxHR: maxHR, todaysFormEnabled: todaysForm)
    }

    /// Ticks every second in `range`; returns the snapshots keyed by t.
    @discardableResult
    private func ride(_ session: inout IntervalSession, _ range: ClosedRange<Int>, cadence: Double? = 85,
                      power: Double? = 200, hr: Double? = 150, connected: Bool = true) -> [Int: IntervalSnapshot] {
        var out: [Int: IntervalSnapshot] = [:]
        for t in range {
            out[t] = session.tick(SecondInput(t: Double(t), power: power, cadence: cadence, heartRate: hr, trainerConnected: connected))
        }
        return out
    }

    private func events(_ snaps: [Int: IntervalSnapshot]) -> [(Int, IntervalEvent)] {
        snaps.keys.sorted().flatMap { t in snaps[t]!.events.map { (t, $0) } }
    }

    // MARK: Countdown

    private func countdowns(_ snaps: [Int: IntervalSnapshot]) -> [(Int, Int)] {
        events(snaps).compactMap { t, e in if case .countdown(let n) = e { (t, n) } else { nil } }
    }

    func testCountdownBeforeEachBoutButNotBeforeRecoveryOrCoolDown() {
        var s = make()
        let snaps = ride(&s, 0...2400)
        let got = countdowns(snaps)
        XCTAssertEqual(got.filter { $0.0 < 700 }.map(\.0), [597, 598, 599])
        XCTAssertEqual(got.filter { $0.0 < 700 }.map(\.1), [3, 2, 1])
        XCTAssertEqual(got.filter { (1000...1030).contains($0.0) }.map(\.0), [1017, 1018, 1019])
        XCTAssertEqual(got.count, 12)  // four bouts, three taps each
    }

    func testCountdownIntoSurgesAndSprints() {
        var surge = make(.fiveByFiveSurge, level: 1)
        let got = countdowns(ride(&surge, 0...1000)).map(\.0)
        XCTAssertEqual(got, [897, 898, 899, 987, 988, 989])   // into the first surge and the second; none into work after a surge
        var sprint = make(.rehit, level: 1)
        XCTAssertEqual(countdowns(ride(&sprint, 0...190)).map(\.0), [177, 178, 179])
    }

    // MARK: Targets and lead

    func testTargetsFollowTheStepsWithATwoSecondLead() {
        var s = make()
        let snaps = ride(&s, 0...900)
        XCTAssertEqual(snaps[0]?.target, .watts(135))
        XCTAssertEqual(snaps[297]?.target, .watts(135))
        XCTAssertEqual(snaps[298]?.target, .watts(180))
        XCTAssertEqual(snaps[598]?.target, .watts(240))
        XCTAssertEqual(snaps[837]?.target, .watts(240))
        XCTAssertEqual(snaps[838]?.target, .watts(120))
    }

    func testStepChangedOnTheFirstTickOfEachStep() {
        var s = make()
        let changed = events(ride(&s, 0...700)).filter { $0.1 == .stepChanged }.map(\.0)
        XCTAssertEqual(changed, [0, 300, 600])
    }

    func testFinishesOnceAfterTheLastStep() {
        var s = make()
        let finished = events(ride(&s, 0...2405)).filter { $0.1 == .finished }.map(\.0)
        XCTAssertEqual(finished, [2400])
        XCTAssertTrue(s.finished)
    }

    // MARK: Crown

    func testNudgeRaisesThisAndLaterBouts() {
        var s = make()
        ride(&s, 0...610)
        s.nudge(3)
        let snaps = ride(&s, 611...1030)
        XCTAssertEqual(snaps[611]?.target, .watts(250))
        XCTAssertEqual(snaps[1025]?.target, .watts(250))
    }

    func testNudgeIsClampedToFive() {
        var s = make()
        ride(&s, 0...610)
        s.nudge(9)
        XCTAssertEqual(ride(&s, 611...611)[611]?.nudge, 5)
    }

    func testNudgeInRecoveryLeavesTheRecoveryTarget() {
        var s = make()
        ride(&s, 0...899)
        s.nudge(2)
        let snaps = ride(&s, 900...1030)
        XCTAssertEqual(snaps[900]?.target, .watts(120))
        XCTAssertEqual(snaps[1025]?.target, .watts(245))
    }

    // MARK: Drops

    func testFiveLowSecondsInABoutDropFivePoints() {
        var s = make()
        ride(&s, 0...609)
        let snaps = ride(&s, 610...614, cadence: 55)
        XCTAssertEqual(snaps[614]?.events, [.dropped(newOffset: -5)])
        XCTAssertEqual(ride(&s, 615...615)[615]?.target, .watts(225))
    }

    func testAfterADropTheCheckPausesTenSeconds() {
        var s = make()
        ride(&s, 0...609)
        ride(&s, 610...614, cadence: 55)                       // drop at 614
        let paused = ride(&s, 615...623, cadence: 55)          // 9 s: paused
        XCTAssertFalse(events(paused).contains { if case .dropped = $0.1 { true } else { false } })
        let again = ride(&s, 624...628, cadence: 55)           // counted from 624
        XCTAssertEqual(events(again).map(\.0), [628])
        XCTAssertEqual(again[628]?.events, [.dropped(newOffset: -10)])
    }

    func testAtMostThreeDrops() {
        var s = make()
        ride(&s, 0...599)
        let snaps = ride(&s, 600...839, cadence: 40)
        let drops = events(snaps).filter { if case .dropped = $0.1 { true } else { false } }
        XCTAssertEqual(drops.count, 3)
    }

    func testNoDropOutsideWorkSteps() {
        var s = make()
        let warm = ride(&s, 0...599, cadence: 40)
        ride(&s, 600...839)
        let recovery = ride(&s, 840...1019, cadence: 40)
        let all = events(warm) + events(recovery)
        XCTAssertFalse(all.contains { if case .dropped = $0.1 { true } else { false } })
    }

    func testNilCadenceNeitherDropsNorResetsTheCount() {
        var s = make()
        ride(&s, 0...609)
        let gap = ride(&s, 610...629, cadence: nil)
        XCTAssertTrue(events(gap).isEmpty)
        ride(&s, 630...639)                      // the pause after the gap
        ride(&s, 640...643, cadence: 55)
        ride(&s, 644...644, cadence: nil)        // one missing second keeps the count
        let snaps = ride(&s, 645...645, cadence: 55)
        XCTAssertEqual(snaps[645]?.events, [.dropped(newOffset: -5)])
    }

    func testReconnectPausesTheFailureCheck() {
        var s = make()
        ride(&s, 0...609)
        ride(&s, 610...613, cadence: 55)                                   // 4 low
        ride(&s, 614...628, cadence: nil, power: nil, connected: false)   // 15 s dropout
        let back = ride(&s, 629...636, cadence: 45)                        // 8 low while ERG reapplies
        XCTAssertFalse(events(back).contains { if case .dropped = $0.1 { true } else { false } })
        let later = ride(&s, 637...645, cadence: 45)                       // pause over: drops after 5 counted
        XCTAssertEqual(events(later).filter { if case .dropped = $0.1 { true } else { false } }.map(\.0), [643])
    }

    func testLongNilCadenceRunAlsoPauses() {
        var s = make()
        ride(&s, 0...609)
        ride(&s, 610...613, cadence: 55)
        ride(&s, 614...616, cadence: nil)        // 3 s of nothing, still "connected"
        let back = ride(&s, 617...617, cadence: 55)
        XCTAssertTrue(events(back).isEmpty)
    }

    func testOffsetIsClampedToMinusTwenty() {
        var s = make(startOffset: -18)
        ride(&s, 0...609)
        let snaps = ride(&s, 610...614, cadence: 55)
        XCTAssertEqual(snaps[614]?.events, [.dropped(newOffset: -20)])
        XCTAssertEqual(snaps[614]?.offset, -20)
    }

    // MARK: Readiness

    func testReadinessReadingAtThirtySecondsBeforeTheWarmUpEnds() {
        var s = make()
        let snaps = ride(&s, 0...600, hr: 140)
        let readings = events(snaps).filter { if case .readinessReading = $0.1 { true } else { false } }
        XCTAssertEqual(readings.count, 1)
        XCTAssertEqual(readings.first?.0, 570)
        XCTAssertEqual(readings.first?.1, .readinessReading(bpm: 140))
    }

    func testReadinessNeedsFortyFiveHeartRateSeconds() {
        var s = make()
        ride(&s, 0...509)
        ride(&s, 510...525, hr: nil)       // 16 missing → 44 present
        let snaps = ride(&s, 526...600, hr: 140)
        XCTAssertFalse(events(snaps).contains { if case .readinessReading = $0.1 { true } else { false } })
    }

    func testReadinessSkippedOnLowCadenceInTheWindow() {
        var s = make()
        ride(&s, 0...519)
        ride(&s, 520...520, cadence: 55)
        let snaps = ride(&s, 521...600)
        XCTAssertFalse(events(snaps).contains { if case .readinessReading = $0.1 { true } else { false } })
    }

    func testReadinessNeedsCadenceToo() {
        var s = make()
        ride(&s, 0...509)
        ride(&s, 510...525, cadence: nil, connected: false)
        let snaps = ride(&s, 526...600, hr: 140)
        XCTAssertFalse(events(snaps).contains { if case .readinessReading = $0.1 { true } else { false } })
    }

    func testNoReadinessWhenDisabledEasyOrSprints() {
        for var s in [make(todaysForm: false), make(easy: true), make(.rehit, level: 3)] {
            let snaps = ride(&s, 0...600)
            XCTAssertFalse(events(snaps).contains { if case .readinessReading = $0.1 { true } else { false } })
        }
    }

    func testRideLowerTodayIsNotCarried() {
        var s = make()
        ride(&s, 0...580)
        s.rideLowerToday()
        let snaps = ride(&s, 581...2400)
        XCTAssertEqual(snaps[610]?.target, .watts(225))
        XCTAssertEqual(s.record(date: .now, effort: nil).endOffset, 0)
    }

    func testSwitchToEasyScalesTheRest() {
        var s = make()
        ride(&s, 0...580)
        s.switchToEasy()
        let snaps = ride(&s, 581...700)
        XCTAssertEqual(snaps[610]?.target, .watts(155))
        XCTAssertTrue(s.record(date: .now, effort: nil).easy)
    }

    // MARK: Too easy

    private func tooEasy(_ snaps: [Int: IntervalSnapshot]) -> [Int] {
        events(snaps).filter { $0.1 == .tooEasy }.map(\.0)
    }

    func testTooEasyAtTheEndOfABoutWithLowHeartRate() {
        var s = make()
        let snaps = ride(&s, 0...1000, hr: 160)
        XCTAssertEqual(tooEasy(snaps), [840])
    }

    func testTooEasyAtMostTwiceAndNotAfterTheLastBout() {
        var s = make()
        let snaps = ride(&s, 0...2400, hr: 160)
        XCTAssertEqual(tooEasy(snaps), [840, 1260])
    }

    func testNoTooEasyWithALowCadenceSecond() {
        var s = make()
        ride(&s, 0...700)
        ride(&s, 701...701, cadence: 58)
        XCTAssertEqual(tooEasy(ride(&s, 702...900, hr: 160)), [])
    }

    func testNoTooEasyWhenNudgedFullyUp() {
        var s = make()
        ride(&s, 0...610)
        s.nudge(5)
        XCTAssertEqual(tooEasy(ride(&s, 611...900, hr: 160)), [])
    }

    func testNoTooEasyOnShortIntervalsOrWithoutMaxHR() {
        var short = make(.thirtyFifteen, level: 1)
        XCTAssertEqual(tooEasy(ride(&short, 0...3315, hr: 120)), [])
        var noMax = make(maxHR: nil)
        XCTAssertEqual(tooEasy(ride(&noMax, 0...1000, hr: 120)), [])
    }

    // MARK: Sprints

    func testSprintsHaveNoLead() {
        var s = make(.rehit, level: 3)
        let snaps = ride(&s, 0...205)
        XCTAssertEqual(snaps[178]?.target, .watts(90))
        XCTAssertEqual(snaps[179]?.target, .watts(90))
        XCTAssertEqual(snaps[180]?.target, .sprint)
        XCTAssertEqual(snaps[199]?.target, .sprint)
        XCTAssertEqual(snaps[200]?.target, .watts(90))
    }

    func testEasySprintIsSixtyFivePercentErg() {
        var s = make(.rehit, level: 3, easy: true)
        XCTAssertEqual(ride(&s, 180...180)[180]?.target, .watts(195))
    }

    func testSprintPeakIsRecorded() {
        var s = make(.rehit, level: 3)
        ride(&s, 0...179)
        ride(&s, 180...184, power: 600)
        ride(&s, 185...199, power: 450)
        ride(&s, 200...580)
        let bout = s.record(date: .now, effort: nil).bouts.first { $0.bout == 1 }
        XCTAssertEqual(bout?.peak, 600)
        XCTAssertEqual(bout?.actualAverage ?? 0, (5 * 600 + 15 * 450) / 20.0, accuracy: 0.01)
    }

    // MARK: Record

    func testRecordCarriesBoutsAndCompletion() {
        var s = make()
        ride(&s, 0...609)
        ride(&s, 610...614, cadence: 55)
        ride(&s, 615...2400, power: 230, hr: 180)
        let r = s.record(date: .now, effort: 16)
        XCTAssertEqual(r.bouts.count, 4)
        XCTAssertFalse(r.bouts[0].held)
        XCTAssertTrue(r.bouts[1].held)
        XCTAssertEqual(r.bouts[1].targetAverage, 225, accuracy: 0.01)
        XCTAssertEqual(r.bouts[1].actualAverage ?? 0, 230, accuracy: 0.01)
        XCTAssertEqual(r.drops, 1)
        XCTAssertEqual(r.endOffset, -5)
        XCTAssertEqual(r.effort, 16)
        XCTAssertTrue(r.completed)
        XCTAssertEqual(r.workSecondsPlanned, 960)
        XCTAssertEqual(r.warmUpWatts, 180)
        XCTAssertEqual(r.catalogVersion, IntervalCatalog.version)
        XCTAssertEqual(r.maxHR, 180)
        XCTAssertNotNil(r.secondsAbove90)
    }

    func testSecondsAboveNinetyOnlyForLongFormats() {
        var s = make()
        ride(&s, 0...99, hr: 172)       // 0.9 × 190 = 171
        ride(&s, 100...199, hr: 150)
        s.stop(at: 200)
        XCTAssertEqual(s.record(date: .now, effort: nil).secondsAbove90, 100)
        var short = make(.thirtyFifteen, level: 1)
        ride(&short, 0...10, hr: 180)
        XCTAssertNil(short.record(date: .now, effort: nil).secondsAbove90)
    }

    func testStopAtHalfTheWorkIsNotCompleted() {
        var s = make()
        ride(&s, 0...1259)
        s.stop(at: 1260)
        let r = s.record(date: .now, effort: nil)
        XCTAssertEqual(r.workSecondsDone, 480)
        XCTAssertFalse(r.completed)
        XCTAssertTrue(s.finished)
    }
}
