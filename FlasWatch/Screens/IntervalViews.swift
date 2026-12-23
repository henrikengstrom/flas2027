import SwiftUI
import FlasCore

// MARK: - Words

/// Names and lines for each workout, from the research report's top five.
extension IntervalWorkout {
    var name: String {
        switch self {
        case .fourByFour: "4×4 Norwegian"
        case .fourByEight: "4×8 Seiler"
        case .thirtyFifteen: "30/15 Rønnestad"
        case .fiveByFiveSurge: "5×5 with surges"
        case .rehit: "REHIT sprints"
        }
    }

    var shortName: String {
        switch self {
        case .fourByFour: "4×4"
        case .fourByEight: "4×8"
        case .thirtyFifteen: "30/15"
        case .fiveByFiveSurge: "5×5 surges"
        case .rehit: "Sprints"
        }
    }

    var line: String {
        switch self {
        case .fourByFour: "Four hard 4-minute efforts."
        case .fourByEight: "Four 8-minute efforts, a little below 4×4."
        case .thirtyFifteen: "Three sets of 13 × 30 s hard, 15 s easy."
        case .fiveByFiveSurge: "Five 5-minute efforts, each with three 30 s surges."
        case .rehit: "Two all-out sprints in about ten minutes."
        }
    }

    var whoFor: String {
        switch self {
        case .fourByFour: "For everyone, and the place to start. The most studied interval workout. New riders begin at 3×3."
        case .fourByEight: "For riders who already train regularly. Longer efforts at slightly lower watts."
        case .thirtyFifteen: "For trained riders. In its trial it raised VO2 max more than 5-minute intervals."
        case .fiveByFiveSurge: "For variety. The surges add time close to your maximum."
        case .rehit: "For short days, or if you're new to hard training. Raised VO2 max about 8–13% in inactive adults."
        }
    }

    func levelName(_ level: Int) -> String {
        switch self {
        case .fourByFour: ["3×3 min", "4×3 min", "4×4 min"][min(max(level, 1), 3) - 1]
        case .rehit: ["10 s sprints", "15 s sprints", "20 s sprints"][min(max(level, 1), 3) - 1]
        default: ""
        }
    }

    /// Minutes, rounded.
    func minutes(level: Int) -> Int {
        Int((IntervalCatalog.steps(self, level: level).reduce(0) { $0 + $1.seconds } / 60).rounded())
    }

    /// "4 × 4 min at 245 W · 3 min easy".
    func mainSet(level: Int, anchor: Int, offset: Int, easy: Bool) -> String {
        let steps = IntervalCatalog.steps(self, level: level)
        func watts(_ kind: StepKind) -> Int {
            guard let percent = steps.first(where: { $0.kind == kind })?.percent else { return 0 }
            return ergWatts(percent: percent, anchor: anchor, offset: kind.isEffort ? offset : 0, easy: easy)
        }
        let work = steps.filter { $0.kind == .work }
        switch self {
        case .fourByFour, .fourByEight:
            let rest = steps.first { $0.kind == .recovery }?.seconds ?? 0
            return "\(work.count) × \(Int(work[0].seconds / 60)) min at \(watts(.work)) W · \(Int(rest / 60)) min easy"
        case .thirtyFifteen:
            let off = steps.first { $0.kind == .recovery && $0.seconds == 15 }?.percent ?? 0
            let offWatts = ergWatts(percent: off, anchor: anchor, offset: 0, easy: easy)
            return "3 × 13 × 30 s at \(watts(.work)) W, 15 s at \(offWatts) W"
        case .fiveByFiveSurge:
            return "5 × 5 min at \(watts(.work)) W, surges \(watts(.surge)) W"
        case .rehit:
            let sprint = Int(steps.first { $0.kind == .sprint }?.seconds ?? 0)
            return easy ? "2 × \(sprint) s at \(ergWatts(percent: 65, anchor: anchor, offset: 0, easy: false)) W (easy)"
                        : "2 × \(sprint) s all out"
        }
    }
}

