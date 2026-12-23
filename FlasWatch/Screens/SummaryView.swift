import SwiftUI
import FlasCore

/// After the ride: burn with its honest band, fuel split, the three numbers
/// that say how the ride went, and how the other counters saw it.
struct SummaryView: View {
    let summary: SessionSummary
    /// Closes a ride's own summary. Nil when opened from History, which has its back button.
    var done: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if done == nil {
                    Label2(text: summary.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                }
                HStack(spacing: 5) {
                    FlasMark().frame(width: 12, height: 12)
                    Text("Zone 2 · \(Format.clock(summary.elapsed))")
                        .font(FlasFont.body(13))
                        .foregroundStyle(FlasColor.white)
                }
                HStack(alignment: .bottom, spacing: 8) {
                    Number(text: Format.whole(summary.totalKcal), size: 42)
                    VStack(alignment: .leading, spacing: 0) {
                        Label2(text: "KCAL ± \(summary.bandPercent)%")
                        Label2(text: "\(Format.whole(summary.activeKcal)) ACTIVE")
                    }
                    .padding(.bottom, 4)
                }
                FuelBar(fatGrams: summary.fatGrams, carbGrams: summary.carbGrams)
                    .frame(height: 8)
                Label2(text: "EST. FAT \(Format.whole(summary.fatGrams)) g · CARB \(Format.whole(summary.carbGrams)) g", uppercase: false)
                VStack(spacing: 5) {
                    row("IN ZONE", Format.clock(summary.inZoneSeconds))
                    row("WORK", "\(Format.whole(summary.workKJ)) kJ")
                    row("DRIFT", summary.driftPercent.map { String(format: "%.1f%%", $0) } ?? "–", color: driftColor)
                    if let power = summary.zone2Power { row("Z2 POWER", "\(Format.whole(power)) W") }
                    if let recovery = summary.recoveryBpm { row("RECOVERY", "−\(Format.whole(recovery)) bpm") }
                }
                .padding(.top, 4)
                Label2(text: comparisonLine)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                if summary.heartRateEstimatedSeconds > 0 {
                    Label2(text: "HR ESTIMATED \(Format.shortClock(Double(summary.heartRateEstimatedSeconds)))", color: FlasColor.amber)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 6)
        }
        .toolbar {
            if let done {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: done) {
                        Image(systemName: "checkmark")
                            .fontWeight(.bold)
                            .foregroundStyle(FlasColor.ground)
                    }
                    .tint(FlasColor.ice)
                    .accessibilityLabel("Done")
                }
            }
        }
    }

    private var comparisonLine: String {
        var line = "WAHOO \(Format.whole(summary.wahooKcal))"
        if let apple = summary.appleKcal { line += " · HR-ONLY ≈ \(Format.whole(apple))" }
        return line
    }

    private var driftColor: Color {
        guard let drift = summary.driftPercent else { return FlasColor.dim }
        return drift < DriftCheck.goodBelow ? FlasColor.ice : drift > DriftCheck.tooHighAbove ? FlasColor.amber : FlasColor.white
    }

    private func row(_ label: String, _ value: String, color: Color = FlasColor.white) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Label2(text: label)
            Spacer()
            Number(text: value, size: 16, color: color)
        }
    }
}

/// Fat (amber) and carbohydrate (ice) by energy share.
struct FuelBar: View {
    let fatGrams: Double
    let carbGrams: Double

    var body: some View {
        GeometryReader { geo in
            let fat = fatGrams * FuelMix.fatKcalPerGram
            let carb = carbGrams * FuelMix.carbKcalPerGram
            let share = fat + carb > 0 ? fat / (fat + carb) : 0.5
            HStack(spacing: 2) {
                UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 4)
                    .fill(FlasColor.amber)
                    .frame(width: max((geo.size.width - 2) * share, 0))
                UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4)
                    .fill(FlasColor.ice)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The icon's ring, small, to sign a header.
struct FlasMark: View {
    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let ring = Path(ellipseIn: CGRect(x: size.width / 2 - r, y: size.height / 2 - r, width: 2 * r, height: 2 * r))
            context.stroke(ring.strokedPath(StrokeStyle(lineWidth: r * 0.55)).offsetBy(dx: 0, dy: 0), with: .color(FlasColor.ice))
        }
        .accessibilityHidden(true)
    }
}
