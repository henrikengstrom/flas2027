import SwiftUI
import FlasCore

// MARK: - Intro

/// What the ramp test is, the last results, and Start, behind the safety check.
struct RampIntroView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let start: () -> Void
    @State private var showSafety = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Five minutes easy, then 15 W more every minute until you can't keep 60 rpm. Five minutes easy to finish.")
                    .font(FlasFont.body(13))
                    .foregroundStyle(FlasColor.white)
                    .fixedSize(horizontal: false, vertical: true)
                if let watts = profiles.rampStartWatts {
                    Label2(text: "STARTS AT \(watts) W · ABOUT 20–25 MIN")
                }
                Button {
                    if SafetyGate(profiles.settings.safety) == .go { start() } else { showSafety = true }
                } label: {
                    Text("Start test")
                        .font(FlasFont.number(20))
                        .frame(maxWidth: .infinity)
                }
                .tint(FlasColor.ice)
                .foregroundStyle(FlasColor.ground)
                .buttonStyle(.borderedProminent)
                TrainerLine(trainer: trainer)
                    .frame(maxWidth: .infinity)

                if !profiles.rampResults.isEmpty {
                    Label2(text: "LAST TESTS").padding(.top, 4)
                    ForEach(profiles.rampResults.suffix(3).reversed(), id: \.date) { result in
                        HStack(alignment: .firstTextBaseline) {
                            Text(result.date.formatted(.dateTime.day().month(.abbreviated)))
                                .font(FlasFont.body(12))
                                .foregroundStyle(FlasColor.dim)
                            Spacer()
                            Text("\(result.peakWatts) W · \(RampFormat.vo2(result.estimate.mlPerKgMin))")
                                .font(FlasFont.body(14))
                                .foregroundStyle(FlasColor.white)
                        }
                    }
                }
                Text("VO2 max is estimated from your peak watts with a formula from a laboratory study (Storer 1990), about ±5 ml/kg/min. The change between tests is far more precise than any single number. Test again every 6–8 weeks.")
                    .font(FlasFont.body(11))
                    .foregroundStyle(FlasColor.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Ramp test")
        .sheet(isPresented: $showSafety) {
            NavigationStack {
                SafetyFlow(profiles: profiles) {
                    showSafety = false
                    start()
                }
            }
        }
    }
}

enum RampFormat {
    static func vo2(_ value: Double) -> String { String(format: "%.1f", value) }
}

// MARK: - Safety check

/// The questions, then the advice if an answer calls for it. Ends in `proceed`
/// or in the rider going back; never locks.
struct SafetyFlow: View {
    @Bindable var profiles: ProfileStore
    let proceed: () -> Void
    @State private var answers: SafetyAnswers?

    var body: some View {
        if let answers, answers.needsClearance, !answers.cleared {
            SafetyAdviceView {
                var cleared = answers
                cleared.cleared = true
                profiles.saveSafety(cleared)
                proceed()
            }
        } else {
            SafetyQuestionsView(initial: profiles.settings.safety, medicationDefault: profiles.profile?.onHRMedication ?? false,
                                buttonTitle: "Continue") { new in
                profiles.saveSafety(new)
                if SafetyGate(new) == .go { proceed() } else { answers = new }
            }
        }
    }
}

/// Three yes/no questions. Used before the first test and from Settings.
struct SafetyQuestionsView: View {
    let initial: SafetyAnswers?
    let medicationDefault: Bool
    var buttonTitle = "Save"
    /// From Settings: go back once saved.
    var dismissOnSave = false
    let save: (SafetyAnswers) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var heart = false
    @State private var symptoms = false
    @State private var medication = false
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                toggle("Diagnosed heart, metabolic or kidney disease", isOn: $heart)
                toggle("Chest pain, fainting or unusual breathlessness when exercising", isOn: $symptoms)
                toggle("Medication that lowers heart rate, such as beta-blockers", isOn: $medication)
            } header: {
                Text("A ramp test is a maximal effort. Any of these?")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
                    .textCase(nil)
            }
            Section {
                Button {
                    // A changed answer needs a new "cleared"; an unchanged one keeps it.
                    let unchanged = initial?.heartCondition == heart && initial?.symptoms == symptoms
                    save(SafetyAnswers(heartCondition: heart, symptoms: symptoms, medication: medication,
                                       cleared: unchanged && (initial?.cleared ?? false), answeredAt: .now))
                    if dismissOnSave { dismiss() }
                } label: {
                    Text(buttonTitle)
                        .font(FlasFont.body(16))
                        .frame(maxWidth: .infinity)
                }
                .listRowBackground(RoundedRectangle(cornerRadius: 12).fill(FlasColor.ice))
                .foregroundStyle(FlasColor.ground)
            } footer: {
                Text("Flås never locks you out. It asks once and remembers. Change your answers in Settings → Health check.")
                    .font(FlasFont.body(11))
                    .foregroundStyle(FlasColor.dim)
            }
        }
        .navigationTitle("Health check")
        .onAppear {
            guard !loaded else { return }
            loaded = true
            heart = initial?.heartCondition ?? false
            symptoms = initial?.symptoms ?? false
            // The profile holds the medication answer; Your numbers edits it too.
            medication = medicationDefault
        }
    }

    private func toggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(FlasFont.body(14))
                .fixedSize(horizontal: false, vertical: true)
        }
        .flasRow()
    }
}

