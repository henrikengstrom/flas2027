import SwiftUI

@main
struct FlasWatchApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                FlasColor.ground.ignoresSafeArea()
                Image("Wordmark")
                    .resizable()
                    .scaledToFit()
                    .padding(.horizontal, 16)
            }
        }
    }
}
