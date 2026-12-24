/// One FTMS control-point command in flight at a time: the next is written
/// only after the trainer's indication answers the last, a write error, or a
/// timeout. A queued target (power, resistance or simulation) is replaced by the latest.
public struct ControlPointQueue: Sendable {
    public static let responseTimeout = 2.0

    public struct Step: Equatable, Sendable {
        /// The command that just finished, if any.
        public var completed: ControlPointCommand?
        public var succeeded: Bool
        /// False when the trainer stayed silent or the write failed: that is not a refusal.
        public var answered = false
        /// The command to write now, if any.
        public var next: ControlPointCommand?
    }

    private var inFlight: (command: ControlPointCommand, sentAt: Double)?
    private var pending: [ControlPointCommand] = []
    private var lastNow = 0.0

    public init() {}

    public var isIdle: Bool { inFlight == nil && pending.isEmpty }

    /// Queues a command. Returns it if it should be written now.
    public mutating func enqueue(_ command: ControlPointCommand, now: Double) -> ControlPointCommand? {
        lastNow = now
        if command.isTarget, let index = pending.firstIndex(where: \.isTarget) {
            pending[index] = command
        } else {
            pending.append(command)
        }
        guard inFlight == nil else { return nil }
        return advance(now: now)
    }

    /// The trainer answered. Responses for a command not in flight are ignored.
    public mutating func handle(_ response: ControlPointResponse, now: Double) -> Step {
        guard let current = inFlight, current.command.opCode == response.requestOpCode else {
            return Step(completed: nil, succeeded: false, next: nil)
        }
        return finish(current.command, succeeded: response.isSuccess, answered: true, now: now)
    }

    /// The write itself failed (an ATT error).
    public mutating func writeFailed() -> Step {
        guard let current = inFlight else { return Step(completed: nil, succeeded: false, next: nil) }
        return finish(current.command, succeeded: false, now: lastNow)
    }

    /// Gives up on a command the trainer never answered.
    public mutating func timeout(now: Double) -> Step {
        guard let current = inFlight, now - current.sentAt > Self.responseTimeout else {
            return Step(completed: nil, succeeded: false, next: nil)
        }
        return finish(current.command, succeeded: false, now: now)
    }

    /// Link lost: forget everything.
    public mutating func reset() {
        inFlight = nil
        pending = []
    }

    private mutating func finish(_ command: ControlPointCommand, succeeded: Bool, answered: Bool = false, now: Double) -> Step {
        inFlight = nil
        return Step(completed: command, succeeded: succeeded, answered: answered, next: advance(now: now))
    }

    private mutating func advance(now: Double) -> ControlPointCommand? {
        guard !pending.isEmpty else { return nil }
        let command = pending.removeFirst()
        inFlight = (command, now)
        lastNow = now
        return command
    }
}

/// FTMS Machine Status (0x2ADA) notifications that matter to the app.
public enum MachineStatus: Equatable, Sendable {
    case reset
    case stoppedOrPaused
    case startedOrResumed
    case targetPowerChanged(Int)
    case controlLost
    case other(UInt8)

    public static func parse(_ bytes: [UInt8]) -> MachineStatus? {
        guard let op = bytes.first else { return nil }
        switch op {
        case 0x01: return .reset
        case 0x02: return .stoppedOrPaused
        case 0x04: return .startedOrResumed
        case 0x08:
            guard bytes.count >= 3 else { return .other(op) }
            return .targetPowerChanged(Int(Int16(bitPattern: UInt16(bytes[1]) | UInt16(bytes[2]) << 8)))
        case 0xFF: return .controlLost
        default: return .other(op)
        }
    }
}
