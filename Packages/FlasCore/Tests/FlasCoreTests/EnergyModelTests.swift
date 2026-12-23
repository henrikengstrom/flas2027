import XCTest
@testable import FlasCore

final class EnergyModelTests: XCTestCase {
    func testRegressionWorkedRide() {
        var profile = RiderProfile.example
        profile.bodyFatPercent = 20
        var ledger = EnergyLedger(model: EnergyModel(profile: profile))
        let watts = 627_000.0 / 3608.0
        for _ in 0..<3608 {
            ledger.add(power: watts, heartRate: 133, rer: 0.88)
        }
        XCTAssertEqual(ledger.workKJ, 627.0, accuracy: 0.01)
        XCTAssertEqual(ledger.totalKcal, 730.5, accuracy: 0.5)
        XCTAssertEqual(ledger.activeKcal, 653.7, accuracy: 0.5)
        XCTAssertEqual(ledger.wahooKcal, 627.0, accuracy: 0.01)
        XCTAssertEqual(ledger.heartRateEstimatedSeconds, 0)
    }

    func testLabEfficiency() {
        var profile = RiderProfile.example
        profile.labEfficiency = 0.2
        let model = EnergyModel(profile: profile)
        XCTAssertEqual(model.totalKcalPerMinute(power: 200, rer: 0.88), 14.34, accuracy: 0.01)
        XCTAssertEqual(model.modelBandFraction, 0.03)
        XCTAssertEqual(EnergyModel(profile: .example).modelBandFraction, 0.07)
    }

    func testKeytelMale() {
        let model = EnergyModel(profile: .example)   // 85 kg, 45 y, male
        XCTAssertEqual(model.heartRateKcalPerMinute(heartRate: 130), 12.64, accuracy: 0.01)
    }

    func testKeytelNeverBelowResting() {
        let model = EnergyModel(profile: .example)
        XCTAssertEqual(model.heartRateKcalPerMinute(heartRate: 40), model.restingKcalPerMinute(), accuracy: 1e-9)
    }

    func testMissingBodyFatUsesDefault() {
        var male = RiderProfile.example
        male.bodyFatPercent = nil
        XCTAssertEqual(male.effectiveBodyFatPercent, 18)
        XCTAssertEqual(male.leanMassKg, 69.7, accuracy: 0.001)
        var female = male
        female.sex = .female
        XCTAssertEqual(female.effectiveBodyFatPercent, 25)
    }

    func testFuelMixRER() {
        let zones = ZoneCalculator.table(for: .example, ceilingAdjustment: 0)   // Z2 126…138, Z3 139…150
        XCTAssertEqual(FuelMix.rer(heartRate: 126, zones: zones), 0.85, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.rer(heartRate: 138, zones: zones), 0.90, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.rer(heartRate: 150, zones: zones), 0.95, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.rer(heartRate: 170, zones: zones), 0.95, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.rer(heartRate: 100, zones: zones), 0.82, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.rer(heartRate: nil, zones: zones), 0.88, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.fatFraction(rer: 0.85), 0.5, accuracy: 1e-9)
        XCTAssertEqual(FuelMix.fatFraction(rer: 1.1), 0, accuracy: 1e-9)
    }

    func testFatAndCarbGramsAddUpToTotal() {
        var ledger = EnergyLedger(model: EnergyModel(profile: .example))
        for _ in 0..<600 { ledger.add(power: 176, heartRate: 133, rer: 0.85) }
        let fromGrams = ledger.fatGrams * FuelMix.fatKcalPerGram + ledger.carbGrams * FuelMix.carbKcalPerGram
        XCTAssertEqual(fromGrams, ledger.totalKcal, accuracy: 0.01)
        XCTAssertEqual(ledger.fatGrams * FuelMix.fatKcalPerGram, ledger.totalKcal / 2, accuracy: 0.01)
    }

    func testHeartRateEstimatedSecondsCounted() {
        var ledger = EnergyLedger(model: EnergyModel(profile: .example))
        for _ in 0..<10 { ledger.add(power: nil, heartRate: 120, rer: 0.85) }
        for _ in 0..<5 { ledger.add(power: 0, heartRate: 120, rer: 0.85) }   // coasting counts too
        XCTAssertEqual(ledger.heartRateEstimatedSeconds, 15)
        XCTAssertEqual(ledger.workKJ, 0)
        XCTAssertGreaterThan(ledger.totalKcal, 0)
    }

    func testNoPowerNoHeartRateUsesResting() {
        let model = EnergyModel(profile: .example)
        var ledger = EnergyLedger(model: model)
        for _ in 0..<60 { ledger.add(power: nil, heartRate: nil, rer: 0.88) }
        XCTAssertEqual(ledger.totalKcal, model.restingKcalPerMinute(), accuracy: 1e-6)
        XCTAssertEqual(ledger.activeKcal, 0, accuracy: 1e-9)
    }
}
