import SwiftUI
import FlasCore

/// Pick a duration, how to hold, where in Zone 2 to sit, and start.
struct StartView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let onStart: (SessionPlan) -> Void

    @State private var minutes: Double = 60

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                VStack(spacing: 0) {
                    Number(text: "\(Int(minutes))", size: 48, color: FlasColor.white)
                    Label2(text: "MINUTES · TURN THE CROWN")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .focusable()
                .digitalCrownRotation($minutes, from: 30, through: 180, by: 5, sensitivity: .low, isContinuous: false)
                .onChange(of: minutes) { _, value in profiles.settings.durationMinutes = Int(value) }

                Picker("Hold", selection: $profiles.settings.holdWatts) {
                    Text("Hold heart rate").tag(false)
                    Text("Hold watts").tag(true)
                }
                .pickerStyle(.navigationLink)

                Picker("Zone 2", selection: $profiles.settings.position) {
                    ForEach(ZonePosition.allCases, id: \.self) { position in
                        Text(position.label).tag(position)
                    }
                }
                .pickerStyle(.navigationLink)

                if let zones = profiles.zones {
                    Label2(text: "TARGET \(zones.target(position: profiles.settings.position.fraction)) · Z2 \(zones.zone2.lowerBound)–\(zones.zone2.upperBound)")
                }

                Button {
                    onStart(profiles.plan)
                } label: {
                    Text("Start")
                        .font(FlasFont.number(20))
                        .frame(maxWidth: .infinity)
                }
                .tint(FlasColor.ice)
                .foregroundStyle(FlasColor.ground)
                .buttonStyle(.borderedProminent)

                TrainerLine(trainer: trainer)

                HStack {
                    NavigationLink("History") { HistoryView() }
                    NavigationLink("Settings") { SettingsView(profiles: profiles, trainer: trainer) }
                }
                .font(FlasFont.body(13))
            }
        }
        .navigationTitle("Flås")
        .onAppear {
            minutes = Double(profiles.settings.durationMinutes)
            trainer.start()
        }
    }
}

/// "KICKR ● connected · 176 W"
struct TrainerLine: View {
    let trainer: any TrainerLink

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(trainer.state.isControlling ? FlasColor.ice : FlasColor.red)
                .frame(width: 6, height: 6)
            Text(line)
                .font(FlasFont.body(11))
                .foregroundStyle(FlasColor.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var line: String {
        var text = trainer.state.label
        if trainer.state.isControlling, let watts = trainer.reading?.power { text += " · \(watts) W" }
        return text
    }
}