extension AnchorSource {
    func line(watts: Int, date: Date?) -> String {
        switch self {
        case .ramp:
            let day = date.map { ", \($0.formatted(.dateTime.day().month(.abbreviated)))" } ?? ""
            return "Watts from your ramp test (\(watts) W\(day))."
        case .ftp: return "Watts from your FTP. A ramp test makes them more exact."
        case .estimate: return "Watts estimated from your weight. Do a ramp test for real targets."
        }
    }
}

// MARK: - List and workout

struct WorkoutListView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let start: (IntervalWorkout, Int, Bool) -> Void

    var body: some View {
        List {
            ForEach(IntervalWorkout.allCases, id: \.self) { workout in
                NavigationLink {
                    WorkoutDetailView(workout: workout, profiles: profiles, trainer: trainer, start: start)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.name)
                            .font(FlasFont.body(15))
                            .foregroundStyle(FlasColor.white)
                        Text(workout.line)
                            .font(FlasFont.body(12))
                            .foregroundStyle(FlasColor.dim)
                            .fixedSize(horizontal: false, vertical: true)
                        Label2(text: detail(workout))
                    }
                    .padding(.vertical, 2)
                }
                .flasRow()
            }
        }
        .navigationTitle("Workouts")
    }

    private func detail(_ workout: IntervalWorkout) -> String {
        let level = profiles.progress(for: workout)?.level ?? 1
        let minutes = "\(workout.minutes(level: level)) MIN"
        guard let last = profiles.lastInterval(workout) else { return minutes }
        return "\(minutes) · \(last.date.formatted(.relative(presentation: .named)))"
    }
}

