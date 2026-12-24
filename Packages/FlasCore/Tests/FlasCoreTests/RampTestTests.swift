import XCTest
@testable import FlasCore

final class RampTestTests: XCTestCase {
    private let rider = RiderProfile(massKg: 75, heightCm: 180, age: 45, sex: .male, maxHR: 176)

    /// Runs seconds `from..<to`, with cadence and heart rate chosen per second.
    @discardableResult
    private func run(_ test: inout RampTest, _ range: Range<Int>,
                     cadence: (Int) -> Double? = { _ in 90 },
                     heartRate: (Int) -> Double? = { _ in 120 }) -> RampSnapshot? {
        var last: RampSnapshot?
        for t in range {
            last = test.tick(SecondInput(t: Double(t), power: nil, cadence: cadence(t),
                                         heartRate: heartRate(t), trainerConnected: true))
        }
        return last
    }

    // MARK: No cadence

    /// A trainer without cadence still measures a peak, from the watts held.
    func testWithoutCadenceThePeakComesFromHeldPower() {
        var test = RampTest(startWatts: 100, profile: rider)
        func ride(_ range: Range<Int>, share: Double) {
            for t in range {
                let power = Double(test.target(at: Double(t))) * share
                _ = test.tick(SecondInput(t: Double(t), power: power, cadence: nil, heartRate: 150, trainerConnected: true))
            }
        }
        ride(0..<541, share: 1)            // 4 min of ramp: 160 W
        ride(541..<560, share: 0.5)        // legs gone: these targets don't count
        test.stop(at: 560)
        XCTAssertEqual(Double(test.result(date: .now)?.peakWatts ?? 0), 160, accuracy: 2)
    }

    /// Stuck at 200 W while the target climbs on: the peak is what the rider made.
    func testWithoutCadenceThePeakIsNeverAboveTheMeasuredWatts() {
        var test = RampTest(startWatts: 100, profile: rider)
        for t in 0..<760 {
            let power = Double(min(test.target(at: Double(t)), 200))
            _ = test.tick(SecondInput(t: Double(t), power: power, cadence: nil, heartRate: 150, trainerConnected: true))
        }
        XCTAssertEqual(test.peakWatts, 200)
    }

    func testWithoutCadenceTheRampEndsWhenThePowerIsGone() {
        var test = RampTest(startWatts: 100, profile: rider)
        for t in 0..<400 {
            _ = test.tick(SecondInput(t: Double(t), power: Double(test.target(at: Double(t))), cadence: nil,
                                      heartRate: 150, trainerConnected: true))
        }
        for t in 400..<414 {
            _ = test.tick(SecondInput(t: Double(t), power: 20, cadence: nil, heartRate: 150, trainerConnected: true))
        }
        XCTAssertEqual(test.phase, .ramp)
        _ = test.tick(SecondInput(t: 414, power: 20, cadence: nil, heartRate: 150, trainerConnected: true))
        XCTAssertEqual(test.phase, .coolDown)
    }

    // MARK: Start load

