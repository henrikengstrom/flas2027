import SwiftUI
import FlasCore

struct SettingsView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    @State private var confirmForget = false

    var body: some View {
        List {
            Section {
                Picker("Calories", selection: $profiles.settings.calorieMode) {
                    Text("Shadow").tag(CalorieMode.shadow)
                    Text("Takeover").tag(CalorieMode.takeover)
                }
                .flasRow()
            } footer: {
                Text(profiles.settings.calorieMode == .shadow
                     ? "Apple's calories stay in your rings. Flås shows its own next to them."
                     : "Flås writes its own calories to Health. Your rings use them.")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
            }

            Section {
                Picker("Units", selection: $profiles.settings.units) {
                    Text("Metric · kg, cm").tag(UnitSystem.metric)
                    Text("Imperial · lb, in").tag(UnitSystem.imperial)
                }
                .flasRow()
                NavigationLink {
                    OptionList(title: "Zone 2", options: ZonePosition.allCases.map { ($0, $0.label, $0.purpose) },
                               selection: $profiles.settings.position, footer: ZonePosition.footer)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Where in Zone 2")
                        Text(profiles.settings.position.label)
                            .font(FlasFont.body(12))
                            .foregroundStyle(FlasColor.dim)
                    }
                }
                .flasRow()
                Toggle("Hold watts by default", isOn: $profiles.settings.holdWatts)
                    .flasRow()
                Toggle("Auto-cycle screens", isOn: $profiles.settings.autoCycleScreens)
                    .flasRow()
            }

            Section {
                NavigationLink("Your numbers") { FirstRunView(profiles: profiles, trainer: trainer, health: nil, editing: true) }
                    .flasRow()
                NavigationLink("Zones") { ZonesSettingsView(profiles: profiles) }
                .flasRow()
            }

            Section {
                Toggle("Save VO2 max to Health", isOn: $profiles.settings.saveVO2MaxToHealth)
                    .flasRow()
                NavigationLink("Health check") {
                    SafetyQuestionsView(initial: profiles.settings.safety,
                                        medicationDefault: profiles.profile?.onHRMedication ?? false,
                                        dismissOnSave: true) { answers in
                        profiles.saveSafety(answers)
                    }
                }
                .flasRow()
            } header: {
                Text("Ramp test")
            } footer: {
                Text("Off: your ramp-test VO2 max stays in Flås, apart from Apple's Cardio Fitness.")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
            }

            Section("Trainer") {
                TrainerLine(trainer: trainer)
                    .listRowBackground(Color.clear)
                if trainer.state == .scanning {
                    NavigationLink("Choose trainer") { ChooseTrainerPage(trainer: trainer) }
                        .flasRow()
                }
                if let sensor = trainer.cadenceSensor {
                    NavigationLink("Cadence sensor") { CadenceSensorView(sensor: sensor) }
                        .flasRow()
                }
                NavigationLink("Trainer test") { TrainerTestView(trainer: trainer) }
                    .flasRow()
                Button("Forget trainer", role: .destructive) { confirmForget = true }
                    .flasRow()
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Forget this trainer?", isPresented: $confirmForget) {
            Button("Forget", role: .destructive) { trainer.forget() }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("You can then choose another one.")
        }
    }
}
