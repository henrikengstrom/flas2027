import Foundation

public enum LinkEvent: Equatable, Sendable {
    case lost
    case back
}

/// Watches the trainer link once a second during a ride and says when it is
/// lost (after a short grace, so a blip stays quiet) and when it comes back.
/// Silent until the trainer has been connected once.
public struct LinkWatch: Sendable {
    public static let graceSeconds = 3

    private var armed = false
    private var lost = false
    private var downSeconds = 0

    public init() {}

    public mutating func update(connected: Bool) -> LinkEvent? {
        if connected {
            armed = true
            downSeconds = 0
            if lost {
                lost = false
                return .back
            }
            return nil
        }
        guard armed, !lost else { return nil }
        downSeconds += 1
        if downSeconds >= Self.graceSeconds {
            lost = true
            return .lost
        }
        return nil
    }
}
