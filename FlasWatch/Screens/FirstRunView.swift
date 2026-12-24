import SwiftUI
import FlasCore

/// First run: everything Health knows, shown with its source, for the rider to
/// confirm. Missing values are amber and open a crown picker.
struct FirstRunView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    var health: HealthProfileReader?
    var editing = false

    @State private var draft = Draft()
    @State private var loaded = false
    @Environment(\.dismiss) private var dismiss

    // Each step is pushed on the one before with a plain NavigationLink, like
    // every editor, so the system back button is there on every page.
    var body: some View {
        numbersPage
            .task { await load() }
            .onChange(of: draft.age) { draft.checkMaxHR() }
    }

    // MARK: Pages

    private var numbersPage: some View {
        List {
            header("Your numbers", 1)
            FieldLink(label: "Weight", field: draft.mass.map { units.format($0, .weight) }) {
                MeasureEditor(title: "Weight", measure: .weight, value: fieldBinding($draft, \.mass, default: 75),
                              range: 35...200, units: $profiles.settings.units)
            }
            FieldLink(label: "Height", field: draft.height.map { units.format($0, .height) }) {
                MeasureEditor(title: "Height", measure: .height, value: fieldBinding($draft, \.height, default: 175),
                              range: 130...215, units: $profiles.settings.units)
            }
            FieldLink(label: "Body fat", field: draft.bodyFat.map { "\(Int($0.rounded())) %" }) {
                BodyFatEditor(draft: $draft, units: $profiles.settings.units)
            }
            FieldLink(label: "Resting HR", field: draft.restingHR.map { "\($0)" }) {
                NumberEditor(title: "Resting HR", unit: "bpm", value: fieldBinding($draft, \.restingHR, default: 60), range: 35...100, step: 1)
            }
            FieldLink(label: "Max HR", field: draft.maxHR.map { "\($0)" }) {
                NumberEditor(title: "Max HR", unit: "bpm", value: fieldBinding($draft, \.maxHR, default: 180), range: 120...220, step: 1)
            }
            nextButton("Looks right", enabled: draft.mass.value != nil && draft.height.value != nil) { extrasPage }
        }
    }

    private var extrasPage: some View {
        List {
            header("About you", 2)
            FieldLink(label: "Age", field: draft.age.map { "\($0)" }) {
                NumberEditor(title: "Age", unit: "years", value: fieldBinding($draft, \.age, default: 40), range: 14...95, step: 1)
            }
            Picker("Sex", selection: Binding(get: { draft.sex.value ?? .male }, set: { draft.sex = .init(value: $0, source: .entered) })) {
                Text("Female").tag(Sex.female)
                Text("Male").tag(Sex.male)
            }
            .flasRow()
            Toggle("Medication that changes heart rate", isOn: $draft.medication)
                .flasRow()
            OptionalNumberLink(label: "LTHR", unit: "bpm", value: $draft.lthr, range: 100...210, fallback: 160,
                               help: "Threshold heart rate from a test. Zones are set from it instead of estimated.")
            OptionalNumberLink(label: "FTP", unit: "W", value: $draft.ftp, range: 80...500, fallback: 220,
                               help: "From a power test. Flås never sets the trainer above 85 % of it.")
            OptionalNumberLink(label: "Lab efficiency", unit: "%", value: $draft.labEfficiencyPercent, range: 15...28, fallback: 21,
                               help: "From a lab test. Narrows the calorie range from ± 7 % to ± 3 %.")
            FieldLink(label: "Riding per week", field: .init(value: String(format: "%.0f h", draft.hours), source: .entered)) {
                NumberEditor(title: "Riding per week", unit: "hours", value: $draft.hours, range: 0...25, step: 1)
            }
            nextButton("Looks right", enabled: draft.age.value != nil) { zonesPage }
        }
    }

    private var zonesPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                header("Your zones", 3)
                if let profile = draft.profile() {
                    let zones = ZoneCalculator.table(for: profile, ceilingAdjustment: previewAdjustment)
                    ZonesTable(zones: zones, indicative: profile.onHRMedication)
                    OptionRow(label: "ZONE 2", value: zone2RowText(zones, custom: draft.zone2Ceiling != nil)) {
                        ZoneAdjustView(base: profile, floor: $draft.zone2Floor, ceiling: $draft.zone2Ceiling)
                    }
                }
                NavigationLink("Looks right") { trainerPage }
                    .tint(FlasColor.ice)
            }
            .padding(.horizontal, 4)
        }
    }

    private var trainerPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header("Your trainer", 4)
                Text("Close other trainer apps so Flås can take control.")
                    .font(FlasFont.body(13))
                    .foregroundStyle(FlasColor.dim)
                TrainerLine(trainer: trainer)
                if trainer.state == .scanning {
                    NavigationLink("Choose trainer") { ChooseTrainerPage(trainer: trainer) }
                        .tint(FlasColor.ice)
                }
                Button(trainer.state.isControlling ? "Done" : "Done for now") { finish() }
                    .tint(FlasColor.ice)
            }
            .padding(.horizontal, 4)
        }
        .onAppear { trainer.start() }
    }

    private var units: UnitSystem { profiles.settings.units }

    /// Drift's learned nudge applies until the rider sets Zone 2 differently.
    private var previewAdjustment: Int {
        let saved = profiles.profile
        let unchanged = saved?.zone2Floor == draft.zone2Floor && saved?.zone2Ceiling == draft.zone2Ceiling
        return unchanged ? profiles.learned.zone2CeilingAdjustment : 0
    }

    private func header(_ title: String, _ index: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(FlasFont.body(15)).foregroundStyle(FlasColor.white)
            Spacer()
            Label2(text: "\(index) / 4")
        }
        .listRowBackground(Color.clear)
    }

    private func nextButton<Next: View>(_ title: String, enabled: Bool, @ViewBuilder next: () -> Next) -> some View {
        NavigationLink(title, destination: next())
            .disabled(!enabled)
            .foregroundStyle(enabled ? FlasColor.ice : FlasColor.dim)
            .flasRow()
    }

    // MARK: Data

    private func load() async {
        guard !loaded else { return }
        loaded = true
        if let profile = profiles.profile {
            draft = Draft(profile: profile)
            if editing { return }
        }
        if let health {
            try? await health.requestAuthorization()
            draft.merge(await health.readDraft())
        } else if Demo.requestedScreen != nil {
            draft = Draft.demo
        }
    }

    private func finish() {
        guard let profile = draft.profile() else { return }
        profiles.profile = profile
        profiles.firstRunDone = true
        if editing { dismiss() }
    }
}

