import SwiftUI
import FlasCore

/// Swipe right from any screen. Pause, End, hold heart rate or watts, and
/// the target: the crown nudges it one beat, or 5 W in hold-watts mode.
struct ControlScreen: View {
    let engine: SessionEngine
    let snapshot: SessionSnapshot
    @State private var confirmEnd = false
    @State private var crown = 0.0

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Button(engine.isPaused ? "Resume" : "Pause") {
                        engine.isPaused ? engine.resume() : engine.pause()
                    }
                    .tint(FlasColor.ice)
                    Button("End") { confirmEnd = true }
                        .tint(FlasColor.red)
                }

                Button {
                    engine.setMode(snapshot.mode.isPower ? .heartRate : .power(nil))
                } label: {
                    VStack(spacing: 0) {
                        Text(snapshot.mode.isPower ? "Holding watts" : "Holding heart rate").font(FlasFont.body(14))
                        Label2(text: snapshot.mode.isPower ? "TAP TO HOLD HR" : "TAP TO HOLD WATTS", size: 8)
                    }
                }

                HStack {
                    Button { engine.nudge(steps: -1) } label: { Image(systemName: "minus") }
                        .frame(width: 44)
                    VStack(spacing: 0) {
                        Number(text: targetText, size: 30, color: FlasColor.ice)
                        Label2(text: snapshot.mode.isPower ? "TARGET W" : "TARGET BPM")
                    }
                    .frame(maxWidth: .infinity)
                    Button { engine.nudge(steps: 1) } label: { Image(systemName: "plus") }
                        .frame(width: 44)
                }
                .focusable()
                .digitalCrownRotation($crown, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true)
                .onChange(of: crown) { old, new in
                    let steps = Int(new.rounded()) - Int(old.rounded())
                    if steps != 0 { engine.nudge(steps: steps) }
                }

                TrainerLine(trainer: engine.trainer)
            }
            .padding(.horizontal, 4)
        }
        .flasHeader { Chip(text: "CONTROL", color: FlasColor.white, outline: Color(hex: 0x2A405A)) }
        .confirmationDialog("End the ride?", isPresented: $confirmEnd) {
            Button("End ride", role: .destructive) { Task { await engine.end() } }
            Button("Keep riding", role: .cancel) {}
        }
    }

    private var targetText: String {
        if case .power(let watts) = snapshot.mode { return watts.map(Format.whole) ?? "\(snapshot.targetWatts)" }
        return "\(snapshot.targetHR)"
    }
}
