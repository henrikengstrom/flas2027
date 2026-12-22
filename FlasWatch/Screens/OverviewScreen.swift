import SwiftUI
import FlasCore

/// The layout from the Workout app, with one slot that rotates every few
/// seconds through rate, finish, power, drift and fat. Only the slot rotates,
/// so the thing you glanced for never leaves.
struct OverviewScreen: View {
    let snapshot: SessionSnapshot
    /// When the snapshot arrived, to run the hundredths between ticks. Nil freezes them.
    var liveSince: Date? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ScreenHeader { Chip(text: chipText, color: chipColor) }
            elapsed
            row(value: Format.whole(snapshot.activeKcal), unit: "ACTIVE\nCAL")
            row(value: Format.whole(snapshot.totalKcal), unit: "TOTAL\nCAL")
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Number(text: snapshot.heartRate.map(Format.whole) ?? "–", size: 28)
                Image(systemName: "heart.fill").font(.system(size: 14)).foregroundStyle(FlasColor.dim)
            }
            RotatingSlot(snapshot: snapshot)
        }
        .padding(.horizontal, 6)
    }

    private var chipText: String {
        snapshot.phase == .hold ? "Z2" : snapshot.phase == .warmUp ? "WARM-UP" : "COOL-DOWN"
    }

    private var chipColor: Color {
        snapshot.zoneState?.color ?? FlasColor.dim
    }

    @ViewBuilder private var elapsed: some View {
        if let liveSince {
            TimelineView(.periodic(from: liveSince, by: 0.05)) { context in
                let extra = min(context.date.timeIntervalSince(liveSince), 1)
                Number(text: Format.clockHundredths(snapshot.elapsed + extra), size: 30, color: FlasColor.iceLight)
            }
        } else {
            Number(text: Format.clockHundredths(snapshot.elapsed + 0.46), size: 30, color: FlasColor.iceLight)
        }
    }

    private func row(value: String, unit: String) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Number(text: value, size: 28)
            Text(unit)
                .font(FlasFont.label(9))
                .tracking(0.7)
                .foregroundStyle(FlasColor.dim)
                .lineSpacing(-2)
        }
    }
}

struct RotatingSlot: View {
    let snapshot: SessionSnapshot
    static let period: TimeInterval = 4

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.period)) { context in
            let items = slotItems
            let index = Int(context.date.timeIntervalSinceReferenceDate / Self.period) % items.count
            let item = items[index]
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Number(text: item.value, size: 24, color: item.color)
                Label2(text: item.label)
            }
            .id(index)
            .transition(.opacity)
        }
    }

    private var slotItems: [(value: String, label: String, color: Color)] {
        var items: [(String, String, Color)] = [
            (Format.whole(snapshot.ratePerHour), "KCAL/H NOW", FlasColor.ice),
            ("≈" + Format.whole(snapshot.finishKcal), "KCAL AT END", FlasColor.ice),
            (snapshot.power3s.map { "\($0)" } ?? "–", "W", FlasColor.white),
        ]
        if let drift = snapshot.driftPercent {
            items.append((String(format: "%.1f%%", drift), "DRIFT", FlasColor.white))
        }
        items.append((Format.whole(snapshot.fatGrams), "G FAT EST.", FlasColor.white))
        return items
    }
}
