import Foundation
import HealthKit
import os

private let log = Logger(subsystem: "app.flas.watch", category: "workout")

/// One ride's HealthKit cycling workout: it keeps the app alive wrist-down and
/// the Bluetooth link up, brings live heart rate, and saves to Health.
/// Make a new one for every ride, so a ride still saving never touches the next.
@MainActor
final class WorkoutRecorder: NSObject {
    /// Live heart rate from the builder.
    var onHeartRate: ((_ bpm: Double, _ at: Date) -> Void)?
    var onFailure: ((String) -> Void)?
    /// The system ended or stopped the workout without being asked.
    var onSystemEnd: (() -> Void)?

    /// True once the builder is collecting; samples wait until then.
    private(set) var collecting = false

    private let health: HealthProfileReader
    private var workout: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    /// Set once we end the workout ourselves, so its end isn't taken for the system's.
    private var finishing = false

    init(health: HealthProfileReader) {
        self.health = health
    }

    /// Starts an indoor cycling workout. Throws when Health refuses; the ride
    /// carries on either way.
    func start(at date: Date, collectEnergy: Bool) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try? await health.requestAuthorization()
        guard !finishing else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .cycling
        configuration.locationType = .indoor
        let workout = try HKWorkoutSession(healthStore: health.store, configuration: configuration)
        let builder = workout.associatedWorkoutBuilder()
        let source = HKLiveWorkoutDataSource(healthStore: health.store, workoutConfiguration: configuration)
        if !collectEnergy {
            source.disableCollection(for: HKQuantityType(.activeEnergyBurned))
            source.disableCollection(for: HKQuantityType(.basalEnergyBurned))
        }
        builder.dataSource = source
        workout.delegate = self
        builder.delegate = self
        self.workout = workout
        self.builder = builder
        workout.startActivity(with: date)
        log.info("workout activity started; beginning collection")
        try await builder.beginCollection(at: date)
        if !finishing {
            collecting = true
            log.info("collecting")
        }
    }

    func pause() { workout?.pause() }
    func resume() { workout?.resume() }

    func add(_ samples: [HKSample]) {
        guard collecting, let builder, !samples.isEmpty else { return }
        builder.add(samples) { _, _ in }
    }

    /// The builder's running total for a type, in `unit`.
    func sum(_ type: HKQuantityType, unit: HKUnit) -> Double? {
        builder?.statistics(for: type)?.sumQuantity()?.doubleValue(for: unit)
    }

    /// Ends the workout and saves it with `metadata`. `beforeFinish` runs on
    /// the ended builder, before the save, to read its statistics.
    func finish<T>(metadata: [String: Any], beforeFinish: (WorkoutRecorder) -> T?) async throws -> T? {
        finishing = true
        guard let workout, let builder, collecting else {
            // Collection never began: close the session; the ride is kept anyway.
            workout?.end()
            return nil
        }
        collecting = false
        workout.end()
        try await builder.endCollection(at: .now)
        try await builder.addMetadata(metadata)
        let value = beforeFinish(self)
        _ = try await builder.finishWorkout()
        return value
    }

    fileprivate func systemEnded(_ session: HKWorkoutSession) {
        guard !finishing, session === workout else { return }
        log.error("workout ended by the system")
        onSystemEnd?()
    }
}

extension WorkoutRecorder: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartRate = HKQuantityType(.heartRate)
        guard collectedTypes.contains(heartRate),
              let statistics = workoutBuilder.statistics(for: heartRate),
              let quantity = statistics.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let date = statistics.mostRecentQuantityDateInterval()?.end ?? .now
        Task { @MainActor [weak self] in self?.onHeartRate?(bpm, date) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

extension WorkoutRecorder: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended || toState == .stopped else { return }
        let id = ObjectIdentifier(workoutSession)
        Task { @MainActor [weak self] in
            guard let self, let current = self.workout, ObjectIdentifier(current) == id else { return }
            self.systemEnded(current)
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in self?.onFailure?("Workout error: \(message)") }
    }
}
