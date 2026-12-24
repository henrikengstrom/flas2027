import SwiftUI
import FlasCore

/// Launch → first run (once) → Start → ride → Summary.
struct RootView: View {
    let model: AppModel
    @State private var launched = false
    /// A start waiting for the rider to choose a trainer.
    @State private var pendingStart: (() -> Void)?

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
            } else if let record = model.intervals.summary {
                NavigationStack {
                    IntervalSummaryView(record: record, nextTargetWatts: model.intervals.nextTargetWatts) {
                        model.intervals.closeSummary()
                    }
                }
                .overlay {
                    if let message = model.intervals.errorMessage {
                        ErrorBanner(message: message) { model.intervals.errorMessage = nil }
                    }
                }
            } else if model.intervals.stage == .rating {
                EffortPickerView { model.intervals.rate($0) }
            } else if model.intervals.stage != .idle {
                IntervalView(engine: model.intervals)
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
            } else if let start = pendingStart {
                NavigationStack {
                    TrainerPicker(trainer: model.trainer) {
                        pendingStart = nil
                        start()
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel", systemImage: "xmark") { pendingStart = nil }
                        }
                    }
                }
            } else {
                NavigationStack {
                    HomeView(profiles: model.profiles, trainer: model.trainer, startZone2: { plan in
                        withTrainer { Task { await model.engine.start(plan: plan) } }
                    }, startRamp: { withTrainer { model.ramp.start() } }, startWorkout: { workout, level, easy in
                        withTrainer { model.intervals.start(workout, level: level, easy: easy) }
                    })
                }
                // Ask for Health here, before the first ride, so the sheet never
                // covers a ride. A no-op once the rider has answered.
                .task { try? await model.health.requestAuthorization() }
            }
        }
        .background(FlasColor.ground)
        .tint(FlasColor.ice)
    }

    /// Runs `start` now, or once the rider has chosen a trainer if there is none yet.
    private func withTrainer(_ start: @escaping () -> Void) {
        if model.trainer.state == .scanning { pendingStart = start } else { start() }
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
        case "trainers":
            DeviceList(devices: ["KICKR CORE 5A2B", "Tacx Neo 2T 21034", "AVANTI 0412"].map { FoundDevice(id: UUID(), name: $0) },
                       waiting: "Looking for trainers", footer: "Turn the pedals to wake the trainer, and close other trainer apps.") { _ in }
                .navigationTitle("Trainer")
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
        case "start": HomeView(profiles: model.profiles, trainer: model.trainer) { _ in }
        case "zone2options": Zone2OptionsView(profiles: model.profiles)
        case "startend": HomeView(profiles: model.profiles, trainer: model.trainer) { _ in }.defaultScrollAnchor(.bottom)
        case "rampintro": RampIntroView(profiles: model.profiles, trainer: model.trainer) {}
        case "safety": SafetyQuestionsView(initial: nil, medicationDefault: false, buttonTitle: "Continue") { _ in }
        case "advice": SafetyAdviceView {}
        case "ramp": RampScreen(snapshot: Demo.rampSnapshot(.ramp)) { _ in }
        case "rampwarmup": RampScreen(snapshot: Demo.rampSnapshot(.warmUp)) { _ in }
        case "rampresult": RampResultView(outcome: .measured(Demo.rampResult), profiles: model.profiles) {}
        case "workout": WorkoutDetailView(workout: .fourByFour, profiles: model.profiles, trainer: model.trainer) { _, _, _ in }
        case "interval": IntervalScreen(snapshot: Demo.intervalSnapshot(.fourByFour, at: 1100), workout: .fourByFour, level: 3,
                                        sprintLoad: nil, tooEasy: false, nudge: { _ in }, end: {})
        case "interval3015": IntervalScreen(snapshot: Demo.intervalSnapshot(.thirtyFifteen, at: 1310), workout: .thirtyFifteen,
                                            level: 1, sprintLoad: nil, tooEasy: false, nudge: { _ in }, end: {})
        case "sprint": IntervalScreen(snapshot: Demo.intervalSnapshot(.rehit, level: 3, at: 186), workout: .rehit, level: 3,
                                      sprintLoad: .fraction(0.5), tooEasy: false, nudge: { _ in }, end: {})
        case "readiness": ReadinessPromptView(bpm: 152, baseline: 143, snapshot: Demo.intervalSnapshot(.fourByFour, at: 575)) { _ in }
        case "effort": EffortPickerView { _ in }
        case "intervalsummary": IntervalSummaryView(record: Demo.intervalRecord, nextTargetWatts: 250) {}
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
