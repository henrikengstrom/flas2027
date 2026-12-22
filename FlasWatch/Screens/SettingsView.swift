import SwiftUI
import FlasCore

struct SettingsView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink

    var body: some View {
        List {
            Section {
                Picker("Calories", selection: $profiles.settings.calorieMode) {
                    Text("Shadow").tag(CalorieMode.shadow)
                    Text("Takeover").tag(CalorieMode.takeover)
                }
                Text(profiles.settings.calorieMode == .shadow
                     ? "Apple's calories stay in your rings. Flås shows its own next to them."
                     : "Flås writes its own calories to Health. Your rings use them.")
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
            }

            Section {
                Picker("Zone 2 default", selection: $profiles.settings.position) {
                    ForEach(ZonePosition.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                Toggle("Hold watts by default", isOn: $profiles.settings.holdWatts)
                Toggle("Auto-cycle screens", isOn: $profiles.settings.autoCycleScreens)
            }

            Section {
                NavigationLink("Your numbers") { FirstRunView(profiles: profiles, trainer: trainer, health: nil, editing: true) }
                NavigationLink("Zones") {
                    if let zones = profiles.zones, let profile = profiles.profile {
                        ZonesView(zones: zones, indicative: profile.onHRMedication)
                    }
                }
            }

            Section("Trainer") {
                TrainerLine(trainer: trainer)
                NavigationLink("Trainer test") { TrainerTestView(trainer: trainer) }
                Button("Forget trainer", role: .destructive) { trainer.forget() }
            }
        }
        .navigationTitle("Settings")
    }
}
