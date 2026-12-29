import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // Always light, so materials stay white and system controls,
                // alerts, and the save panel match the white theme even in Dark Mode.
                .preferredColorScheme(.light)
                .tint(Theme.rose)
        }
    }
}
