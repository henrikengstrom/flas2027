import XCTest
@testable import FlasCore

final class ZoneSessionTests: XCTestCase {
    private let hour = SessionPlan(durationSeconds: 3600, mode: .heartRate, position: .high)

    private func ride(_ plan: SessionPlan? = nil, script: [ScriptedEvent] = [], learned: LearnedValues = .init())
        -> (snapshots: [SessionSnapshot], summary: SessionSummary, learned: LearnedValues)
    {
        var sim = SimulatedRide(plan: plan ?? hour, profile: .example, heart: HeartModel(seed: 1), script: script, learned: learned)
        let result = sim.run()
        return (result.snapshots, result.summary, sim.session.updatedLearnedValues())
    }

    func testHoldsZoneTwoInSimulation() {
        let (snaps, _, _) = ride()
        let hold = snaps.filter { $0.phase == .hold }
        XCTAssertEqual(hold.count, 2760)
        let target = Double(hold[0].targetHR)
        XCTAssertEqual(hold[0].targetHR, 134)
        let close = hold.filter { abs(($0.heartRate ?? 0) - target) <= 3 }.count
        XCTAssertGreaterThanOrEqual(Double(close) / Double(hold.count), 0.9, "in band \(close)/\(hold.count)")

        // After the feed-forward start, no change bigger than 3 W and no minute moving more than 12 W.
        let watts = hold.map(\.targetWatts)
        for i in 1..<watts.count {
            XCTAssertLessThanOrEqual(abs(watts[i] - watts[i - 1]), 3, "step at hold second \(i)")
        }
        for i in 60..<watts.count {
            XCTAssertLessThanOrEqual(abs(watts[i] - watts[i - 60]), 12 + 1, "minute ending at hold second \(i)")
        }
        // Drift makes power sag by roughly the analysis's 17 W over the hold.
        let early = Double(watts[180..<480].reduce(0, +)) / 300
        let late = Double(watts.suffix(300).reduce(0, +)) / 300
        XCTAssertTrue((10...25).contains(early - late), "sag \(early - late)")
    }

    func testPhasesAndTiming() {
        let (snaps, summary, _) = ride()
        XCTAssertEqual(snaps[0].phase, .warmUp)
        XCTAssertEqual(snaps[539].phase, .warmUp)
        XCTAssertEqual(snaps[540].phase, .hold)
        XCTAssertEqual(snaps[3299].phase, .hold)
        XCTAssertEqual(snaps[3300].phase, .coolDown)
        XCTAssertEqual(summary.elapsed, 3600)
        XCTAssertNotNil(summary.recoveryBpm)
        XCTAssertGreaterThan(summary.inZoneSeconds, 2400)
        XCTAssertTrue(snaps[0].events.contains(.phaseChanged(.warmUp)))
        XCTAssertTrue(snaps[540].events.contains(.phaseChanged(.hold)))
    }

    func testWarmUpStepsAndTalkTests() {
        let (snaps, _, _) = ride()
        XCTAssertEqual(snaps[0].targetWatts, 95)
        XCTAssertEqual(snaps[200].targetWatts, 120)
        XCTAssertEqual(snaps[400].targetWatts, 145)
        let due = snaps.flatMap(\.events).filter { if case .talkTestDue = $0 { return true } else { return false } }
        XCTAssertEqual(due, [.talkTestDue(step: 0), .talkTestDue(step: 1), .talkTestDue(step: 2)])
        XCTAssertTrue(snaps[150].events.contains(.talkTestDue(step: 0)))
    }

    func testEnergyAndProjectionsArePlausible() {
        let (snaps, summary, _) = ride()
        XCTAssertEqual(summary.wahooKcal, summary.workKJ, accuracy: 1e-9)
        XCTAssertGreaterThan(summary.totalKcal, summary.workKJ)        // a body is far from 100 % efficient
        XCTAssertLessThan(summary.activeKcal, summary.totalKcal)
        // The finish projection at minute 38 lands within its band of the real total.
        let minute38 = snaps[38 * 60]
        XCTAssertLessThanOrEqual(abs(minute38.finishKcal - summary.totalKcal), minute38.finishBand)
        XCTAssertGreaterThan(minute38.ratePerHour, 0)
        XCTAssertGreaterThan(minute38.hourPace, minute38.totalKcal)
        XCTAssertNotNil(minute38.wattsPerBeat)
        XCTAssertNotNil(minute38.driftPercent)
    }

