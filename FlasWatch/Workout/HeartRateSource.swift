import Foundation
import FlasCore

/// Where live heart rate comes from: the watch sensor through the workout
/// builder, or the heart model in the simulator.
@MainActor
protocol HeartRateSource: AnyObject {
    /// Reading for the coming second; nil when there is no fresh value.
    func reading(power: Double, at date: Date) -> Double?
}

/// Live heart rate from `HKLiveWorkoutBuilder`, fed by the session engine.
@MainActor
final class LiveHeartRate: HeartRateSource {
    /// Readings older than this count as missing.
    static let maximumAge: TimeInterval = 10

    private(set) var latest: (bpm: Double, at: Date)?

    func update(bpm: Double, at date: Date) {
        latest = (bpm, date)
    }

    func reading(power: Double, at date: Date) -> Double? {
        guard let latest, date.timeIntervalSince(latest.at) <= Self.maximumAge else { return nil }
        return latest.bpm
    }
}

/// The analysis's first-order heart model, driven by the simulated trainer's power.
@MainActor
final class SimulatedHeartRate: HeartRateSource {
    private var model = HeartModel(seed: UInt64(Date.now.timeIntervalSince1970))

    func reading(power: Double, at date: Date) -> Double? {
        model.step(power: power)
    }
}