struct WorkoutDetailView: View {
    let workout: IntervalWorkout
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let start: (IntervalWorkout, Int, Bool) -> Void
    @State private var level = 0
    @State private var easy = false
    @State private var showSafety = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let anchor = profiles.intervalAnchor, let progress = profiles.progress(for: workout) {
                    Text(workout.mainSet(level: currentLevel, anchor: anchor.watts, offset: progress.offset, easy: easy))
                        .font(FlasFont.body(15))
                        .foregroundStyle(FlasColor.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Label2(text: "ABOUT \(workout.minutes(level: currentLevel)) MIN")
                    if IntervalCatalog.levels(workout).count > 1 {
                        Picker("Level", selection: $level) {
                            ForEach(Array(IntervalCatalog.levels(workout)), id: \.self) { Text(workout.levelName($0)).tag($0) }
                        }
                        .frame(height: 50)
                    }
                    Toggle(isOn: $easy) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Easy run-through").font(FlasFont.body(14))
                            Text("Everything at 65%. Doesn't count toward progress.")
                                .font(FlasFont.body(11))
                                .foregroundStyle(FlasColor.dim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Button {
                        if easy || SafetyGate(profiles.settings.safety) == .go { go() } else { showSafety = true }
                    } label: {
                        Text("Start")
                            .font(FlasFont.number(20))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(FlasColor.ice)
                    .foregroundStyle(FlasColor.ground)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canStart)
                    if let reason = sprintBlock {
                        Text(reason)
                            .font(FlasFont.body(11))
                            .foregroundStyle(FlasColor.amber)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    TrainerLine(trainer: trainer)
                        .frame(maxWidth: .infinity)
                    Text(anchor.source.line(watts: anchor.watts, date: profiles.rampResults.last?.date))
                        .font(FlasFont.body(11))
                        .foregroundStyle(FlasColor.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(workout.whoFor)
                        .font(FlasFont.body(11))
                        .foregroundStyle(FlasColor.dim)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Set up your numbers first.")
                        .font(FlasFont.body(13))
                        .foregroundStyle(FlasColor.dim)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(workout.shortName)
        .onAppear { if level == 0 { level = profiles.progress(for: workout)?.level ?? 1 } }
        .sheet(isPresented: $showSafety) {
            NavigationStack {
                SafetyFlow(profiles: profiles) {
                    showSafety = false
                    go()
                }
            }
        }
    }

    private var currentLevel: Int { max(level, 1) }

    /// All-out sprints need a resistance or simulation mode; easy sprints run in ERG.
    private var sprintBlock: String? {
        guard workout == .rehit, !easy else { return nil }
        switch trainer.sprintSupport {
        case .unknown: return "Connect the trainer to sprint."
        case .unsupported: return "This trainer doesn't take resistance commands, so it can't hold an all-out sprint."
        default: return nil
        }
    }

    private var canStart: Bool { sprintBlock == nil }

    private func go() { start(workout, currentLevel, easy) }
}

// MARK: - Riding

struct IntervalView: View {
    let engine: IntervalEngine

    var body: some View {
        ZStack {
            if let snapshot = engine.snapshot, let workout = engine.workout {
                IntervalScreen(snapshot: snapshot, workout: workout, level: engine.level, sprintLoad: engine.sprintLoad,
                               tooEasy: engine.tooEasyVisible, covered: engine.readinessPrompt != nil,
                               nudge: { engine.nudge($0) }, end: { engine.end() })
            } else {
                VStack(spacing: 6) {
                    ProgressView()
                    Label2(text: engine.trainer.state.label)
                }
            }
            if let prompt = engine.readinessPrompt {
                ReadinessPromptView(bpm: prompt.bpm, baseline: prompt.baseline, snapshot: engine.snapshot) { engine.answerReadiness($0) }
            }
            if let message = engine.errorMessage {
                ErrorBanner(message: message) { engine.errorMessage = nil }
            }
        }
    }
}

/// One second of a workout: where you are, the target, and what's next.
struct IntervalScreen: View {
    let snapshot: IntervalSnapshot
    let workout: IntervalWorkout
    let level: Int
    let sprintLoad: SprintLoad?
    let tooEasy: Bool
    var covered = false
    let nudge: (Int) -> Void
    let end: () -> Void
    @State private var crown = 0.0
    @State private var confirmEnd = false
    @State private var showNudge = false
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Label2(text: stepLine, color: isHard ? FlasColor.ice : FlasColor.dim)
                Spacer()
                Label2(text: Format.shortClock(snapshot.stepSecondsLeft), color: FlasColor.white)
            }
            VStack(spacing: 0) {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Number(text: bigText, size: snapshot.target == .sprint ? 38 : 52, color: isHard ? FlasColor.ice : FlasColor.white)
                    if snapshot.target != .sprint { Label2(text: "W") }
                    if showNudge, snapshot.nudge != 0, snapshot.step.kind.isEffort {
                        Label2(text: Format.signed(snapshot.nudge), color: FlasColor.amber)
                            .transition(.opacity)
                    }
                }
                if snapshot.target == .sprint { Label2(text: loadText, color: FlasColor.white) }
            }
            .frame(maxWidth: .infinity)
            .focusable()
            .focused($crownFocused)
            .focusEffectDisabled()
            .digitalCrownRotation($crown, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true)
            .onChange(of: crown) { old, new in
                let steps = Int(new.rounded()) - Int(old.rounded())
                if steps != 0 { nudge(steps) }
            }
            HStack {
                metric(snapshot.power.map { "\($0)" } ?? "–", "W")
                Spacer()
                metric(snapshot.cadence.map { Format.whole($0) } ?? "–", "RPM",
                       color: (snapshot.cadence ?? 99) < IntervalSession.lowCadence && isHard ? FlasColor.amber : FlasColor.white)
                Spacer()
                metric(snapshot.heartRate.map { Format.whole($0) } ?? "–", "BPM")
            }
            .padding(.horizontal, 4)
            Text(tooEasy ? "Felt easy? Turn the Crown up." : nextLine)
                .font(FlasFont.body(12))
                .foregroundStyle(tooEasy ? FlasColor.ice : FlasColor.dim)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Button("End") { confirmEnd = true }
                .font(FlasFont.body(15))
                .tint(FlasColor.panel)
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 4)
        .onAppear { crownFocused = true }
        // The Crown belongs to the ride again once a question or dialog closes.
        .onChange(of: covered) { _, now in if !now { crownFocused = true } }
        .onChange(of: confirmEnd) { _, now in if !now { crownFocused = true } }
        .task(id: snapshot.nudge) {
            guard snapshot.nudge != 0 else { return }
            withAnimation { showNudge = true }
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation { showNudge = false }
        }
        .confirmationDialog("End the workout?", isPresented: $confirmEnd) {
            Button("End workout", role: .destructive, action: end)
            Button("Keep riding", role: .cancel) {}
        }
    }