    func testStartLoadIsLastPeakLess150RoundedDownToTen() {
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: 320, ftp: nil, massKg: 75, sex: .male), 170)
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: 327, ftp: 250, massKg: 75, sex: .male), 170)
    }

    func testStartLoadFromFTPWhenNoEarlierTest() {
        // 225 / 0.75 = 300 → 150
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: nil, ftp: 225, massKg: 75, sex: .male), 150)
    }

    func testStartLoadFromBodyMassWhenNothingElse() {
        // 2.5 W/kg × 100 kg = 250 → 100; women 2.0 W/kg × 100 kg = 200 → 50
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: nil, ftp: nil, massKg: 100, sex: .male), 100)
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: nil, ftp: nil, massKg: 100, sex: .female), 50)
    }

    func testStartLoadNeverBelowFifty() {
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: nil, ftp: nil, massKg: 60, sex: .female), 50)
        XCTAssertEqual(RampProtocol.startWatts(lastPeak: 120, ftp: nil, massKg: 60, sex: .female), 50)
    }

    // MARK: Targets

    func testWarmUpHoldsTheStartLoad() {
        var test = RampTest(startWatts: 100, profile: rider)
        let snap = run(&test, 0..<300)
        XCTAssertEqual(snap?.phase, .warmUp)
        XCTAssertEqual(snap?.targetWatts, 100)
        XCTAssertEqual(snap?.phaseSecondsLeft, 1)
    }

    func testRampAddsFifteenWattsAMinuteInOneWattSteps() {
        var test = RampTest(startWatts: 100, profile: rider)
        XCTAssertEqual(run(&test, 0..<301)?.phase, .ramp)
        XCTAssertEqual(test.tick(input(t: 301)).targetWatts, 100)
        XCTAssertEqual(run(&test, 302..<304)?.targetWatts, 100)   // t = 303
        XCTAssertEqual(run(&test, 304..<305)?.targetWatts, 101)   // 4 s in
        XCTAssertEqual(run(&test, 305..<361)?.targetWatts, 115)   // 60 s in
        XCTAssertEqual(run(&test, 361..<421)?.targetWatts, 130)   // 120 s in
    }

    // MARK: The end of the ramp

    func testFiveSecondsUnderSixtyRpmEndsTheRamp() {
        var test = RampTest(startWatts: 100, profile: rider)
        // Good cadence for 10 minutes of ramp (t 300…899), then 50 rpm.
        run(&test, 0..<900)
        let snap = run(&test, 900..<905, cadence: { _ in 50 })
        XCTAssertEqual(snap?.phase, .coolDown)
        // Last good second t = 899: 599 s in → 149 steps.
        XCTAssertEqual(test.peakWatts, 249)
        XCTAssertEqual(snap?.targetWatts, 100)
    }

    func testFourLowSecondsDoNotEndIt() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<400)
        XCTAssertEqual(run(&test, 400..<404, cadence: { _ in 50 })?.phase, .ramp)
        XCTAssertEqual(run(&test, 404..<405)?.phase, .ramp)
        XCTAssertEqual(run(&test, 405..<409, cadence: { _ in 50 })?.phase, .ramp)
    }

    func testMissingCadenceNeitherCountsNorResets() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<400)
        run(&test, 400..<403, cadence: { _ in 50 })
        run(&test, 403..<420, cadence: { _ in nil })        // trainer dropped out
        XCTAssertEqual(run(&test, 420..<421, cadence: { _ in 50 })?.phase, .ramp)
        XCTAssertEqual(run(&test, 421..<422, cadence: { _ in 50 })?.phase, .coolDown)
        // Peak from the last second with good cadence, t = 399: 99 s in.
        XCTAssertEqual(test.peakWatts, 124)
    }

    func testAfterADropoutPeakNeedsThreeGoodSecondsInARow() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<400)                                   // peak 124 at t = 399
        run(&test, 400..<460, cadence: { _ in nil })          // trainer gone for a minute; target keeps rising
        run(&test, 460..<462)                                 // two good seconds: not yet
        run(&test, 462..<467, cadence: { _ in 50 })
        XCTAssertEqual(test.phase, .coolDown)
        XCTAssertEqual(test.peakWatts, 124)
    }

    func testARampMustBeRiddenForAMinuteNotJustLast() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<310)                                   // 10 s of ramp ridden
        run(&test, 310..<370, cadence: { _ in nil })          // then the trainer drops
        test.stop(at: 370)
        XCTAssertNil(test.result(date: .now))
    }

    func testLowCadenceInTheWarmUpEndsNothing() {
        var test = RampTest(startWatts: 100, profile: rider)
        XCTAssertEqual(run(&test, 0..<60, cadence: { _ in 0 })?.phase, .warmUp)
    }

    func testCoolDownLastsFiveMinutesThenFinishes() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<600)
        run(&test, 600..<605, cadence: { _ in 50 })            // cool-down from t = 604
        XCTAssertEqual(run(&test, 605..<904)?.phase, .coolDown)
        XCTAssertEqual(run(&test, 904..<905)?.phase, .finished)
    }

    // MARK: Stop

    func testStopInTheRampStartsTheCoolDownWithPeakAtStop() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<500)                                   // last tick t = 499: 199 s in
        test.stop(at: 500)
        XCTAssertEqual(test.phase, .coolDown)
        XCTAssertEqual(test.peakWatts, 149)
    }

    func testStopInTheWarmUpGivesNoResult() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<200)
        test.stop(at: 200)
        XCTAssertEqual(test.phase, .finished)
        XCTAssertNil(test.result(date: .now))
    }

    func testStopInTheCoolDownFinishes() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<500)
        test.stop(at: 500)
        test.stop(at: 520)
        XCTAssertEqual(test.phase, .finished)
        XCTAssertNotNil(test.result(date: .now))
    }

    func testARampUnderAMinuteGivesNoResult() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<330)
        test.stop(at: 330)
        XCTAssertNil(test.result(date: .now))
    }

    // MARK: Max heart rate and the result

    func testMaxHeartRateCountsFromRampStartToTwoMinutesIntoCoolDown() {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<300, heartRate: { _ in 190 })           // warm-up: ignored
        run(&test, 300..<600, heartRate: { 100 + Double($0 - 300) / 10 })   // up to 129.9
        run(&test, 600..<605, cadence: { _ in 50 }, heartRate: { _ in 150 })
        run(&test, 605..<724, heartRate: { _ in 160 })         // within 120 s of the cool-down start (604)
        run(&test, 724..<800, heartRate: { _ in 185 })         // after: ignored
        XCTAssertEqual(test.result(date: .now)?.maxHR, 160)
    }

    func testResultCarriesTheEstimateForTheRider() throws {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<900)
        run(&test, 900..<905, cadence: { _ in 50 })
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let result = try XCTUnwrap(test.result(date: date))
        XCTAssertEqual(result.peakWatts, 249)
        XCTAssertEqual(result.startWatts, 100)
        XCTAssertEqual(result.protocolVersion, RampProtocol.version)
        XCTAssertEqual(result.wattsPerKg, 249.0 / 75, accuracy: 0.0001)
        XCTAssertEqual(result.rampSeconds, 904 - 300)
        XCTAssertEqual(result.date, date)
        XCTAssertEqual(result.estimate, VO2MaxFormula.estimate(peakWatts: 249, massKg: 75, age: 45, sex: .male))
    }

    func testResultRoundTripsThroughJSON() throws {
        var test = RampTest(startWatts: 100, profile: rider)
        run(&test, 0..<700)
        test.stop(at: 700)
        let result = try XCTUnwrap(test.result(date: Date(timeIntervalSince1970: 1_800_000_000)))
        let decoded = try JSONDecoder().decode(RampResult.self, from: JSONEncoder().encode(result))
        XCTAssertEqual(decoded, result)
    }

    private func input(t: Int, cadence: Double? = 90) -> SecondInput {
        SecondInput(t: Double(t), power: nil, cadence: cadence, heartRate: 120, trainerConnected: true)
    }
}
