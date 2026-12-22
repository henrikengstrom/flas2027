import Foundation
import FlasCore

/// Trace files live in Application Support/Traces, one per session.
enum TraceStore {
    static var directory: URL {
        get throws {
            let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let dir = base.appendingPathComponent("Traces", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
    }

    /// Writes the trace and returns its file name.
    static func write(_ records: [TraceRecord], id: UUID) throws -> String {
        let name = "\(id.uuidString).trace"
        try TraceCodec.encode(records).write(to: try directory.appendingPathComponent(name), options: .atomic)
        return name
    }

    static func read(_ name: String) throws -> [TraceRecord] {
        TraceCodec.decode(try Data(contentsOf: try directory.appendingPathComponent(name)))
    }

    static func delete(_ name: String) {
        if let url = try? directory.appendingPathComponent(name) {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
