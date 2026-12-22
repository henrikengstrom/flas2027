import Foundation
import SwiftData
import FlasCore

/// One ride in local history: the summary, plus the name of its one-second trace file.
@Model
final class SessionRecord {
    @Attribute(.unique) var id: UUID
    var startDate: Date
    var summaryJSON: Data
    var traceFile: String

    init(id: UUID = UUID(), summary: SessionSummary, traceFile: String) {
        self.id = id
        self.startDate = summary.startDate
        self.summaryJSON = (try? JSONEncoder().encode(summary)) ?? Data()
        self.traceFile = traceFile
    }

    var summary: SessionSummary? {
        try? JSONDecoder().decode(SessionSummary.self, from: summaryJSON)
    }
}