    private var isHard: Bool { snapshot.step.kind.isEffort || snapshot.step.kind == .sprint }

    private var bouts: Int {
        IntervalCatalog.steps(workout, level: level).compactMap(\.bout).max() ?? 0
    }

    private var stepLine: String {
        let step = snapshot.step
        switch step.kind {
        case .warmUp: return "WARM-UP"
        case .coolDown: return "COOL-DOWN"
        case .recovery: return "RECOVER"
        case .sprint: return "SPRINT \(step.bout ?? 1)/\(bouts)"
        case .work, .surge:
            let bout = step.bout ?? 1
            if workout == .thirtyFifteen, let set = step.set { return "SET \(set) · \((bout - 1) % 13 + 1)/13" }
            return "BOUT \(bout)/\(bouts)\(step.kind == .surge ? " · SURGE" : "")"
        }
    }

    private var bigText: String {
        switch snapshot.target {
        case .watts(let watts): "\(watts)"
        case .sprint: "ALL OUT"
        }
    }

    private var loadText: String {
        switch sprintLoad {
        case .fraction(let f): "RESISTANCE \(Int((f * 100).rounded()))% · CROWN"
        case .grade(let g): "GRADE \(Int(g.rounded()))% · CROWN"
        case nil: "CROWN SETS RESISTANCE"
        }
    }

    private var nextLine: String {
        guard let next = snapshot.next else { return "Last step." }
        let time = next.seconds >= 60 ? "\(Int(next.seconds / 60)) min" : "\(Int(next.seconds)) s"
        switch next.kind {
        case .work, .surge: return "Next: \(time) hard"
        case .sprint: return "Next: \(time) all out"
        case .recovery: return "Next: \(time) easy"
        case .coolDown: return "Next: cool-down"
        case .warmUp: return "Next: warm-up"
        }
    }

    private func metric(_ value: String, _ unit: String, color: Color = FlasColor.white) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 2) {
            Number(text: value, size: 20, color: color)
            Label2(text: unit, size: 9)
        }
    }
}

/// The warm-up heart rate is high for this workout: ask, don't decide.
struct ReadinessPromptView: View {
    let bpm: Double
    let baseline: Double
    var snapshot: IntervalSnapshot?
    let answer: (ReadinessAnswer) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                // Keep riding while deciding: what to hold, and for how long.
                if let snapshot, case .watts(let watts) = snapshot.target {
                    HStack {
                        Label2(text: "\(snapshot.step.kind.isEffort ? "HOLD" : "RIDE") \(watts) W",
                               color: snapshot.step.kind.isEffort ? FlasColor.ice : FlasColor.white)
                        Spacer()
                        Label2(text: Format.shortClock(snapshot.stepSecondsLeft), color: FlasColor.white)
                    }
                }
                Text("Heart rate is high today")
                    .font(FlasFont.body(16))
                    .foregroundStyle(FlasColor.white)
                Text("\(Format.whole(bpm)) bpm vs your usual \(Format.whole(baseline)) in this warm-up. Tiredness, heat, poor sleep or a cold coming on can all do this.")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
                    .fixedSize(horizontal: false, vertical: true)
                button("Ride 5 lower", prominent: true) { answer(.lower) }
                button("Switch to easy") { answer(.easy) }
                button("Ride as planned") { answer(.asPlanned) }
            }
            .padding(.horizontal, 6)
        }
        .background(FlasColor.ground)
    }

    private func button(_ title: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(FlasFont.body(14))
                .frame(maxWidth: .infinity)
        }
        .tint(prominent ? FlasColor.ice : FlasColor.panel)
        .foregroundStyle(prominent ? FlasColor.ground : FlasColor.white)
        .buttonStyle(.borderedProminent)
    }
}

// MARK: - After

/// Borg's 6–20 scale on the Crown.
struct EffortPickerView: View {
    let rate: (Int?) -> Void
    @State private var effort = 15.0
    @FocusState private var focused: Bool

