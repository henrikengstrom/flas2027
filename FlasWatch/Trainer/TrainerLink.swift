import Foundation
import Observation
import FlasCore

enum TrainerState: Equatable {
    case idle
    case poweredOff
    case unauthorized
    case scanning
    case connecting(String)
    case connected(String)
    case controlling(String)
    case reconnecting(String)
    case failed(String)

    var isControlling: Bool {
        if case .controlling = self { return true }
        return false
    }

    /// One short line for the Control screen and the trainer test screen.
    var label: String {
        switch self {
        case .idle: "Not connected"
        case .poweredOff: "Bluetooth is off"
        case .unauthorized: "Bluetooth not allowed"
        case .scanning: "Looking for trainer"
        case .connecting(let name): "Connecting to \(name)"
        case .connected(let name): "\(name) connected"
        case .controlling(let name): "\(name) connected"
        case .reconnecting(let name): "Reconnecting to \(name)"
        case .failed(let reason): reason
        }
    }
}

struct TrainerReading: Equatable {
    var power: Int?
    var cadence: Double?
    var at: Date
}

/// The trainer as the rest of the app sees it: a real FTMS trainer over
/// Bluetooth, or the simulated one.
@MainActor
protocol TrainerLink: AnyObject, Observable {
    var state: TrainerState { get }
    var reading: TrainerReading? { get }
    var powerRange: PowerRange? { get }
    var targetWatts: Int? { get }
    var deviceName: String? { get }

    /// Scan, or reconnect to the remembered trainer.
    func start()
    /// Requests control first if needed, and remembers the target so it can
    /// be re-sent after a reconnect.
    func setTargetPower(_ watts: Int)
    /// Reset (0x01) so the trainer does not stay locked at the last watts, then disconnect.
    func releaseControl()
    /// Forget the remembered trainer and scan again.
    func forget()
}
