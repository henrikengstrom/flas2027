import SwiftUI
import FlasCore

/// The zones as their own page, from Settings.
struct ZonesView: View {
    let zones: ZoneTable
    let indicative: Bool

    var body: some View {
        ScrollView {
            ZonesTable(zones: zones, indicative: indicative)
                .padding(.horizontal, 4)
        }
        .navigationTitle("Zones")
    }
}

/// The five zones, with the method named so a guess reads differently from a measurement.
struct ZonesTable: View {
    let zones: ZoneTable
    let indicative: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach([5, 4, 3, 2, 1], id: \.self) { zone in
                let range = zones.range(zone: zone)
                HStack(spacing: 8) {
                    Text("Z\(zone)")
                        .font(FlasFont.label(12))
                        .foregroundStyle(color(zone))
                        .frame(width: 24, alignment: .leading)
                    ZoneStrip(width: range.count, color: color(zone), lit: zone == 2)
                    Number(text: "\(range.lowerBound)–\(range.upperBound)", size: 15, color: zone == 2 ? FlasColor.ice : FlasColor.white)
                        .frame(width: 70, alignment: .trailing)
                }
            }
            Text(methodLine)
                .font(FlasFont.body(12))
                .foregroundStyle(FlasColor.dim)
                .padding(.top, 4)
        }
    }

    private func color(_ zone: Int) -> Color {
        switch zone {
        case 1: FlasColor.steel
        case 2: FlasColor.ice
        default: FlasColor.amber
        }
    }

    private var methodLine: String {
        var line = zones.method.label + " · refines as you ride"
        if zones.ceilingAdjustment != 0 { line += " (ceiling \(zones.ceilingAdjustment > 0 ? "+" : "")\(zones.ceilingAdjustment))" }
        if indicative { line += ". Indicative only: your medication changes heart rate." }
        return line
    }
}

/// One segment per two beats of the zone's width.
private struct ZoneStrip: View {
    let width: Int
    let color: Color
    let lit: Bool

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max(width / 2, 2), id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1)
                    .fill(lit ? color : color.opacity(0.45))
                    .frame(width: 4, height: 10)
            }
            Spacer(minLength: 0)
        }
    }
}
