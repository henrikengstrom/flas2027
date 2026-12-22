import SwiftUI
import FlasCore

/// Pick a duration and start. How to hold and where in Zone 2 to sit are
/// underneath, set to last time's choice.
struct StartView: View {
    @Bindable var profiles: ProfileStore
    let trainer: any TrainerLink
    let onStart: (SessionPlan) -> Void


    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // The crown scrolls this page; the minutes open their own editor,
                // where the crown sets them.
                NavigationLink {
                    NumberEditor(title: "Duration", unit: "minutes", value: minutes, range: 30...180, step: 5)
                } label: {
                    VStack(spacing: 0) {
                        Number(text: "\(profiles.settings.durationMinutes)", size: 48, color: FlasColor.white)
                        Label2(text: "MINUTES · TAP TO CHANGE")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Duration \(profiles.settings.durationMinutes) minutes")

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

                OptionRow(label: "HOLD", value: profiles.settings.holdWatts ? "Watts" : "Heart rate") {
                    OptionList(title: "Hold", options: [(false, "Heart rate"), (true, "Watts")],
                               selection: $profiles.settings.holdWatts)
                }

                OptionRow(label: "ZONE 2", value: positionText(profiles.settings.position)) {
                    OptionList(title: "Zone 2", options: ZonePosition.allCases.map { ($0, positionText($0)) },
                               selection: $profiles.settings.position)
                }

                OptionRow(label: "RIDES", value: "History") { HistoryView() }
            }
        }
        .navigationTitle("Flås")
        .toolbar {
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
        .onAppear { trainer.start() }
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

/// A setting on a dark panel: small label over its value, chevron right.
/// Text starts at the same edge on every row.
struct OptionRow<Destination: View>: View {
    let label: String
    let value: String
    @ViewBuilder var destination: Destination

    init(label: String, value: String, @ViewBuilder destination: () -> Destination) {
        self.label = label
        self.value = value
        self.destination = destination()
    }

    var body: some View {
        NavigationLink { destination } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Label2(text: label)
                    Text(value)
                        .font(FlasFont.body(16))
                        .foregroundStyle(FlasColor.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FlasColor.dim)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(FlasColor.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(FlasColor.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

/// Pick one: tap a row, it's ticked and you're back.
struct OptionList<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                Button {
                    selection = option.value
                    dismiss()
                } label: {
                    HStack {
                        Text(option.label)
                            .font(FlasFont.body(16))
                            .foregroundStyle(FlasColor.white)
                        Spacer()
                        if option.value == selection {
                            Image(systemName: "checkmark").foregroundStyle(FlasColor.ice)
                        }
                    }
                }
                .flasRow()
            }
        }
        .navigationTitle(title)
    }
}

/// "● KICKR BIKE SHIFT connected · 176 W". Ice when Flås has control, amber
/// while it's still getting there or something is wrong, dim when idle.
struct TrainerLine: View {
    let trainer: any TrainerLink

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
            Text(line)
                .font(FlasFont.body(12))
                .foregroundStyle(FlasColor.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var dotColor: Color {
        switch trainer.state {
        case .controlling: FlasColor.ice
        case .idle: FlasColor.dim
        default: FlasColor.amber
        }
    }

    private var line: String {
        var text = trainer.state.label
        if trainer.state.isControlling, let watts = trainer.reading?.power { text += " · \(watts) W" }
        return text
    }
}