    func testCadenceCollapseScenario() {
        let (snaps, _, _) = ride(script: [.cadence(from: 1500, to: 1530, rpm: 40)])
        let events = snaps.flatMap(\.events)
        XCTAssertTrue(events.contains(.guardRaised(.cadenceCollapse)))
        XCTAssertTrue(events.contains(.guardCleared(.cadenceCollapse)))
        let raisedAt = snaps.firstIndex { $0.events.contains(.guardRaised(.cadenceCollapse)) }!
        XCTAssertEqual(Double(snaps[raisedAt].targetWatts), Double(snaps[raisedAt - 1].targetWatts) * 0.7, accuracy: 1)
        // Ramps back up within a minute of spinning again, without jumps over 3 W.
        let back = snaps[1531..<1600].map(\.targetWatts)
        for i in 1..<back.count { XCTAssertLessThanOrEqual(abs(back[i] - back[i - 1]), 3) }
        XCTAssertGreaterThan(snaps[1600].targetWatts, snaps[raisedAt].targetWatts + 30)
    }

    func testRunawayScenario() {
        let (snaps, _, _) = ride(script: [.heartRateOffset(from: 1500, to: 1560, bpm: 30)])
        let raised = snaps.flatMap(\.events).filter { $0 == .guardRaised(.runawayHeartRate) }
        XCTAssertEqual(raised.count, 1)
        let at = snaps.firstIndex { $0.events.contains(.guardRaised(.runawayHeartRate)) }!
        XCTAssertEqual(Double(snaps[at].targetWatts), Double(snaps[at - 1].targetWatts) * 0.85, accuracy: 1)
    }

    func testNoHeartRateFromStartFallsBackToHoldPower() {
        let (snaps, summary, _) = ride(script: [.heartRateMissing(from: 0, to: 3600)])
        XCTAssertTrue(snaps.flatMap(\.events).contains(.guardRaised(.lostHeartRate)))
        XCTAssertEqual(snaps[400].targetWatts, 145)                  // warm-up still runs its steps
        if case .power(let watts) = snaps[1000].mode {
            // The hold starts from the prefill (here the final warm-up step), not
            // from whatever warm-up step was running when heart rate was given up on.
            XCTAssertEqual(watts, 145)
            XCTAssertEqual(snaps[600].targetWatts, 145)
            XCTAssertEqual(Double(snaps[1000].targetWatts), watts ?? 0, accuracy: 5)
        } else {
            XCTFail("expected hold-power after losing heart rate, got \(snaps[1000].mode)")
        }
        XCTAssertGreaterThan(summary.workKJ, 300)
        XCTAssertEqual(summary.heartRateEstimatedSeconds, 0)        // power was there throughout
    }

    func testCadenceDipAtStartDoesNotDragTheHold() {
        // Tapping Start and clipping in: no pedalling for the first 15 s.
        let (snaps, _, _) = ride(script: [.cadence(from: 0, to: 15, rpm: 0)])
        let (baseline, _, _) = ride()
        let hold = snaps.filter { $0.phase == .hold }
        let watts = hold.map(\.targetWatts)
        for i in 1..<watts.count {
            XCTAssertLessThanOrEqual(abs(watts[i] - watts[i - 1]), 3, "step at hold second \(i)")
        }
        XCTAssertEqual(snaps[600].targetWatts, baseline[600].targetWatts, accuracy: 6)
    }

    func testCalorieBandWidensWithHeartRateEstimates() {
        let (_, plain, _) = ride()
        let (_, dropout, _) = ride(script: [.trainerMissing(from: 1500, to: 2100)])
        XCTAssertGreaterThan(dropout.band / dropout.totalKcal, plain.band / plain.totalKcal + 0.01)
    }

    func testCalorieBandWidensForDefaultedBodyFat() {
        var profile = RiderProfile.example
        profile.bodyFatPercent = nil
        var sim = SimulatedRide(plan: hour, profile: profile, heart: HeartModel(seed: 1), script: [], learned: .init())
        let guessed = sim.run().summary
        let (_, measured, _) = ride()
        XCTAssertGreaterThan(guessed.band / guessed.totalKcal, measured.band / measured.totalKcal + 0.01)
    }

    func testTrainerDropoutKeepsSessionAndResends() {
        let (snaps, summary, _) = ride(script: [.trainerMissing(from: 1500, to: 1560)])
        let events = snaps.flatMap(\.events)
        XCTAssertTrue(events.contains(.guardRaised(.lostTrainer)))
        XCTAssertTrue(events.contains(.guardCleared(.lostTrainer)))
        XCTAssertGreaterThanOrEqual(summary.heartRateEstimatedSeconds, 60)
        // The target survives the dropout, so the engine can send it again.
        XCTAssertEqual(snaps[1561].targetWatts, snaps[1499].targetWatts, accuracy: 3)
        XCTAssertGreaterThan(snaps[1530].totalKcal, snaps[1499].totalKcal)
    }

