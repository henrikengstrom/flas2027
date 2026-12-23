import SwiftUI
import FlasCore

/// What the legs and heart are doing: smoothed power, cadence, watts per beat,
/// drift against its 5 % limit, and Zone 2 power against the last ride.
struct EngineScreen: View {
    let snapshot: SessionSnapshot
    /// Zone 2 power of the previous ride, for the trend line.
    var previousZone2Power: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Tile {
                    Number(text: snapshot.power3s.map { "\($0)" } ?? "–", size: 24)
                    Label2(text: "W · 3S POWER")
                }
                Tile {
                    Number(text: snapshot.cadence.map(Format.whole) ?? "–", size: 24)
                    Label2(text: "RPM")
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Label2(text: "WATTS PER BEAT")
                Spacer()
                Number(text: snapshot.wattsPerBeat.map { String(format: "%.2f", $0) } ?? "–", size: 18)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Label2(text: "HR DRIFT")
                    Spacer()
                    Number(text: snapshot.driftPercent.map { String(format: "%.1f%%", $0) } ?? "–", size: 18, color: driftColor)
                }
                DriftMeter(percent: snapshot.driftPercent ?? 0)
                    .frame(height: 8)
            }
            Text(trendLine)
                .font(FlasFont.label(11))
                .tracking(0.6)
                .foregroundStyle(FlasColor.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .flasHeader { Chip(text: "ENGINE", color: FlasColor.white, outline: FlasColor.chipLine) }
    }

    private var driftColor: Color {
        guard let drift = snapshot.driftPercent else { return FlasColor.dim }
        return drift < DriftCheck.goodBelow ? FlasColor.ice : drift > DriftCheck.tooHighAbove ? FlasColor.amber : FlasColor.white
    }

    private var trendLine: String {
        guard let power = snapshot.zone2Power else { return "Z2 POWER AFTER WARM-UP" }
        var line = "Z2 POWER \(Int(power.rounded())) W"
        if let previousZone2Power {
            let delta = Int((power - previousZone2Power).rounded())
            line += delta == 0 ? " · SAME AS LAST" : " · \(delta > 0 ? "+" : "−")\(abs(delta)) W VS LAST"
        }
        return line
    }
}

/// Twenty segments for 0–5 % drift, with a tick at 3.5 %.
struct DriftMeter: View {
    let percent: Double
    static let segments = 20
    static let limit = 5.0

    var body: some View {
        GeometryReader { geo in
            let gap = 2.0
            let width = max((geo.size.width - gap * Double(Self.segments - 1)) / Double(Self.segments), 0)
            let lit = Int((min(max(percent, 0), Self.limit) / Self.limit * Double(Self.segments)).rounded())
            let markX = geo.size.width * DriftCheck.goodBelow / Self.limit
            ZStack(alignment: .leading) {
                HStack(spacing: gap) {
                    ForEach(0..<Self.segments, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(index < lit ? color(for: index) : FlasColor.idle.opacity(0.6))
                            .frame(width: width)
                    }
                }
                Rectangle()
                    .fill(FlasColor.white)
                    .frame(width: 1.5, height: geo.size.height + 6)
                    .offset(x: markX - 0.75)
            }
        }
        .accessibilityLabel(String(format: "Drift %.1f percent", percent))
    }

    private func color(for index: Int) -> Color {
        Double(index + 1) / Double(Self.segments) * Self.limit <= DriftCheck.goodBelow ? FlasColor.ice : FlasColor.amber
    }
}
