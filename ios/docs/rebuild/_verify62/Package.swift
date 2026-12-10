// swift-tools-version: 6.2
import PackageDescription
let main: [SwiftSetting] = [.defaultIsolation(MainActor.self), .enableUpcomingFeature("NonisolatedNonsendingByDefault")]
let package = Package(
    name: "V", platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "R"),
        .target(name: "F", dependencies: ["R"], exclude: ["Res/secret.json"], resources: [.copy("Res/Fonts")], swiftSettings: main),
        .executableTarget(name: "Snap", dependencies: ["F"], swiftSettings: main),
        .testTarget(name: "FT", dependencies: ["F"], resources: [.copy("Fixtures")], swiftSettings: main),
    ],
    swiftLanguageModes: [.v6]
)