/// What first run is building, with where each value came from.
struct Draft: Equatable {
    var mass: ProfileField<Double> = .missing
    var height: ProfileField<Double> = .missing
    var bodyFat: ProfileField<Double> = .missing
    var age: ProfileField<Int> = .missing
    var sex: ProfileField<Sex> = .missing
    var restingHR: ProfileField<Int> = .missing
    var maxHR: ProfileField<Int> = .missing
    var lthr: Double?
    var ftp: Double?
    var labEfficiencyPercent: Double?
    var medication = false
    var hours: Double = 3
    var zone2Floor: Int?
    var zone2Ceiling: Int?

    init() {}

    init(profile: RiderProfile) {
        mass = .init(value: profile.massKg, source: .entered)
        height = .init(value: profile.heightCm, source: .entered)
        bodyFat = profile.bodyFatPercent.map { .init(value: $0, source: .entered) } ?? .missing
        age = .init(value: profile.age, source: .entered)
        sex = .init(value: profile.sex, source: .entered)
        restingHR = profile.restingHR.map { .init(value: $0, source: .entered) } ?? .missing
        maxHR = profile.maxHR.map { .init(value: $0, source: .entered) } ?? .missing
        lthr = profile.lthr.map(Double.init)
        ftp = profile.ftp.map(Double.init)
        labEfficiencyPercent = profile.labEfficiency.map { $0 * 100 }
        medication = profile.onHRMedication
        hours = profile.hoursPerWeek
        zone2Floor = profile.zone2Floor
        zone2Ceiling = profile.zone2Ceiling
        checkMaxHR()
    }

    static var demo: Draft {
        var draft = Draft(profile: Demo.profile)
        draft.mass.source = .health
        draft.height.source = .health
        draft.bodyFat = .missing
        draft.restingHR.source = .health30Day
        draft.maxHR.source = .healthYear
        draft.age.source = .health
        draft.sex.source = .health
        return draft
    }

    mutating func merge(_ health: ProfileDraft) {
        if mass.value == nil { mass = health.mass }
        if height.value == nil { height = health.height }
        if bodyFat.value == nil { bodyFat = health.bodyFat }
        if age.value == nil { age = health.age }
        if sex.value == nil { sex = health.sex }
        if restingHR.value == nil { restingHR = health.restingHR }
        if maxHR.value == nil { maxHR = health.maxHR }
        checkMaxHR()
    }

    /// A year's highest far under the age estimate was no max effort: use the
    /// estimate and say so. No reading at all also falls back to the estimate.
    mutating func checkMaxHR() {
        guard let years = age.value else { return }
        let estimate = ZoneCalculator.ageFormulaMaxHR(age: years)
        switch (maxHR.source, maxHR.value) {
        case (.healthYear, let observed?) where !ZoneCalculator.isPlausibleMax(observed: observed, age: years):
            maxHR = .init(value: estimate, source: .estimated(observed: observed))
        case (.missing, nil):
            maxHR = .init(value: estimate, source: .estimated(observed: nil))
        case (.estimated(let observed), _):
            // Age changed: follow it.
            maxHR = .init(value: estimate, source: .estimated(observed: observed))
        default:
            break
        }
    }

