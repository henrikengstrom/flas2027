import Foundation
import HealthKit
import FlasCore

/// Where a first-run value came from, shown next to it.
enum FieldSource: Equatable {
    case health, health30Day, healthYear, entered, missing
    /// From the age formula; `observed` is a year's highest that looked too low to be a max.
    case estimated(observed: Int?)

    var label: String {
        switch self {
        case .health: "From Health"
        case .health30Day: "Health, typical over 30 days"
        case .healthYear: "Highest in Health this year"
        case .entered: "Entered"
        case .missing: "Needed"
        case .estimated(let observed?): "Estimated from age. Health's highest, \(observed), looks low"
        case .estimated(nil): "Estimated from age"
        }
    }

    /// Worth a second look: shown amber.
    var needsAttention: Bool {
        switch self {
        case .missing, .estimated(observed: _?): true
        default: false
        }
    }
}

struct ProfileField<T: Equatable>: Equatable {
    var value: T?
    var source: FieldSource

    static var missing: ProfileField { ProfileField(value: nil, source: .missing) }
}

/// Everything first run can prefill from Health.
struct ProfileDraft: Equatable {
    var mass: ProfileField<Double> = .missing
    var height: ProfileField<Double> = .missing
    var bodyFat: ProfileField<Double> = .missing
    var age: ProfileField<Int> = .missing
    var sex: ProfileField<Sex> = .missing
    var restingHR: ProfileField<Int> = .missing
    var maxHR: ProfileField<Int> = .missing
}

@MainActor
final class HealthProfileReader {
    let store = HKHealthStore()

    static let readTypes: Set<HKObjectType> = [
        HKCharacteristicType(.dateOfBirth),
        HKCharacteristicType(.biologicalSex),
        HKQuantityType(.height),
        HKQuantityType(.bodyMass),
        HKQuantityType(.bodyFatPercentage),
        HKQuantityType(.restingHeartRate),
        HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.basalEnergyBurned),
        HKObjectType.workoutType(),
        HKQuantityType(.vo2Max),
    ]

    static let shareTypes: Set<HKSampleType> = [
        HKObjectType.workoutType(),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.basalEnergyBurned),
        HKQuantityType(.cyclingPower),
        HKQuantityType(.cyclingCadence),
        HKQuantityType(.heartRate),
        HKQuantityType(.vo2Max),
    ]

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
    }

    /// A ramp test's VO2 max, tagged as measured to the rider's limit, with
    /// how Flås got it. Only when the rider has turned the setting on.
    func saveVO2Max(_ result: RampResult) async throws {
        guard isAvailable else { return }
        let unit = HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        let sample = HKQuantitySample(
            type: HKQuantityType(.vo2Max),
            quantity: HKQuantity(unit: unit, doubleValue: result.estimate.mlPerKgMin),
            start: result.date, end: result.date,
            metadata: [
                HKMetadataKeyVO2MaxTestType: HKVO2MaxTestType.maxExercise.rawValue,
                "FlasFormula": result.estimate.formula,
                "FlasRampProtocol": result.protocolVersion,
                "FlasPeakWatts": result.peakWatts,
            ]
        )
        try await store.save(sample)
    }

    func readDraft() async -> ProfileDraft {
        var draft = ProfileDraft()
        if let kg = await latest(.bodyMass, unit: .gramUnit(with: .kilo)) {
            draft.mass = ProfileField(value: kg, source: .health)
        }
        if let cm = await latest(.height, unit: .meterUnit(with: .centi)) {
            draft.height = ProfileField(value: cm, source: .health)
        }
        if let fraction = await latest(.bodyFatPercentage, unit: .percent()) {
            draft.bodyFat = ProfileField(value: fraction * 100, source: .health)
        }
        if let birth = try? store.dateOfBirthComponents(), let date = Calendar.current.date(from: birth) {
            let years = Calendar.current.dateComponents([.year], from: date, to: .now).year ?? 0
            draft.age = ProfileField(value: years, source: .health)
        }
        if let sex = try? store.biologicalSex().biologicalSex {
            switch sex {
            case .female: draft.sex = ProfileField(value: .female, source: .health)
            case .male: draft.sex = ProfileField(value: .male, source: .health)
            default: break
            }
        }
        if let resting = await restingHeartRateMedian(days: 30) {
            draft.restingHR = ProfileField(value: resting, source: .health30Day)
        }
        if let highest = await highestHeartRate(days: 365) {
            draft.maxHR = ProfileField(value: highest, source: .healthYear)
        }
        return draft
    }

    /// Re-read before every session: weight drives the oxygen-cost model.
    func latestMass() async -> Double? {
        await latest(.bodyMass, unit: .gramUnit(with: .kilo))
    }

    private func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        return try? await descriptor.result(for: store).first?.quantity.doubleValue(for: unit)
    }

    private func restingHeartRateMedian(days: Int) async -> Int? {
        let start = Calendar.current.date(byAdding: .day, value: -days, to: .now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: nil)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.restingHeartRate), predicate: predicate)],
            sortDescriptors: []
        )
        guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let values = samples.map { $0.quantity.doubleValue(for: bpm) }.sorted()
        return Int(values[values.count / 2].rounded())
    }

    /// Highest heart rate in a year of samples, offered for confirmation (the rider can edit it).
    /// Flås's own samples are left out: they repeat the watch's, or in the
    /// simulator they are the simulated heart.
    private func highestHeartRate(days: Int) async -> Int? {
        let start = Calendar.current.date(byAdding: .day, value: -days, to: .now)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: nil),
            NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default())),
        ])
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: predicate),
            options: .discreteMax
        )
        let bpm = HKUnit.count().unitDivided(by: .minute())
        guard let value = try? await descriptor.result(for: store)?.maximumQuantity()?.doubleValue(for: bpm) else { return nil }
        return Int(value.rounded())
    }
}
