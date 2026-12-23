import XCTest
@testable import FlasCore

final class ControlTests: XCTestCase {
    func testHeartModelSteadyState() {
        var heart = HeartModel(driftBpmPerMinute: 0, noiseAmplitude: 0)
        var hr = 0.0
        for _ in 0..<300 { hr = heart.step(power: 176) }
        XCTAssertEqual(hr, 133.08, accuracy: 0.3)
    }

    func testHeartModelDrifts() {
        var heart = HeartModel(noiseAmplitude: 0)
        var hr = 0.0
        for _ in 0..<(40 * 60) { hr = heart.step(power: 176) }
        // 40 minutes of drift at 0.13 bpm/min ≈ +5.2 bpm
        XCTAssertEqual(hr, 133.08 + 5.2, accuracy: 0.5)
    }

    func testHeartModelNoiseIsDeterministic() {
        var a = HeartModel(seed: 7)
        var b = HeartModel(seed: 7)
        for _ in 0..<50 { XCTAssertEqual(a.step(power: 150), b.step(power: 150)) }
    }

    func testDeadBand() {
        var controller = HRController(targetHR: 133, slopeBpmPerWatt: 0.33)
        XCTAssertEqual(controller.decide(averageHR: 133.8, currentTarget: 176), 176)
        XCTAssertEqual(controller.decide(averageHR: 132.0, currentTarget: 176), 176)
    }

    func testStepLimit() {
        var controller = HRController(targetHR: 133, slopeBpmPerWatt: 0.33)
        XCTAssertEqual(controller.decide(averageHR: 120, currentTarget: 176), 179)
        var down = HRController(targetHR: 133, slopeBpmPerWatt: 0.33)
        XCTAssertEqual(down.decide(averageHR: 150, currentTarget: 176), 173)
    }

    func testMinuteLimit() {
        var controller = HRController(targetHR: 133, slopeBpmPerWatt: 0.1)   // high gains
        var target = 150.0
        var changes: [Double] = []
        for _ in 0..<8 {
            let next = controller.decide(averageHR: 100, currentTarget: target)
            changes.append(next - target)
            target = next
        }
        for start in 0...(changes.count - 4) {
            XCTAssertLessThanOrEqual(abs(changes[start..<(start + 4)].reduce(0, +)), 12 + 1e-9)
        }
        XCTAssertTrue(changes.allSatisfy { abs($0) <= 3 + 1e-9 })
    }

    func testWarmUpPlan() {
        let plan = WarmUpPlan(startWatts: 95)
        XCTAssertEqual(plan.watts(at: 0), 95)
        XCTAssertEqual(plan.watts(at: 179), 95)
        XCTAssertEqual(plan.watts(at: 180), 120)
        XCTAssertEqual(plan.watts(at: 539), 145)
        XCTAssertEqual(WarmUpPlan.startWatts(profile: .example, lastSessionStart: nil), 95)  // 1.1·85 = 93.5 → 95
        var keen = RiderProfile.example
        keen.hoursPerWeek = 6
        XCTAssertEqual(WarmUpPlan.startWatts(profile: keen, lastSessionStart: nil), 105)
        XCTAssertEqual(WarmUpPlan.startWatts(profile: .example, lastSessionStart: 110), 110)
    }

    func testSlopeFit() {
        let slope = WarmUpAnalysis.slope(stepEnds: [(130, 117), (155, 125.25), (180, 133.5)])
        XCTAssertEqual(slope ?? 0, 0.33, accuracy: 0.001)
        XCTAssertNil(WarmUpAnalysis.slope(stepEnds: [(130, 120), (155, 120), (180, 120)]))
        XCTAssertNil(WarmUpAnalysis.slope(stepEnds: [(130, 120)]))
    }

    func testFirstHoldWatts() {
        let watts = WarmUpAnalysis.firstHoldWatts(lastStep: (180, 120), targetHR: 134, slope: 0.33)
        XCTAssertEqual(watts, 222.4, accuracy: 0.1)
    }
}
