import SwiftUI
import FlasCore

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
    /// Each option with a line on what it's for.
    let options: [(value: Value, label: String, detail: String)]
    @Binding var selection: Value
    var footer: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    Button {
                        selection = option.value
                        dismiss()
                    } label: {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.label)
                                    .font(FlasFont.body(16))
                                    .foregroundStyle(FlasColor.white)
                                Text(option.detail)
                                    .font(FlasFont.body(12))
                                    .foregroundStyle(FlasColor.dim)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 4)
                            if option.value == selection {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(FlasColor.ice)
                                    .padding(.top, 3)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .flasRow()
                }
            } footer: {
                if let footer {
                    Text(footer)
                        .font(FlasFont.body(12))
                        .foregroundStyle(FlasColor.dim)
                }
            }
        }
        .navigationTitle(title)
    }
}

extension ZonePosition {
    /// Why you'd ride here: shown under each choice.
    var purpose: String {
        switch self {
        case .low: "An easy day: long rides, heat, tired legs or recovery. Drifts least."
        case .middle: "Steady base work. The everyday choice."
        case .high: "The most aerobic training per hour while staying in Zone 2. Suits shorter rides; drifts toward Zone 3 sooner."
        }
    }

    static let footer = "All three are Zone 2. Lower burns a larger share of fat; higher trains the heart and legs harder."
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
