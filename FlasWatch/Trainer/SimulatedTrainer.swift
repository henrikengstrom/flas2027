import Foundation
import Observation
import FlasCore

/// A trainer that exists only in software, for the watch simulator (which has
/// no Bluetooth) and for demos. Power follows the target with a 3 s lag;
/// cadence wanders around 88 rpm.
@MainActor
@Observable
final class SimulatedTrainer: TrainerLink {
    private(set) var state: TrainerState = .idle
    private(set) var reading: TrainerReading?
    private(set) var powerRange: PowerRange? = PowerRange(minimum: 0, maximum: 2000, increment: 1)
    private(set) var targetWatts: Int?
    private(set) var deviceName: String? = "KICKR SIM"

    /// Set by tests or demos to simulate the rider stopping pedalling.
    var cadenceOverride: Double?
    /// The simulated rider's limit: above this target their cadence falls to 50 rpm.
    var capacityWatts: Double?

    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var power: Double = 0
    @ObservationIgnored private var tick = 0
    /// Wall time per simulated second.
    @ObservationIgnored private let stepInterval: Duration

    init(stepInterval: Duration = .seconds(1)) {
        self.stepInterval = stepInterval
    }

    func start() {
        guard loop == nil else { return }
        state = .connecting("KICKR SIM")
        loop = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            self?.state = .controlling("KICKR SIM")
            while !Task.isCancelled {
                guard let self else { return }
                self.step()
                try? await Task.sleep(for: self.stepInterval)
            }
        }
    }

    func setTargetPower(_ watts: Int) {
        targetWatts = max(watts, 0)
    }

    func releaseControl() {
        targetWatts = nil
        loop?.cancel()
        loop = nil
        state = .idle
        power = 0
        reading = nil
    }

    func forget() {
        releaseControl()
        start()
    }

    private func step() {
        tick += 1
        let tooHard = capacityWatts.map { Double(targetWatts ?? 0) > $0 } ?? false
        let cadence = cadenceOverride ?? (tooHard ? 50 : 88 + 2 * sin(Double(tick) / 17))
        let target = cadence < 30 ? 0 : Double(targetWatts ?? 0)
        power += (target - power) / 3
        reading = TrainerReading(power: Int(power.rounded()), cadence: cadence, at: .now)
    }
}
