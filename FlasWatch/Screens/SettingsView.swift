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
                Picker("Zone 2 default", selection: $profiles.settings.position) {
                    ForEach(ZonePosition.allCases, id: \.self) { Text($0.label).tag($0) }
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
                NavigationLink("Zones") {
                    if let zones = profiles.zones, let profile = profiles.profile {
                        ZonesView(zones: zones, indicative: profile.onHRMedication)
                    } else {
                        ContentUnavailableView("No zones yet", systemImage: "heart.text.square",
                                               description: Text("Set your numbers first."))
                            .navigationTitle("Zones")
                    }
                }
                .flasRow()
            }

            Section("Trainer") {
                TrainerLine(trainer: trainer)
                    .listRowBackground(Color.clear)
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
            Text("Flås will look for a trainer again next time.")
        }
    }
}
