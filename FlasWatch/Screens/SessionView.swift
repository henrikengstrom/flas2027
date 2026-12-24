import SwiftUI
import FlasCore

/// During a ride: Control to the left, the metric pages stacked vertically
/// and turned with the crown, as in the Workout app. Wrist down, the
/// always-on view keeps heart rate, the arc and elapsed time.
struct SessionView: View {
    let engine: SessionEngine
    let autoCycle: Bool
    @State private var page = 1
    /// Page dots for the first seconds of a ride, so the rider learns Control is to the left.
    @State private var showDots = true
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    var body: some View {
        if let snapshot = engine.snapshot {
            // The pages stay alive under the always-on view, so lowering the wrist
            // keeps the page, the End confirmation and the talk-test question.
            ZStack {
                TabView(selection: $page) {
                    NavigationStack { ControlScreen(engine: engine, snapshot: snapshot) }.tag(0)
                    NavigationStack {
                        MetricPages(snapshot: snapshot, history: engine.burnHistory, previousZone2Power: engine.previousZone2Power, liveSince: engine.snapshotDate, autoCycle: autoCycle)
                    }
                    .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: showDots ? .always : .never))
                .opacity(luminanceReduced ? 0 : 1)
                .task {
                    try? await Task.sleep(for: .seconds(5))
                    withAnimation { showDots = false }
                }
                .sheet(isPresented: Binding(get: { engine.pendingTalkTest != nil }, set: { if !$0 { engine.pendingTalkTest = nil } })) {
                    TalkTestSheet { passed in engine.answerTalkTest(passed: passed) }
                }
                if luminanceReduced {
                    AlwaysOnView(snapshot: snapshot)
                } else if let message = engine.errorMessage {
                    ErrorBanner(message: message) { engine.errorMessage = nil }
                }
            }
            .environment(\.ridePaused, engine.isPaused)
        } else {
            VStack(spacing: 6) {
                ProgressView()
                Label2(text: engine.trainer.state.label)
            }
        }
    }
}

struct MetricPages: View {
    let snapshot: SessionSnapshot
    let history: [Double]
    var previousZone2Power: Double?
    var liveSince: Date?
    var autoCycle = false
    @State private var page = 0

    var body: some View {
        TabView(selection: $page) {
            ZoneScreen(snapshot: snapshot).tag(0)
            OverviewScreen(snapshot: snapshot, liveSince: liveSince).tag(1)
            BurnScreen(snapshot: snapshot, history: history).tag(2)
            EngineScreen(snapshot: snapshot, previousZone2Power: previousZone2Power).tag(3)
        }
        .tabViewStyle(.verticalPage)
        .task(id: autoCycle) {
            // Optional: advance a page every 10 s. Off by default, because the
            // thing you glanced for may have just left.
            guard autoCycle else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                withAnimation { page = (page + 1) % 4 }
            }
        }
    }
}

/// "Can you talk in full sentences?" at the end of each warm-up step.
struct TalkTestSheet: View {
    let answer: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 10) {
            Text("Can you talk in full sentences?")
                .font(FlasFont.body(15))
                .multilineTextAlignment(.center)
            HStack {
                Button("Yes") { answer(true); dismiss() }.tint(FlasColor.ice)
                Button("No") { answer(false); dismiss() }.tint(FlasColor.amber)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(30))
            dismiss()
        }
    }
}

/// A problem the rider should know about (red, like a guard). Tap to
/// dismiss; it goes by itself after 8 s so it never sits on the numbers.
struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        VStack {
            Spacer()
            Button(action: dismiss) {
                HStack(alignment: .top, spacing: 6) {
                    Text(message)
                        .font(FlasFont.body(12))
                        .foregroundStyle(FlasColor.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(FlasColor.white.opacity(0.8))
                        .padding(.top, 2)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(FlasColor.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
        .task(id: message) {
            // Cancelled when a newer message takes over: leave that one up.
            guard (try? await Task.sleep(for: .seconds(8))) != nil else { return }
            withAnimation { dismiss() }
        }
    }
}
