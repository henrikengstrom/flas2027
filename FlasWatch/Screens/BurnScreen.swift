import SwiftUI
import FlasCore

/// Burned so far, the rate now, the hour pace, and where the session lands if
/// the trend holds. White is measured, ice is projected.
struct BurnScreen: View {
    let snapshot: SessionSnapshot
    /// Total kcal at the end of each minute so far.
    let history: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScreenHeader { Chip(text: "BURN", color: FlasColor.white, outline: Color(hex: 0x2A405A)) }
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Number(text: Format.whole(snapshot.totalKcal), size: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Label2(text: "KCAL TOTAL")
                    Label2(text: "\(Format.whole(snapshot.activeKcal)) ACTIVE")
                }
            }
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    Number(text: Format.whole(snapshot.ratePerHour), size: 20, color: FlasColor.ice)
                    Label2(text: "KCAL/H NOW")
                }
                VStack(alignment: .leading, spacing: 0) {
                    Number(text: Format.whole(snapshot.hourPace), size: 20)
                    Label2(text: "HOUR PACE")
                }
            }
            BurnChart(snapshot: snapshot, history: history)
                .frame(height: 50)
            HStack(alignment: .firstTextBaseline) {
                Label2(text: "FINISH \(Format.clock(snapshot.duration))")
                Spacer()
                Text("≈ \(Format.whole(snapshot.finishKcal))")
                    .font(FlasFont.number(17))
                    .foregroundStyle(FlasColor.ice)
                Text("± \(Format.whole((snapshot.finishBand / 5).rounded() * 5))")
                    .font(FlasFont.body(11))
                    .foregroundStyle(FlasColor.dim)
            }
        }
        .padding(.horizontal, 6)
    }
}

/// Measured cumulative burn (white line) and the projection to the finish
/// (dashed ice) inside its cone.
struct BurnChart: View {
    let snapshot: SessionSnapshot
    let history: [Double]

    var body: some View {
        Canvas { context, size in
            let top = max(snapshot.finishKcal + snapshot.finishBand, snapshot.totalKcal, 1)
            func point(_ t: Double, _ kcal: Double) -> CGPoint {
                CGPoint(x: 4 + (size.width - 8) * t / max(snapshot.duration, 1),
                        y: size.height - 4 - (size.height - 8) * kcal / top)
            }
            var axis = Path()
            axis.move(to: CGPoint(x: 4, y: size.height - 4))
            axis.addLine(to: CGPoint(x: size.width - 4, y: size.height - 4))
            context.stroke(axis, with: .color(FlasColor.line), lineWidth: 1)

            let now = point(snapshot.elapsed, snapshot.totalKcal)
            let finish = point(snapshot.duration, snapshot.finishKcal)
            var cone = Path()
            cone.move(to: now)
            cone.addLine(to: point(snapshot.duration, snapshot.finishKcal + snapshot.finishBand))
            cone.addLine(to: point(snapshot.duration, snapshot.finishKcal - snapshot.finishBand))
            cone.closeSubpath()
            context.fill(cone, with: .color(FlasColor.ice.opacity(0.22)))

            var projected = Path()
            projected.move(to: now)
            projected.addLine(to: finish)
            context.stroke(projected, with: .color(FlasColor.ice), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))

            var measured = Path()
            measured.move(to: point(0, 0))
            for (minute, kcal) in history.enumerated() where Double(minute) * 60 < snapshot.elapsed {
                measured.addLine(to: point(Double(minute) * 60, kcal))
            }
            measured.addLine(to: now)
            context.stroke(measured, with: .color(FlasColor.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

            for (dot, color) in [(now, FlasColor.white), (finish, FlasColor.ice)] {
                let rect = CGRect(x: dot.x - 4, y: dot.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: rect), with: .color(color))
                context.stroke(Path(ellipseIn: rect), with: .color(FlasColor.ground), lineWidth: 2)
            }
        }
        .accessibilityHidden(true)
    }
}