/// Why a doctor first. The rider decides.
struct SafetyAdviceView: View {
    let cleared: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "heart.text.square")
                    .font(.system(size: 26))
                    .foregroundStyle(FlasColor.amber)
                Text("See your doctor first")
                    .font(FlasFont.body(17))
                    .foregroundStyle(FlasColor.white)
                Text("Exercise guidelines advise medical clearance before a maximal effort for anyone with these conditions or symptoms. Hard efforts are where hidden heart problems show up.")
                    .font(FlasFont.body(13))
                    .foregroundStyle(FlasColor.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Stop at once if you feel chest pain, dizziness or unusual breathlessness.")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: cleared) {
                    Text("I've been cleared")
                        .font(FlasFont.body(15))
                        .frame(maxWidth: .infinity)
                }
                .tint(FlasColor.ice)
                .foregroundStyle(FlasColor.ground)
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
                Button("Not now") { dismiss() }
                    .font(FlasFont.body(14))
                    .foregroundStyle(FlasColor.dim)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Before you test")
    }
}

// MARK: - The test

/// The live test, from the engine.
struct RampView: View {
    let engine: RampEngine

    var body: some View {
        ZStack {
            if let snapshot = engine.snapshot {
                RampScreen(snapshot: snapshot) { seen in engine.stop(seen: seen) }
            } else {
                VStack(spacing: 6) {
                    ProgressView()
                    Label2(text: engine.trainer.state.label)
                }
            }
            if let message = engine.errorMessage {
                ErrorBanner(message: message) { engine.errorMessage = nil }
            }
        }
    }
}

/// One second of the test: the phase, the target, cadence and heart rate.
struct RampScreen: View {
    let snapshot: RampSnapshot
    /// Called with the phase the rider was looking at.
    let stop: (RampPhase) -> Void
    @State private var confirmStop = false
    @State private var confirmPhase: RampPhase?

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Label2(text: phaseLine, color: phaseColor)
                Spacer()
                if let peak = snapshot.peakWatts, snapshot.phase != .warmUp {
                    Label2(text: "PEAK \(peak) W")
                }
            }
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Number(text: "\(snapshot.targetWatts)", size: 54, color: snapshot.phase == .ramp ? FlasColor.ice : FlasColor.white)
                Label2(text: "W")
            }
            .frame(maxWidth: .infinity)
            HStack {
                metric(snapshot.cadence.map { Format.whole($0) } ?? "–", "RPM", color: cadenceColor)
                Spacer()
                metric(snapshot.heartRate.map { Format.whole($0) } ?? "–", "BPM", color: FlasColor.white)
            }
            .padding(.horizontal, 8)
            Text(hint)
                .font(FlasFont.body(12))
                .foregroundStyle(snapshot.lowCadenceSeconds > 0 ? FlasColor.amber : FlasColor.dim)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Button(buttonTitle) {
                if snapshot.phase == .ramp {
                    stop(.ramp)
                } else {
                    confirmPhase = snapshot.phase
                    confirmStop = true
                }
            }
            .font(FlasFont.body(15))
            .tint(snapshot.phase == .ramp ? FlasColor.red : FlasColor.panel)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 4)
        .confirmationDialog(confirmTitle, isPresented: $confirmStop) {
            Button(confirmPhase == .warmUp ? "End without testing" : "Finish", role: .destructive) {
                if let confirmPhase { stop(confirmPhase) }
            }
            Button("Keep riding", role: .cancel) {}
        }
        // The question was about the phase that just ended.
        .onChange(of: snapshot.phase) { confirmStop = false }
    }

    private var phaseLine: String {
        switch snapshot.phase {
        case .warmUp: "WARM-UP \(Format.shortClock(snapshot.phaseSecondsLeft ?? 0))"
        case .ramp: "RAMP \(Format.shortClock(snapshot.rampSeconds ?? 0))"
        case .coolDown: "COOL-DOWN \(Format.shortClock(snapshot.phaseSecondsLeft ?? 0))"
        case .finished: "DONE"
        }
    }

    private var phaseColor: Color { snapshot.phase == .ramp ? FlasColor.ice : FlasColor.dim }

    private var cadenceColor: Color {
        guard snapshot.phase == .ramp, let cadence = snapshot.cadence else { return FlasColor.white }
        return cadence < RampProtocol.lowCadence ? FlasColor.amber : FlasColor.white
    }

    private var hint: String {
        switch snapshot.phase {
        case .warmUp: "Easy spin. The ramp starts after."
        case .ramp where snapshot.lowCadenceSeconds > 0:
            "Under 60 rpm · ends in \(RampProtocol.lowCadenceSeconds - snapshot.lowCadenceSeconds)"
        case .ramp: "+1 W every 4 s. Keep going as long as you can."
        case .coolDown: "Easy spin. Well done."
        case .finished: ""
        }
    }

    private var buttonTitle: String {
        switch snapshot.phase {
        case .warmUp: "End"
        case .ramp: "Stop test"
        case .coolDown, .finished: "Finish"
        }
    }

    private var confirmTitle: String {
        confirmPhase == .warmUp ? "End before the ramp? There'll be no result." : "Skip the rest of the cool-down?"
    }

    private func metric(_ value: String, _ unit: String, color: Color) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 3) {
            Number(text: value, size: 24, color: color)
            Label2(text: unit)
        }
    }
}

