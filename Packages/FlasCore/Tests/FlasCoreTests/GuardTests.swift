import XCTest
@testable import FlasCore

final class GuardTests: XCTestCase {
    private func input(_ t: Double, cadence: Double? = 88, hr: Double? = 133, trainer: Bool = true) -> GuardInput {
        GuardInput(t: t, cadence: cadence, heartRate: hr, trainerConnected: trainer, zone3Ceiling: 150)
    }

    func testCadenceCollapseAfterFiveSeconds() {
        var guards = Guards()
        for t in 0..<5 {
            XCTAssertEqual(guards.evaluate(input(Double(t), cadence: 50), currentTarget: 180).action, GuardAction.none)
        }
        let result = guards.evaluate(input(5, cadence: 50), currentTarget: 180)
        XCTAssertEqual(result.action, .scaleTarget(0.7))
        XCTAssertEqual(result.raised, [.cadenceCollapse])
        XCTAssertTrue(guards.active.contains(.cadenceCollapse))
        // Stays collapsed without scaling again.
        XCTAssertEqual(guards.evaluate(input(6, cadence: 50), currentTarget: 126).action, GuardAction.none)
    }

    func testCoastingThenResume() {
        var guards = Guards()
        var actions: [Int: GuardAction] = [:]
        for t in 0..<60 {
            let cadence: Double = t < 30 ? 0 : 88
            let action = guards.evaluate(input(Double(t), cadence: cadence), currentTarget: 180).action
            if action != .none { actions[t] = action }
        }
        XCTAssertEqual(actions[5], .scaleTarget(0.7))
        XCTAssertEqual(actions[33], .rampBack(to: 180))
        XCTAssertEqual(actions.count, 2)
        XCTAssertFalse(guards.active.contains(.cadenceCollapse))
    }

    func testLostHeartRateFreezeThenFallback() {
        var guards = Guards()
        var actions: [Int: GuardAction] = [:]
        for t in 0...130 {
            let action = guards.evaluate(input(Double(t), hr: nil), currentTarget: 180).action
            if action != .none { actions[t] = action }
        }
        XCTAssertEqual(actions[11], .freeze)
        XCTAssertEqual(actions[121], .fallBackToHoldPower)
        XCTAssertEqual(actions.count, 2)
        let back = guards.evaluate(input(131, hr: 130), currentTarget: 180)
        XCTAssertEqual(back.cleared, [.lostHeartRate])
    }

    func testRunawayCutsOncePerEpisode() {
        var guards = Guards()
        var cuts = 0
        for t in 0..<120 {
            let hr: Double = (t < 60 || t >= 90) ? 160 : 140   // two episodes above 150
            if guards.evaluate(input(Double(t), hr: hr), currentTarget: 180).action == .scaleTarget(0.85) { cuts += 1 }
        }
        XCTAssertEqual(cuts, 2)
    }

    func testRunawayNeedsTwentySeconds() {
        var guards = Guards()
        for t in 0..<19 {
            XCTAssertEqual(guards.evaluate(input(Double(t), hr: 160), currentTarget: 180).action, GuardAction.none)
        }
        XCTAssertEqual(guards.evaluate(input(20, hr: 160), currentTarget: 180).raised, [.runawayHeartRate])
    }

    func testLostTrainerRaisedAndCleared() {
        var guards = Guards()
        XCTAssertEqual(guards.evaluate(input(0, trainer: false), currentTarget: 180).raised, [.lostTrainer])
        XCTAssertEqual(guards.evaluate(input(1, trainer: false), currentTarget: 180).raised, [])
        XCTAssertEqual(guards.evaluate(input(2, trainer: true), currentTarget: 180).cleared, [.lostTrainer])
    }

    func testPowerLimits() {
        let range = PowerLimits.range(profile: .example, trainer: PowerRange(minimum: 0, maximum: 2000, increment: 1))
        XCTAssertEqual(range, 40...255)
        var withFTP = RiderProfile.example
        withFTP.ftp = 240
        XCTAssertEqual(PowerLimits.range(profile: withFTP, trainer: nil), 40...204)
        XCTAssertEqual(PowerLimits.range(profile: .example, trainer: PowerRange(minimum: 50, maximum: 200, increment: 1)), 50...200)
    }

    func testHoldPowerTrim() {
        var hold = HoldPower(watts: 180)
        var last = 180.0
        for t in 0...200 {
            last = hold.evaluate(t: Double(t), heartRate: 145, zone2Ceiling: 138)
            if t == 89 { XCTAssertEqual(last, 180) }
            if t == 90 { XCTAssertEqual(last, 175) }
        }
        XCTAssertEqual(last, 170)   // second trim at 180 s
    }

    func testHoldPowerNoTrimInZone() {
        var hold = HoldPower(watts: 180)
        for t in 0...300 { _ = hold.evaluate(t: Double(t), heartRate: 130, zone2Ceiling: 138) }
        XCTAssertEqual(hold.watts, 180)
    }
}
