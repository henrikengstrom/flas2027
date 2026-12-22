import SwiftUI
import SwiftData
import FlasCore

/// Past rides, newest first, under the Zone 2 power trend: the number that
/// says whether the base is growing.
struct HistoryView: View {
    /// Sample trend for screenshots; real use reads the store.
    var demoTrend: [Double]? = nil
    @Query(sort: \SessionRecord.startDate, order: .reverse) private var records: [SessionRecord]
    @Environment(\.modelContext) private var context

    var body: some View {
        List {
            let trend = demoTrend ?? Array(summaries.compactMap(\.summary.zone2Power).prefix(12).reversed())
            if !trend.isEmpty {
                TrendChart(values: trend)
                    .listRowBackground(Color.clear)
            }
            ForEach(summaries, id: \.id) { item in
                NavigationLink {
                    SummaryView(summary: item.summary)
                } label: {
                    HistoryRow(summary: item.summary)
                }
                .flasRow()
            }
            .onDelete(perform: delete)
        }
        .overlay {
            if summaries.isEmpty {
                ContentUnavailableView("No rides yet", systemImage: "bicycle",
                                       description: Text("Your rides and Zone 2 power show up here."))
            }
        }
        .navigationTitle("History")
    }

    private var summaries: [(id: UUID, summary: SessionSummary)] {
        if demoTrend != nil {
            return (0..<4).map { index in
                var summary = Demo.summary
                summary.startDate = Date(timeIntervalSinceNow: -Double(index) * 2 * 86_400)
                summary.zone2Power = Demo.trend[Demo.trend.count - 1 - index]
                return (UUID(), summary)
            }
        }
        return records.compactMap { record in record.summary.map { (record.id, $0) } }
    }

    private func delete(at offsets: IndexSet) {
        let all = records
        for index in offsets where index < all.count {
            TraceStore.delete(all[index].traceFile)
            context.delete(all[index])
        }
        try? context.save()
    }
}

private struct HistoryRow: View {
    let summary: SessionSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(summary.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                .font(FlasFont.body(13))
                .foregroundStyle(FlasColor.white)
            HStack(spacing: 8) {
                Label2(text: Format.clock(summary.elapsed))
                Label2(text: "\(Format.whole(summary.totalKcal)) KCAL")
                if let power = summary.zone2Power { Label2(text: "\(Format.whole(power)) W", color: FlasColor.ice) }
            }
        }
    }
}

/// One segmented column per ride; the latest white, earlier ones idle.
struct TrendChart: View {
    let values: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Label2(text: "Z2 POWER")
                    Label2(text: values.count > 1 ? "LAST \(values.count) RIDES" : "FIRST RIDE", size: 11)
                }
                Spacer()
                if let last = values.last {
                    Number(text: "\(Format.whole(last)) W", size: 16)
                }
                if values.count > 1, let first = values.first, let last = values.last {
                    Text(Format.signed(Int((last - first).rounded())))
                        .font(FlasFont.number(11))
                        .foregroundStyle(last >= first ? FlasColor.ice : FlasColor.amber)
                }
            }
            Canvas { context, size in
                let low = (values.min() ?? 0) - 10
                let high = max((values.max() ?? 1), low + 1)
                let segments = 8
                let gap = 3.0
                let columnWidth = (size.width - gap * Double(values.count - 1)) / Double(max(values.count, 1))
                let segmentHeight = (size.height - Double(segments - 1) * 2) / Double(segments)
                for (index, value) in values.enumerated() {
                    let lit = Int(((value - low) / (high - low) * Double(segments)).rounded(.up))
                    let x = Double(index) * (columnWidth + gap)
                    let color = index == values.count - 1 ? FlasColor.white : FlasColor.idle
                    for segment in 0..<min(lit, segments) {
                        let y = size.height - Double(segment + 1) * segmentHeight - Double(segment) * 2
                        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: columnWidth, height: segmentHeight), cornerRadius: 1),
                                     with: .color(color))
                    }
                }
            }
            .frame(height: 56)
            .accessibilityLabel("Zone 2 power over the last \(values.count) rides")
        }
    }
}
