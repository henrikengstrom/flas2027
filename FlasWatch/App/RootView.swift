import SwiftUI
import FlasCore

/// Launch → first run (once) → Start → ride → Summary.
struct RootView: View {
    let model: AppModel
    @State private var launched = false

    var body: some View {
        Group {
            if let demo = Demo.requestedScreen {
                DemoRouter(name: demo, model: model)
            } else if !launched {
                LaunchView(trainer: model.trainer)
                    .task {
                        model.trainer.start()
                        try? await Task.sleep(for: .seconds(1.5))
                        model.engine.recoverUnfinishedRide()
                        launched = true
                        await model.autoStart()
                    }
            } else if let outcome = model.ramp.outcome {
                NavigationStack {
                    RampResultView(outcome: outcome, profiles: model.profiles, savedToHealth: model.ramp.savedToHealth) {
                        model.ramp.closeOutcome()
                    }
                }
                .overlay {
                    if let message = model.ramp.errorMessage {
                        ErrorBanner(message: message) { model.ramp.errorMessage = nil }
                    }
                }
            } else if model.ramp.stage != .idle {
                RampView(engine: model.ramp)
            } else if let summary = model.engine.summary {
                NavigationStack {
                    SummaryView(summary: summary) { model.engine.clearSummary() }
                }
                    .overlay {
                        if let message = model.engine.errorMessage {
                            ErrorBanner(message: message) { model.engine.errorMessage = nil }
                        }
                    }
            } else if model.engine.stage != .idle {
                SessionView(engine: model.engine, autoCycle: model.profiles.settings.autoCycleScreens)
            } else if !model.profiles.firstRunDone || model.profiles.profile == nil {
                NavigationStack {
                    FirstRunView(profiles: model.profiles, trainer: model.trainer, health: model.health)
                }
            } else {
                NavigationStack {
                    StartView(profiles: model.profiles, trainer: model.trainer, onStart: { plan in
                        Task { await model.engine.start(plan: plan) }
                    }, startRamp: { model.ramp.start() })
                }
                // Ask for Health here, before the first ride, so the sheet never
                // covers a ride. A no-op once the rider has answered.
                .task { try? await model.health.requestAuthorization() }
            }
        }
        .background(FlasColor.ground)
        .tint(FlasColor.ice)
    }
}

/// `-FlasDemoScreen <name>` opens one screen with the drawing's sample values.
/// `-FlasDemoScreen pushed-<name>` opens it pushed onto a root page instead,
/// to see its back button.
struct DemoRouter: View {
    let name: String
    let model: AppModel
    @State private var path: [String] = []

    var body: some View {
        if name.hasPrefix("pushed-") {
            NavigationStack(path: $path) {
                Text("Root")
                    .navigationTitle("Flås")
                    .navigationDestination(for: String.self) { screen($0) }
            }
            .onAppear { path = [String(name.dropFirst("pushed-".count))] }
        } else {
            NavigationStack { screen(name) }
        }
    }

    @ViewBuilder private func screen(_ name: String) -> some View {
        switch name {
        case "launch": LaunchView(trainer: model.trainer)
        case "zone": ZoneScreen(snapshot: Demo.snapshot())
        case "drifting": ZoneScreen(snapshot: Demo.snapshot(drifting: true))
        case "overview": OverviewScreen(snapshot: Demo.snapshot())
        case "burn": BurnScreen(snapshot: Demo.snapshot(), history: Demo.burnHistory)
        case "engine": EngineScreen(snapshot: Demo.snapshot(), previousZone2Power: 172)
        case "control": ControlScreen(engine: model.engine, snapshot: Demo.snapshot())
        case "aod": AlwaysOnView(snapshot: Demo.snapshot())
        case "summary": SummaryView(summary: Demo.summary) {}
        case "zones": ZonesView(zones: Demo.zones, indicative: false)
        case "history": HistoryView(demoTrend: Demo.trend)
        case "firstrun": FirstRunView(profiles: model.profiles, trainer: model.trainer, health: nil)
        case "start": StartView(profiles: model.profiles, trainer: model.trainer) { _ in }
        case "rampintro": RampIntroView(profiles: model.profiles, trainer: model.trainer) {}
        case "safety": SafetyQuestionsView(initial: nil, medicationDefault: false, buttonTitle: "Continue") { _ in }
        case "advice": SafetyAdviceView {}
        case "ramp": RampScreen(snapshot: Demo.rampSnapshot(.ramp)) { _ in }
        case "rampwarmup": RampScreen(snapshot: Demo.rampSnapshot(.warmUp)) { _ in }
        case "rampresult": RampResultView(outcome: .measured(Demo.rampResult), profiles: model.profiles) {}
        case "talk": TalkTestSheet { _ in }
        case "weight": DemoMeasure(title: "Weight", measure: .weight, value: 85, range: 35...200, profiles: model.profiles)
        case "ftp": DemoFTP()
        case "zone2": DemoZone2()
        case "position": DemoPosition()
        case "height": DemoMeasure(title: "Height", measure: .height, value: 182, range: 130...215, profiles: model.profiles)
        default: Text("Unknown demo screen \(name)")
        }
    }
}
