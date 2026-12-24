import Foundation
import Observation
import FlasCore

enum TrainerState: Equatable {
    case idle
    case poweredOff
    case unauthorized
    /// No trainer remembered: looking, until the rider picks one.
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
        case .scanning: "Choose your trainer"
        case .connecting(let name): "Connecting to \(name)"
        case .connected(let name): "\(name) connected"
        case .controlling(let name): "\(name) connected"
        case .reconnecting(let name): "Reconnecting to \(name)"
        case .failed(let reason): reason
        }
    }
}

/// How this trainer can hold an all-out sprint (PRD 003): a fixed resistance,
/// a steep simulated hill, or not at all. Unknown until the features are read.
enum SprintSupport: Equatable {
    case unknown
    case resistance(ResistanceRange)
    case simulation
    case unsupported

    var canSprint: Bool {
        switch self {
        case .resistance, .simulation: true
        default: false
        }
    }
}

/// A sprint load: a share of the resistance range, or a grade in percent.
enum SprintLoad: Equatable {
    case fraction(Double)
    case grade(Double)

    static let defaultFraction = 0.5
    static let defaultGrade = 8.0

    static func `default`(for support: SprintSupport) -> SprintLoad {
        if case .simulation = support { return .grade(defaultGrade) }
        return .fraction(defaultFraction)
    }
}

/// A trainer or sensor heard nearby.
struct FoundDevice: Identifiable, Equatable {
    let id: UUID
    let name: String
}

struct TrainerReading: Equatable {
    var power: Int?
    var cadence: Double?
    var at: Date
}

/// The trainer as the rest of the app sees it: a real one over Bluetooth
/// (FTMS, or Tacx's FE-C), or the simulated one.
@MainActor
protocol TrainerLink: AnyObject, Observable {
    var state: TrainerState { get }
    var reading: TrainerReading? { get }
    var powerRange: PowerRange? { get }
    var targetWatts: Int? { get }
    var deviceName: String? { get }
    var sprintSupport: SprintSupport { get }
    /// Trainers nearby, while there is none to connect to.
    var found: [FoundDevice] { get }
    /// The optional cadence sensor; nil in the simulator.
    var cadenceSensor: CadenceSensor? { get }

    /// Connect to one of `found`, and remember it.
    func choose(_ id: UUID)
    /// Scan, or reconnect to the remembered trainer.
    func start()
    /// Requests control first if needed, and remembers the target so it can
    /// be re-sent after a reconnect.
    func setTargetPower(_ watts: Int)
    /// Leaves ERG for a sprint: holds a resistance (or a simulated grade) instead of watts.
    func setSprintLoad(_ load: SprintLoad)
    /// Reset (0x01) so the trainer does not stay locked at the last watts, then disconnect.
    func releaseControl()
    /// Forget the remembered trainer and scan again.
    func forget()
}
