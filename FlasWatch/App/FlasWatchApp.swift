import SwiftUI

@main
struct FlasWatchApp: App {
    #if targetEnvironment(simulator)
    @State private var trainer: any TrainerLink = SimulatedTrainer()
    #else
    @State private var trainer: any TrainerLink = BluetoothTrainer()
    #endif

    var body: some Scene {
        WindowGroup {
            TrainerTestView(trainer: trainer)
        }
    }
}
