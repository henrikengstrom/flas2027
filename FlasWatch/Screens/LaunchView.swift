import SwiftUI
import FlasCore

/// The wordmark and the icon's two light streaks while the trainer is found.
struct LaunchView: View {
    let trainer: any TrainerLink

    var body: some View {
        ZStack {
            Canvas { context, size in
                let sx = size.width / 208, sy = size.height / 248
                for (from, control, to, opacity) in [
                    (CGPoint(x: -10, y: 214), CGPoint(x: 100, y: 196), CGPoint(x: 220, y: 160), 0.35),
                    (CGPoint(x: -10, y: 236), CGPoint(x: 110, y: 222), CGPoint(x: 220, y: 200), 0.2),
                ] {
                    var path = Path()
                    path.move(to: CGPoint(x: from.x * sx, y: from.y * sy))
                    path.addQuadCurve(to: CGPoint(x: to.x * sx, y: to.y * sy), control: CGPoint(x: control.x * sx, y: control.y * sy))
                    context.stroke(path, with: .color(FlasColor.iceGlow.opacity(opacity)), lineWidth: 1)
                }
            }
            .ignoresSafeArea()
            VStack(spacing: 14) {
                Image("Wordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 150)
                    .accessibilityLabel("Flås")
                Label2(text: status)
            }
        }
    }

    private var status: String {
        switch trainer.state {
        case .controlling, .connected: (trainer.deviceName ?? "Trainer").uppercased() + " READY"
        case .poweredOff: "BLUETOOTH IS OFF"
        case .unauthorized: "ALLOW BLUETOOTH IN SETTINGS"
        case .scanning: "NO TRAINER YET"
        default: "FINDING YOUR TRAINER"
        }
    }
}