    static func word(_ value: Int) -> String {
        let labels: [(Int, String)] = [(6, "No effort"), (7, "Extremely light"), (9, "Very light"), (11, "Light"),
                                       (13, "Somewhat hard"), (15, "Hard"), (17, "Very hard"), (19, "Extremely hard"),
                                       (20, "Maximal")]
        return labels.last { $0.0 <= value }?.1 ?? ""
    }

    var body: some View {
        VStack(spacing: 4) {
            Label2(text: "HOW HARD WAS IT?")
            Number(text: "\(Int(effort.rounded()))", size: 52, color: FlasColor.ice)
                .focusable()
                .focused($focused)
                .focusEffectDisabled()
                .digitalCrownRotation($effort, from: 6, through: 20, by: 1, sensitivity: .low, isContinuous: false)
            Text(Self.word(Int(effort.rounded())))
                .font(FlasFont.body(14))
                .foregroundStyle(FlasColor.white)
            Spacer(minLength: 0)
            HStack {
                Button("Skip") { rate(nil) }
                    .tint(FlasColor.panel)
                Button("Save") { rate(Int(effort.rounded())) }
                    .tint(FlasColor.ice)
                    .foregroundStyle(FlasColor.ground)
            }
            .font(FlasFont.body(15))
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 4)
        .onAppear { focused = true }
    }
}

struct IntervalSummaryView: View {
    let record: IntervalRecord
    var nextTargetWatts: Int?
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                Label2(text: record.easy ? "\(record.workout.shortName) · EASY" : record.workout.shortName)
                if record.workout == .rehit {
                    ForEach(record.bouts, id: \.bout) { bout in
                        row("SPRINT \(bout.bout)", "\(bout.peak ?? 0) W peak · \(Int((bout.actualAverage ?? 0).rounded())) avg")
                    }
                } else if record.bouts.count > 8 {
                    row("HELD", "\(record.bouts.filter(\.held).count) of \(record.bouts.count)")
                    row("AVERAGE", "\(average(\.actualAverage)) of \(Int(average(\.targetAverage))) W")
                } else {
                    ForEach(record.bouts, id: \.bout) { bout in
                        row("BOUT \(bout.bout)", "\(Int((bout.actualAverage ?? 0).rounded())) / \(Int(bout.targetAverage.rounded())) W\(bout.held ? "" : " ↓")")
                    }
                }
                row("WORK", "\(Format.shortClock(record.workSecondsDone)) of \(Format.shortClock(record.workSecondsPlanned))")
                if let maxHR = record.maxHR { row("MAX HR", "\(Format.whole(maxHR)) bpm") }
                if let above = record.secondsAbove90 { row("≥ 90% HR", Format.shortClock(above)) }
                if let effort = record.effort { row("EFFORT", "\(effort) · \(EffortPickerView.word(effort))") }
                if let nextTargetWatts, record.workout != .rehit {
                    row("NEXT TIME", "\(nextTargetWatts) W")
                }
                if record.drops > 0 {
                    note("Flås lowered the watts \(record.drops == 1 ? "once" : "\(record.drops) times") when your cadence dropped.")
                }
                if record.secondsAbove90 != nil {
                    note("Time above 90% of max heart rate is a rough guide; heart rate lags the effort.")
                }
                if record.easy { note("Easy run-throughs don't change your next session.") }
            }
            .padding(.horizontal, 6)
        }
        .navigationTitle("Workout")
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

    private func average(_ value: KeyPath<BoutResult, Double?>) -> Int {
        let values = record.bouts.compactMap { $0[keyPath: value] }
        return values.isEmpty ? 0 : Int((values.reduce(0, +) / Double(values.count)).rounded())
    }

    private func average(_ value: KeyPath<BoutResult, Double>) -> Double {
        let values = record.bouts.map { $0[keyPath: value] }
        return values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Label2(text: label)
            Spacer()
            Text(value)
                .font(FlasFont.body(14))
                .foregroundStyle(FlasColor.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(FlasFont.body(11))
            .foregroundStyle(FlasColor.dim)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }
}
