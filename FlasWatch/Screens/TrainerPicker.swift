import SwiftUI
import FlasCore

/// The trainers nearby, to pick one. Flås never picks by itself: the strongest
/// signal can be the neighbour's.
struct TrainerPicker: View {
    let trainer: any TrainerLink
    var picked: () -> Void = {}

    var body: some View {
        DeviceList(devices: trainer.found, waiting: waiting,
                   footer: "Turn the pedals to wake the trainer, and close other trainer apps. Not listed? Update its firmware in the maker's app.") { id in
            trainer.choose(id)
            picked()
        }
        .navigationTitle("Trainer")
        .onAppear { trainer.start() }
    }

    private var waiting: String {
        trainer.state == .scanning ? "Looking for trainers" : trainer.state.label
    }
}

/// The picker as a pushed page: back once a trainer is picked.
struct ChooseTrainerPage: View {
    let trainer: any TrainerLink
    @Environment(\.dismiss) private var dismiss

    var body: some View { TrainerPicker(trainer: trainer) { dismiss() } }
}

/// Pick, see or forget the optional cadence sensor.
struct CadenceSensorView: View {
    let sensor: CadenceSensor

    var body: some View {
        Group {
            if let name = sensor.name {
                List {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name)
                        Text(sensor.isConnected ? "Connected" : "Turn the crank to wake it")
                            .font(FlasFont.body(12))
                            .foregroundStyle(FlasColor.dim)
                    }
                    .flasRow()
                    Button("Forget sensor", role: .destructive) { sensor.forget() }
                        .flasRow()
                }
                .onAppear { sensor.start() }
            } else {
                DeviceList(devices: sensor.found, waiting: "Looking for sensors",
                           footer: "Only needed if your trainer doesn't send cadence. Turn the crank to wake the sensor.") { sensor.choose($0) }
                    .onAppear { sensor.startPicking() }
                    .onDisappear { sensor.stopPicking() }
            }
        }
        .navigationTitle("Cadence")
    }
}

struct DeviceList: View {
    let devices: [FoundDevice]
    let waiting: String
    let footer: String
    let choose: (UUID) -> Void

    var body: some View {
        List {
            Section {
                ForEach(devices) { device in
                    Button(device.name) { choose(device.id) }
                        .flasRow()
                }
                HStack(spacing: 6) {
                    ProgressView().frame(width: 18, height: 18)
                    Text(waiting)
                        .font(FlasFont.body(12))
                        .foregroundStyle(FlasColor.dim)
                }
                .listRowBackground(Color.clear)
            } footer: {
                Text(footer)
                    .font(FlasFont.body(12))
                    .foregroundStyle(FlasColor.dim)
            }
        }
    }
}
