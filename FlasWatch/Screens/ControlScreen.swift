import SwiftUI
import FlasCore

/// Swipe right from any screen. Pause, End, hold heart rate or watts, and
/// the target: the crown nudges it one beat, or 5 W in hold-watts mode.
struct ControlScreen: View {
    let engine: SessionEngine
    let snapshot: SessionSnapshot
    @State private var confirmEnd = false
    @State private var crown = 0.0
    /// The crown steers the target as soon as the page shows.
    @FocusState private var crownFocused: Bool

    var body: some View {
        // A ScrollView keeps the content under the header chip; the crown stays on the target.
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    if engine.isPaused {
                        Button("Resume") { engine.resume() }
                            .buttonStyle(.borderedProminent)
                            .tint(FlasColor.ice)
                            .foregroundStyle(FlasColor.ground)
                    } else {
                        Button("Pause") { engine.pause() }
                            .tint(FlasColor.ice)
                    }
                    Button("End") { confirmEnd = true }
                        .tint(FlasColor.red)
                }

                Button {
                    engine.setMode(snapshot.mode.isPower ? .heartRate : .power(nil))
                } label: {
                    VStack(spacing: 1) {
                        Text(snapshot.mode.isPower ? "Holding watts" : "Holding heart rate")
                            .font(FlasFont.body(14))
                        Label2(text: snapshot.mode.isPower ? "TAP TO HOLD HEART RATE" : "TAP TO HOLD WATTS")
                    }
                    .frame(maxWidth: .infinity)
                }

                HStack {
                    Button { engine.nudge(steps: -1) } label: { Image(systemName: "minus") }
                        .frame(width: 44)
                        .accessibilityLabel("Lower target")
                    VStack(spacing: 0) {
                        Number(text: targetText, size: 30, color: FlasColor.ice)
                        Label2(text: snapshot.mode.isPower ? "TARGET W" : "TARGET BPM")
                    }
                    .frame(maxWidth: .infinity)
                    Button { engine.nudge(steps: 1) } label: { Image(systemName: "plus") }
                        .frame(width: 44)
                        .accessibilityLabel("Raise target")
                }
                .focusable()
                .focused($crownFocused)
                .focusEffectDisabled()
                .digitalCrownRotation($crown, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true)
                .onChange(of: crown) { old, new in
                    let steps = Int(new.rounded()) - Int(old.rounded())
                    if steps != 0 { engine.nudge(steps: steps) }
                }

                TrainerLine(trainer: engine.trainer)
            }
            .padding(.horizontal, 4)
        }
        .flasHeader { Chip(text: engine.isPaused ? "PAUSED" : "CONTROL", color: FlasColor.white, outline: FlasColor.chipLine) }
        .onAppear { crownFocused = true }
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
