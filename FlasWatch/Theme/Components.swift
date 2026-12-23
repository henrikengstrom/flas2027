import SwiftUI
import FlasCore

extension ZoneState {
    var color: Color {
        switch self {
        case .below: FlasColor.steel
        case .inZone: FlasColor.ice
        case .above: FlasColor.amber
        }
    }
}

extension EnvironmentValues {
    /// The ride is paused: pages say so and dim the hero number.
    @Entry var ridePaused = false
}

enum Format {
    /// Minutes without a leading zero: 0:40, 12:30.
    static func shortClock(_ seconds: Double) -> String {
        let total = max(Int(seconds), 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Ride time in total minutes, as the drawings show it: 38:12, 60:00, 95:30.
    static func clock(_ seconds: Double) -> String {
        let total = max(Int(seconds), 0)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// 38:12.46
    static func clockHundredths(_ seconds: Double) -> String {
        let hundredths = Int((max(seconds, 0) * 100).rounded(.down)) % 100
        return clock(seconds) + String(format: ".%02d", hundredths)
    }

    static func whole(_ value: Double) -> String { "\(Int(value.rounded()))" }

    static func signed(_ change: Int) -> String {
        change > 0 ? "▲\(change)" : change < 0 ? "▼\(-change)" : ""
    }
}

/// Outlined chip in the screen header: Z2 HOLD, EASING, BURN …
struct Chip: View {
    let text: String
    var color: Color = FlasColor.white
    var outline: Color? = nil

    var body: some View {
        Text(text)
            .font(FlasFont.label(11))
            .tracking(0.8)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(outline ?? color.opacity(0.5), lineWidth: 1))
    }
}

extension View {
    /// The screen's chip sits top-left, on the same line as the system clock.
    func flasHeader<Chip: View>(@ViewBuilder _ chip: () -> Chip) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarLeading) { chip() }
        }
    }
}

/// Panel tile with a hairline edge, radius 14.
struct Tile<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 1) { content }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(FlasColor.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(FlasColor.line, lineWidth: 1))
    }
}

struct Label2: View {
    let text: String
    var color: Color = FlasColor.dim
    var size: CGFloat = 11
    /// Labels are capitals; pass false to keep units such as "g" as written.
    var uppercase = true

    var body: some View {
        Text(uppercase ? text.uppercased() : text)
            .font(FlasFont.label(size))
            .tracking(size * 0.08)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// A number that moves: Exo 2 Extra Bold Italic.
struct Number: View {
    let text: String
    var size: CGFloat
    var color: Color = FlasColor.white

    var body: some View {
        Text(text)
            .font(FlasFont.number(size))
            .foregroundStyle(color)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// The icon's gauge, live: 240° of 8° segments with 2° gaps. Zone 2 is the
/// ice band, the needle is heart rate.
struct GaugeArc: View {
    let heartRate: Double?
    let zones: ZoneTable
    let state: ZoneState?
    var dimmed = false

    /// Segments 0–9 below Zone 2, 10–15 Zone 2, 16–23 above.
    private static let segments = 24
    private static let zoneStart = 10
    private static let zoneEnd = 16

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 208
            let center = CGPoint(x: 104 * scale, y: 100 * scale)
            let radius = 82 * scale
            for index in 0..<Self.segments {
                let start = 150 + Double(index) * 10
                let inZone = (Self.zoneStart..<Self.zoneEnd).contains(index)
                let above = index >= Self.zoneEnd
                let color: Color
                var width: CGFloat = 10
                switch (state, inZone, above) {
                case (.inZone?, true, _):
                    color = FlasColor.ice
                    width = 13
                case (_, true, _):
                    color = FlasColor.ice.opacity(0.35)
                case (.above?, _, true):
                    color = FlasColor.amber
                    width = 13
                case (_, _, true):
                    color = FlasColor.amber.opacity(0.22)
                case (.below?, _, _) where index >= Self.zoneStart - 3:
                    color = FlasColor.steel
                default:
                    color = FlasColor.idle
                }
                var path = Path()
                path.addArc(center: center, radius: radius, startAngle: .degrees(start), endAngle: .degrees(start + 8), clockwise: false)
                context.stroke(path, with: .color(dimmed ? color.opacity(0.5) : color), style: StrokeStyle(lineWidth: width * scale, lineCap: .butt))
            }
            if let heartRate {
                let angle = Angle.degrees(needleAngle(heartRate)).radians
                // Starts outside the hero number's box so the two never touch.
                let inner = CGPoint(x: center.x + 70 * scale * cos(angle), y: center.y + 70 * scale * sin(angle))
                let outer = CGPoint(x: center.x + 94 * scale * cos(angle), y: center.y + 94 * scale * sin(angle))
                var needle = Path()
                needle.move(to: inner)
                needle.addLine(to: outer)
                context.stroke(needle, with: .color(FlasColor.white.opacity(dimmed ? 0.6 : 1)),
                               style: StrokeStyle(lineWidth: 5 * scale, lineCap: .round))
            }
        }
        .aspectRatio(208.0 / 150.0, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Piecewise: 25 bpm below the zone across the low segments, the zone
    /// across its band, 20 bpm above across the high segments.
    private func needleAngle(_ hr: Double) -> Double {
        let low = Double(zones.zone2.lowerBound)
        let high = Double(zones.zone2.upperBound + 1)
        let degrees: Double
        if hr < low {
            degrees = max(0, 100 - (low - hr) / 25 * 100)
        } else if hr < high {
            degrees = 100 + (hr - low) / (high - low) * 60
        } else {
            degrees = min(240, 160 + (hr - high) / 20 * 80)
        }
        return 150 + degrees
    }
}

/// Segment meter, left to right: never a solid bar.
struct SegmentMeter: View {
    let value: Double
    let maximum: Double
    var mark: Double? = nil
    var segments = 20
    var color: Color = FlasColor.ice

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2
            let width = (geo.size.width - gap * CGFloat(segments - 1)) / CGFloat(segments)
            HStack(spacing: gap) {
                ForEach(0..<segments, id: \.self) { index in
                    let threshold = Double(index + 1) / Double(segments) * maximum
                    let lit = value >= threshold - maximum / Double(segments) / 2
                    let isMark = mark.map { abs(threshold - $0) < maximum / Double(segments) / 2 } ?? false
                    RoundedRectangle(cornerRadius: 1)
                        .fill(lit ? color : (isMark ? FlasColor.dim : FlasColor.idle))
                        .frame(width: width)
                }
            }
        }
        .frame(height: 8)
    }
}