    func profile() -> RiderProfile? {
        guard let massKg = mass.value, let heightCm = height.value, let age = age.value else { return nil }
        return RiderProfile(
            massKg: massKg, heightCm: heightCm, age: age, sex: sex.value ?? .male,
            // An estimated max stays out of the profile, so the zones say "Age formula".
            bodyFatPercent: bodyFat.value, restingHR: restingHR.value,
            maxHR: { if case .estimated = maxHR.source { return nil } else { return maxHR.value } }(),
            lthr: lthr.map { Int($0) }, ftp: ftp.map { Int($0) }, labEfficiency: labEfficiencyPercent.map { $0 / 100 },
            onHRMedication: medication, hoursPerWeek: hours,
            zone2Floor: zone2Floor, zone2Ceiling: zone2Ceiling
        )
    }
}

/// Binding for an editor; writing marks the value as entered by the rider.
@MainActor
func fieldBinding(_ draft: Binding<Draft>, _ path: WritableKeyPath<Draft, ProfileField<Double>>, default value: Double) -> Binding<Double> {
    Binding(
        get: { draft.wrappedValue[keyPath: path].value ?? value },
        set: { draft.wrappedValue[keyPath: path] = .init(value: $0, source: .entered) }
    )
}

@MainActor
func fieldBinding(_ draft: Binding<Draft>, _ path: WritableKeyPath<Draft, ProfileField<Int>>, default value: Int) -> Binding<Double> {
    Binding(
        get: { Double(draft.wrappedValue[keyPath: path].value ?? value) },
        set: { draft.wrappedValue[keyPath: path] = .init(value: Int($0.rounded()), source: .entered) }
    )
}

/// A first-run row: label with its source, value on the right, amber when missing.
struct FieldLink<Destination: View>: View {
    let label: String
    let field: ProfileField<String>
    @ViewBuilder var destination: Destination

    init(label: String, field: ProfileField<String>, @ViewBuilder destination: () -> Destination) {
        self.label = label
        self.field = field
        self.destination = destination()
    }

    var body: some View {
        NavigationLink { destination } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label)
                        .font(FlasFont.body(14))
                        .foregroundStyle(FlasColor.white)
                    Text(field.source.label)
                        .font(FlasFont.body(11))
                        .foregroundStyle(field.value == nil || field.source.needsAttention ? FlasColor.amber : FlasColor.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Number(text: field.value ?? "Set", size: 15, color: field.value == nil ? FlasColor.amber : FlasColor.white)
            }
        }
        .flasRow()
    }
}

extension ProfileField {
    func map(_ transform: (T) -> String) -> ProfileField<String> {
        ProfileField<String>(value: value.map(transform), source: source)
    }
}

/// Optional typed value (LTHR, FTP, lab efficiency): "None" until set.
struct OptionalNumberLink: View {
    let label: String
    let unit: String
    @Binding var value: Double?
    let range: ClosedRange<Double>
    let fallback: Double
    /// What the number does, so skipping it is an informed choice.
    let help: String

    var body: some View {
        NavigationLink {
            OptionalNumberEditor(label: label, unit: unit, value: $value, range: range, fallback: fallback, help: help)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label)
                        .font(FlasFont.body(14))
                        .foregroundStyle(FlasColor.white)
                    Text(value == nil ? "Optional" : "Entered")
                        .font(FlasFont.body(11))
                        .foregroundStyle(FlasColor.dim)
                }
                Spacer()
                Number(text: value.map { "\(Int($0))" } ?? "–", size: 15)
            }
        }
        .flasRow()
    }
}

/// Edit an optional number, say what it's for, and offer to stop using it.
struct OptionalNumberEditor: View {
    let label: String
    let unit: String
    @Binding var value: Double?
    let range: ClosedRange<Double>
    let fallback: Double
    let help: String

