import SwiftUI
import UIKit
import StillburnKit

// The app target is a thin shell (architecture.md 2.4). Everything else lives in the StillburnKit package, built and
// tested without Xcode: AppModel.live puts the live services (the server at <API_BASE_URL>, the phone's files and
// its session file, StoreKit) under the flow, and StillburnRoot draws it.
@main
struct StillburnApp: App {
    @State private var model = AppModel.live(reduceMotion: UIAccessibility.isReduceMotionEnabled)

    var body: some Scene {
        WindowGroup {
            if let model {
                StillburnRoot(model: model)
            } else {
                // No <API_BASE_URL> in this build (ios/Stillburn/Config/Base.xcconfig says where it comes from).
                NotSetUp()
            }
        }
    }
}
