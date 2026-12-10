// swift-tools-version: 6.2
// Probe: the architecture's target graph and isolation settings in Swift 5 language mode.
import PackageDescription
let main: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]
let package = Package(
    name: "ProbeContracts",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "R"),
        .target(name: "W", dependencies: ["R"]),
        .target(name: "F", dependencies: ["R", "W"], swiftSettings: main),
        .target(name: "K", dependencies: ["F"], swiftSettings: main),
        .target(name: "TS", dependencies: ["F"], swiftSettings: main),
        .executableTarget(name: "Snap", dependencies: ["K", "TS"], swiftSettings: main),
        .testTarget(name: "FT", dependencies: ["F", "TS"], swiftSettings: main),
        .testTarget(name: "KT", dependencies: ["K", "TS"], swiftSettings: main),
    ],
    swiftLanguageModes: [.v5]
)
