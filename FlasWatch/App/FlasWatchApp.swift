import SwiftUI
import SwiftData

@main
struct FlasWatchApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            TrainerTestView(trainer: model.trainer)
        }
        .modelContainer(model.container)
    }
}
