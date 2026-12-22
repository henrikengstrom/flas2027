import SwiftUI
import FlasCore

/// Step 0: prove the watch can take FTMS control of the trainer and set ERG
/// watts. Live power and cadence, the crown changes the target by 5 W.
struct TrainerTestView: View {
    let trainer: any TrainerLink
    @State private var crown: Double = 120
    @FocusState private var crownFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(trainer.state.label)
                    .font(FlasFont.body(13))
                    .foregroundStyle(trainer.state.isControlling ? FlasColor.ice : FlasColor.dim)

                HStack(alignment: .firstTextBaseline) {
                    Text(trainer.reading?.power.map(String.init) ?? "–")
                        .font(FlasFont.number(40))
                        .foregroundStyle(FlasColor.white)
                    Text("W").flasLabel()
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(trainer.reading?.cadence.map { "\(Int($0.rounded()))" } ?? "–")
                            .font(FlasFont.number(20))
                            .foregroundStyle(FlasColor.white)
                        Text("RPM").flasLabel()
                    }
                }

                HStack {
                    Text("ERG TARGET").flasLabel()
                    Spacer()
                    Text("\(Int(crown)) W")
                        .font(FlasFont.number(20))
                        .foregroundStyle(FlasColor.ice)
                }

                if let range = trainer.powerRange {
                    Text("Range \(range.minimum)–\(range.maximum) W")
                        .font(FlasFont.body(11))
                        .foregroundStyle(FlasColor.dim)
                }

                Button("Connect") { trainer.start() }
                    .tint(FlasColor.ice)
                Button("Release") { trainer.releaseControl() }
                    .tint(FlasColor.red)
            }
            .padding(.horizontal, 4)
        }
        .background(FlasColor.ground)
        .navigationTitle("Trainer test")
        .focusable()
        .focused($crownFocused)
        .focusEffectDisabled()
        .digitalCrownRotation($crown, from: 0, through: 1000, by: 5, sensitivity: .low, isContinuous: false)
        .onChange(of: crown) { _, newValue in
            trainer.setTargetPower(Int(newValue))
        }
        .onAppear {
            crownFocused = true
            trainer.start()
        }
    }
}