// MARK: - Result

struct RampResultView: View {
    let outcome: RampOutcome
    @Bindable var profiles: ProfileStore
    var savedToHealth = false
    let done: () -> Void
    @State private var maxHRTaken = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                switch outcome {
                case .measured(let result): measured(result)
                case .tooShort:
                    Text("No result")
                        .font(FlasFont.body(17))
                        .foregroundStyle(FlasColor.white)
                    Text("The ramp needs at least a minute to measure anything.")
                        .font(FlasFont.body(13))
                        .foregroundStyle(FlasColor.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 6)
        }
        .navigationTitle("Ramp test")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: done) {
                    Image(systemName: "checkmark")
                        .fontWeight(.bold)
                        .foregroundStyle(FlasColor.ground)
                }
                .tint(FlasColor.ice)
                .accessibilityLabel("Done")
            }
        }
    }

    @ViewBuilder private func measured(_ result: RampResult) -> some View {
        let medicated = profiles.profile?.onHRMedication ?? false
        Label2(text: "CYCLING VO2 MAX · ESTIMATE")
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            Number(text: RampFormat.vo2(result.estimate.mlPerKgMin), size: 44, color: FlasColor.ice)
            VStack(alignment: .leading, spacing: 0) {
                Label2(text: "± \(RampFormat.vo2(result.estimate.rangeMlPerKgMin))")
                Label2(text: "ML/KG/MIN")
            }
        }
        VStack(spacing: 5) {
            row("PEAK", "\(result.peakWatts) W")
            row("W/KG", String(format: "%.2f", result.wattsPerKg))
            row("ABSOLUTE", String(format: "%.2f L/min", result.estimate.litresPerMin))
            row("RAMP", Format.shortClock(result.rampSeconds))
            if !medicated, let hr = result.maxHR { row("MAX HR", "\(hr) bpm") }
            if let previous = previousResult(before: result) {
                let change = result.peakWatts - previous.peakWatts
                row("LAST TEST", "\(previous.peakWatts) W · \(Format.signed(change)) W")
            }
        }
        .padding(.top, 2)
        if !result.estimate.crossCheckAgrees {
            note("A second formula (FRIEND) differs by more than 10%. Treat this one as rough.", color: FlasColor.amber)
        }
        if result.estimate.outsideFormulaAges {
            note("Your age is outside the 20–70 the formula was built on.", color: FlasColor.amber)
        }
        if medicated {
            note("Heart-rate medication lowers max heart rate, so this test's heart rate isn't used. Peak watts and VO2 max still count.")
        } else if let hr = result.maxHR, hr > (profiles.profile?.maxHR ?? 0), !maxHRTaken {
            Button {
                profiles.profile?.maxHR = hr
                maxHRTaken = true
            } label: {
                Text("Use \(hr) as your max HR")
                    .font(FlasFont.body(14))
                    .frame(maxWidth: .infinity)
            }
            .tint(FlasColor.panel)
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        note("From peak power with Storer 1990's formula. Separate from Apple's Cardio Fitness, which comes from walks and runs."
             + (savedToHealth ? " Saved to Health." : ""))
    }

    private func previousResult(before result: RampResult) -> RampResult? {
        profiles.rampResults.last { $0.date < result.date }
    }

    private func note(_ text: String, color: Color = FlasColor.dim) -> some View {
        Text(text)
            .font(FlasFont.body(11))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Label2(text: label)
            Spacer()
            Text(value)
                .font(FlasFont.body(15))
                .foregroundStyle(FlasColor.white)
        }
    }
}
