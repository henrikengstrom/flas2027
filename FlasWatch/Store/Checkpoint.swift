import Foundation
import FlasCore

/// The running ride, saved once a minute so a crash or a dead battery loses
/// at most a minute. Cleared when the ride ends normally; recovered into
/// history at the next launch otherwise.
struct Checkpoint: Codable {
    var id: UUID
    var summary: SessionSummary
    var traceFile: String

    private static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("checkpoint.json")
    }

    static func save(_ checkpoint: Checkpoint) {
        guard let url, let data = try? JSONEncoder().encode(checkpoint) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func load() -> Checkpoint? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Checkpoint.self, from: data)
    }

    static func clear() {
        guard let url else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