    func testEndEarlyProducesSummary() {
        var session = ZoneSession(plan: hour, profile: .example, learned: .init(), trainerRange: nil, startDate: Date(timeIntervalSince1970: 0))
        var heart = HeartModel(seed: 3)
        var power = 0.0
        for t in 0..<1200 {
            let hr = heart.step(power: power)
            let snap = session.tick(SecondInput(t: Double(t), power: power, cadence: 88, heartRate: hr, trainerConnected: true))
            power = Double(snap.targetWatts)
        }
        let summary = session.end(at: 1200)
        XCTAssertEqual(summary.elapsed, 1200)
        XCTAssertGreaterThan(summary.totalKcal, 0)
        XCTAssertEqual(summary.startDate, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(session.trace.count, 1200)
    }

    func testNudgeMovesTargetHeartRate() {
        var session = ZoneSession(plan: hour, profile: .example, learned: .init(), trainerRange: nil, startDate: .now)
        var snap = session.tick(SecondInput(t: 0, power: 95, cadence: 88, heartRate: 110, trainerConnected: true))
        let before = snap.targetHR
        session.nudge(steps: 2)
        snap = session.tick(SecondInput(t: 1, power: 95, cadence: 88, heartRate: 110, trainerConnected: true))
        XCTAssertEqual(snap.targetHR, before + 2)
    }

    func testHoldPowerModeKeepsWatts() {
        var plan = hour
        plan.mode = .power(170)
        let (snaps, _, _) = ride(plan)
        let hold = snaps.filter { $0.phase == .hold }
        XCTAssertEqual(hold.first?.targetWatts, 170)
        // Heart rate stays in zone at 170 W for this rider, so no trims.
        XCTAssertEqual(hold.last?.targetWatts, 170)
    }

    func testTraceRoundTrip() {
        var records: [TraceRecord] = []
        for i in 0..<100 {
            let heartRate = UInt8(100 + i % 50)
            let target = Int16(150 + i % 3)
            records.append(TraceRecord(t: UInt32(i), power: Int16(i * 2), cadence: 88, heartRate: heartRate,
                                       target: target, phase: UInt8(i % 4), flags: 1))
        }
        let data = TraceCodec.encode(records)
        XCTAssertEqual(data.count, 1200)
        XCTAssertEqual(TraceCodec.decode(data), records)
    }

    func testLearnedValuesUpdated() {
        let (_, summary, learned) = ride()
        XCTAssertEqual(learned.lastWarmUpStart, 95)
        XCTAssertEqual(learned.lastSlope ?? 0, 0.33, accuracy: 0.08)
        XCTAssertNotNil(learned.lastHoldPower)
        XCTAssertNotNil(summary.driftPercent)
        // A 46-minute hold is long enough for the drift check to nudge the ceiling.
        XCTAssertNotEqual(learned.zone2CeilingAdjustment, 0)
        XCTAssertEqual(summary.zoneMethod, .heartRateReserve)
    }

    func testReplayOfToday() {
        // Synthetic trace from today's summary: 260 s warm-up at 100 W, then five
        // equal blocks at 170/175/180/190/200 W, scaled to 657 kJ over 3885 s.
        let blocks = [170.0, 175, 180, 190, 200]
        var watts = Array(repeating: 100.0, count: 260)
        let blockLength = 3625 / 5
        for w in blocks { watts += Array(repeating: w, count: blockLength) }
        let raw = watts.reduce(0, +)
        watts = watts.map { $0 * 657_000 / raw }
        XCTAssertEqual(watts.count, 3885)

        let model = EnergyModel(profile: .example)
        var ledger = EnergyLedger(model: model)
        var handSum = 0.0
        for w in watts {
            ledger.add(power: w, heartRate: 130, rer: 0.88)
            handSum += model.totalKcalPerMinute(power: w, rer: 0.88) / 60
        }
        XCTAssertEqual(ledger.wahooKcal, 657, accuracy: 0.5)
        XCTAssertEqual(ledger.totalKcal, handSum, accuracy: 0.5)
        // The Wahoo rule's implied efficiency on this ride: work / total.
        let efficiency = ledger.workKJ / 4.184 / ledger.totalKcal
        XCTAssertTrue((0.18...0.23).contains(efficiency), "efficiency \(efficiency)")
    }
}
