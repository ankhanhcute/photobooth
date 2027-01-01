import SwiftUI

@main struct MyApp: App {
    @AppStorage("showsHandDots") private var showsHandDots = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Always light, so materials stay white and system controls,
                // alerts, and the save panel match the white theme even in Dark Mode.
                .preferredColorScheme(.light)
                .tint(Theme.rose)
        }
        .commands {
            CommandGroup(after: .toolbar) {
                Toggle("Show Hand Tracking Dots", isOn: $showsHandDots)
            }
        }
    }
}
