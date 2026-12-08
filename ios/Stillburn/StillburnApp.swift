import SwiftUI
import StillburnKit

// The app target is a thin shell. Everything else lives in the StillburnKit
// package so it can be built and tested without Xcode.
@main
struct StillburnApp: App {
    init() {
        // Before the first scene, so a reminder opened from a cold start is heard.
        EveningReminder.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            StillburnRoot()
        }
    }
}
