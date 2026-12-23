import SwiftUI
import FlasCore

/// Every workout as a card, like Apple's Workout app. Tap a card to start it
/// the way it ran last time; ⋯ opens its options. The ramp test opens its
/// page first: a test to exhaustion doesn't start on one tap.
struct HomeView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let startZone2: (SessionPlan) -> Void
    var startRamp: () -> Void = {}
    var startWorkout: (IntervalWorkout, Int, Bool) -> Void = { _, _, _ in }

    /// A Sprints tap the trainer can't serve: the workout page explains why.
    @State private var pushed: IntervalWorkout?
    /// An interval tap waiting for the safety questions.
    @State private var awaitingSafety: IntervalWorkout?
    @State private var showSafety = false

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                TrainerLine(trainer: trainer)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                WorkoutCard(title: "Zone 2", main: "\(profiles.settings.durationMinutes) min",
                            detail: zone2Detail,
                            accessibility: "Start Zone 2, \(profiles.settings.durationMinutes) minutes",
                            action: { startZone2(profiles.plan) }) {
                    Zone2OptionsView(profiles: profiles)
                }

                ForEach(IntervalWorkout.allCases, id: \.self) { workout in
                    WorkoutCard(title: workout.shortName, main: mainLine(workout), detail: lastDone(workout),
                                accessibility: "Start \(workout.name)",
                                action: { tap(workout) }) {
                        WorkoutDetailView(workout: workout, profiles: profiles, trainer: trainer, start: startWorkout)
                    }
                }

                Label2(text: "TEST")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
                    .padding(.top, 6)

                NavigationLink {
                    RampIntroView(profiles: profiles, trainer: trainer, start: startRamp)
                } label: {
                    CardFace(title: "Ramp test", main: rampMain, detail: rampDetail, showsOptions: false)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ramp test")
            }
        }
        .navigationTitle("Flås")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { HistoryView() } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(FlasColor.white)
                }
                .tint(FlasColor.panel)
                .accessibilityLabel("History")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView(profiles: profiles, trainer: trainer)
                } label: {
                    Image(systemName: "gearshape")
                        .foregroundStyle(FlasColor.white)
                }
                .tint(FlasColor.panel)
                .accessibilityLabel("Settings")
            }
        }
        .navigationDestination(item: $pushed) { workout in
            WorkoutDetailView(workout: workout, profiles: profiles, trainer: trainer, start: startWorkout)
        }
        .sheet(isPresented: $showSafety, onDismiss: { awaitingSafety = nil }) {
            NavigationStack {
                SafetyFlow(profiles: profiles) {
                    showSafety = false
                    if let workout = awaitingSafety { start(workout) }
                }
            }
        }
        .onAppear { trainer.start() }
    }

    // MARK: - Starting

    private func tap(_ workout: IntervalWorkout) {
        if workout == .rehit, !trainer.sprintSupport.canSprint {
            pushed = workout
        } else if SafetyGate(profiles.settings.safety) == .go {
            start(workout)
        } else {
            awaitingSafety = workout
            showSafety = true
        }
    }

    private func start(_ workout: IntervalWorkout) {
        startWorkout(workout, profiles.progress(for: workout)?.level ?? 1, false)
    }

    // MARK: - Card text

    /// "Heart rate · High · 138 bpm".
    private var zone2Detail: String {
        let hold = profiles.settings.holdWatts ? "Watts" : "Heart rate"
        let position = profiles.settings.position
        guard let zones = profiles.zones else { return "\(hold) · \(position.label)" }
        return "\(hold) · \(position.label) · \(zones.target(position: position.fraction)) bpm"
    }

    private func mainLine(_ workout: IntervalWorkout) -> String {
        guard let anchor = profiles.intervalAnchor, let progress = profiles.progress(for: workout) else {
            return workout.line
        }
        return workout.mainSet(level: progress.level, anchor: anchor.watts, offset: progress.offset, easy: false)
    }

    private func lastDone(_ workout: IntervalWorkout) -> String? {
        profiles.lastInterval(workout).map { $0.date.formatted(.relative(presentation: .named)) }
    }

    private var rampMain: String {
        guard let last = profiles.rampResults.last else { return "Find your VO2 max" }
        return "VO2 max \(RampFormat.vo2(last.estimate.mlPerKgMin))"
    }

    private var rampDetail: String? {
        profiles.rampResults.last.map { $0.date.formatted(.relative(presentation: .named)) }
    }
}

/// A workout card: tap to start, ⋯ for its options. Two separate tap targets.
struct WorkoutCard<Options: View>: View {
    let title: String
    let main: String
    let detail: String?
    let accessibility: String
    let action: () -> Void
    @ViewBuilder var options: () -> Options

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: action) {
                CardFace(title: title, main: main, detail: detail, showsOptions: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibility)

            // A generous target: a near miss opens the options, never starts a ride.
            NavigationLink(destination: options) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(FlasColor.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FlasColor.ground.opacity(0.55)))
                    .padding(10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-4)
            .accessibilityLabel("\(title) options")
        }
    }
}

/// The look of a card, shared by workout cards and the ramp test.
struct CardFace: View {
    let title: String
    let main: String
    let detail: String?
    let showsOptions: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(FlasFont.number(20))
                .foregroundStyle(FlasColor.white)
                .lineLimit(1)
                .padding(.trailing, showsOptions ? 36 : 0)
            Text(main)
                .font(FlasFont.body(14))
                .foregroundStyle(FlasColor.ice)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Label2(text: detail)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 18).fill(FlasColor.panel))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// Zone 2's options: how long, how to hold, and where in the zone.
struct Zone2OptionsView: View {
    @Bindable var profiles: ProfileStore

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                OptionRow(label: "DURATION", value: "\(profiles.settings.durationMinutes) min") {
                    NumberEditor(title: "Duration", unit: "minutes", value: minutes, range: 30...180, step: 5)
                }
                OptionRow(label: "HOLD", value: profiles.settings.holdWatts ? "Watts" : "Heart rate") {
                    OptionList(title: "Hold", options: [
                        (false, "Heart rate", "Flås changes the watts to keep your heart in Zone 2."),
                        (true, "Watts", "Flås keeps the watts steady and only shows your heart rate. For heart-rate medication, or a fixed-power ride."),
                    ], selection: $profiles.settings.holdWatts)
                }
                OptionRow(label: "ZONE 2", value: positionText(profiles.settings.position)) {
                    OptionList(title: "Zone 2", options: ZonePosition.allCases.map { ($0, positionText($0), $0.purpose) },
                               selection: $profiles.settings.position, footer: ZonePosition.footer)
                }
            }
        }
        .navigationTitle("Zone 2")
    }

    private var minutes: Binding<Double> {
        Binding(get: { Double(profiles.settings.durationMinutes) },
                set: { profiles.settings.durationMinutes = Int($0.rounded()) })
    }

    /// "High · 138 bpm": where in Zone 2, and the heart rate that means.
    private func positionText(_ position: ZonePosition) -> String {
        guard let zones = profiles.zones else { return position.label }
        return "\(position.label) · \(zones.target(position: position.fraction)) bpm"
    }
}
