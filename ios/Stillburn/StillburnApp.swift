import SwiftUI
import StillburnKit

// The app target is a thin shell. Everything else lives in the StillburnKit
// package so it can be built and tested without Xcode.
@main
struct StillburnApp: App {
    var body: some Scene {
        WindowGroup {
            StillburnRoot()
        }
    }
}