    var body: some View {
        VStack(spacing: 6) {
            NumberEditor(title: label, unit: unit,
                         value: Binding(get: { value ?? fallback }, set: { value = $0 }), range: range, step: 1)
            Text(value == nil ? "Optional. " + help : help)
                .font(FlasFont.body(12))
                .foregroundStyle(FlasColor.dim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if value != nil {
                // Quiet on purpose: going back to "not set" is the exception.
                Button { value = nil } label: {
                    Label("Don't use \(label)", systemImage: "xmark.circle")
                        .font(FlasFont.body(13))
                        .foregroundStyle(FlasColor.dim)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Big number turned with the crown.
struct NumberEditor: View {
    let title: String
    let unit: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var decimals = 0

    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 4) {
            Number(text: String(format: "%.\(decimals)f", value), size: 44, color: FlasColor.white)
            Label2(text: unit + " · TURN THE CROWN")
        }
        .frame(maxWidth: .infinity)
        .focusable()
        .focused($crownFocused)
        .focusEffectDisabled()
        .digitalCrownRotation($value, from: range.lowerBound, through: range.upperBound, by: step, sensitivity: .medium, isContinuous: false)
        .navigationTitle(title)
        .onAppear { crownFocused = true }
    }
}

/// A body measurement turned with the crown, in the rider's units. The switch
/// under the number changes units for the whole app; the value is kept metric.
struct MeasureEditor: View {
    let title: String
    let measure: BodyMeasure
    /// Metric: kg or cm.
    @Binding var value: Double
    /// Metric bounds.
    let range: ClosedRange<Double>
    @Binding var units: UnitSystem
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 6) {
            VStack(spacing: 4) {
                Number(text: units.number(value, measure), size: 44, color: FlasColor.white)
                Label2(text: unitName + " · TURN THE CROWN")
            }
            .frame(maxWidth: .infinity)
            .focusable()
            .focused($crownFocused)
            .focusEffectDisabled()
            .digitalCrownRotation(shown, from: displayRange.lowerBound, through: displayRange.upperBound,
                                  by: units.step(measure), sensitivity: .medium, isContinuous: false)
            // A fresh crown state per unit, so its detents follow the new step.
            .id(units)
            .onAppear { crownFocused = true }

            UnitSwitch(measure: measure, units: $units)
        }
        .navigationTitle(title)
    }

    private var unitName: String {
        units == .imperial && measure == .height ? "FT · IN" : units.unit(measure)
    }

    private var displayRange: ClosedRange<Double> { units.displayRange(range, measure) }

    /// The crown works in shown units; writes go back metric.
    private var shown: Binding<Double> {
        Binding(
            get: { units.display(value, measure) },
            set: { value = units.metric($0, measure) }
        )
    }
}

/// kg | lb, or cm | in: the picked one is lit.
struct UnitSwitch: View {
    let measure: BodyMeasure
    @Binding var units: UnitSystem

    var body: some View {
        HStack(spacing: 6) {
            ForEach(UnitSystem.allCases, id: \.self) { system in
                let picked = system == units
                Button {
                    withAnimation(.snappy) { units = system }
                } label: {
                    Text(system.unit(measure))
                        .font(FlasFont.label(14))
                        .foregroundStyle(picked ? FlasColor.ground : FlasColor.dim)
                        .frame(width: 58, height: 36)
                        .background(Capsule().fill(picked ? FlasColor.ice : FlasColor.panel))
                        .overlay(Capsule().strokeBorder(picked ? Color.clear : FlasColor.line, lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(system == .metric ? "Metric" : "Imperial")
                .accessibilityAddTraits(picked ? .isSelected : [])
            }
        }
    }
}

/// Body fat: type it, or measure neck, waist (and hip) with a tape.
struct BodyFatEditor: View {
    @Binding var draft: Draft
    @Binding var units: UnitSystem
    @State private var neck = 38.0
    @State private var waist = 88.0
    @State private var hip = 98.0

    var body: some View {
        List {
            NavigationLink("Type it") {
                NumberEditor(title: "Body fat", unit: "%", value: Binding(
                    get: { draft.bodyFat.value ?? 20 },
                    set: { draft.bodyFat = .init(value: $0, source: .entered) }
                ), range: 3...55, step: 1)
            }
            .flasRow()
            Section("Tape method") {
                NavigationLink("Neck \(units.format(neck, .length))") { MeasureEditor(title: "Neck", measure: .length, value: $neck, range: 25...60, units: $units) }
                    .flasRow()
                NavigationLink("Waist \(units.format(waist, .length))") { MeasureEditor(title: "Waist at navel", measure: .length, value: $waist, range: 50...160, units: $units) }
                    .flasRow()
                if draft.sex.value == .female {
                    NavigationLink("Hip \(units.format(hip, .length))") { MeasureEditor(title: "Hip", measure: .length, value: $hip, range: 60...170, units: $units) }
                        .flasRow()
                }
                if let estimate {
                    Button("Use \(Int(estimate.rounded())) %") { draft.bodyFat = .init(value: estimate, source: .entered) }
                        .foregroundStyle(FlasColor.ice)
                        .flasRow()
                } else {
                    Text("Those measurements don't give an estimate.").font(FlasFont.body(12)).foregroundStyle(FlasColor.dim)
                }
            }
        }
        .navigationTitle("Body fat")
    }

    private var estimate: Double? {
        guard let height = draft.height.value else { return nil }
        let sex = draft.sex.value ?? .male
        return BodyFat.navy(sex: sex, heightCm: height, neckCm: neck, waistCm: waist, hipCm: sex == .female ? hip : nil)
    }
}
