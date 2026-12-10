// swift-tools-version: 6.2
import PackageDescription

// Stillburn's logic, flow, look and harness. Builds and tests on macOS with only the
// Command Line Tools (see ios/test.sh); the iOS app target in ios/Stillburn is a thin shell.
let main: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "StillburnKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StillburnKit", targets: ["StillburnKit"]),
    ],
    targets: [
        // Pure rules and words, generated from web/js plus hand-ported functions. Foundation only, nonisolated.
        .target(name: "StillburnRules"),
        // The server contract and the HTTP client. Foundation only, nonisolated.
        .target(name: "StillburnWire", dependencies: ["StillburnRules"]),
        // The Stage, the clocks, the ported scripts, phone storage, outbox, reconcile. No SwiftUI.
        .target(name: "StillburnFlow", dependencies: ["StillburnRules", "StillburnWire"], swiftSettings: main),
        // SwiftUI: root, theme, primitives, scenes, effects, gesture models, platform adapters.
        .target(
            name: "StillburnKit",
            dependencies: ["StillburnFlow"],
            exclude: ["Resources/guardians.json"],
            resources: [.copy("Resources/Fonts"), .copy("Resources/Plates"), .process("Resources/Art")],
            swiftSettings: main
        ),
        // Walk runner, tape and fake server, fake purchases, memory stores, checks.
        .target(name: "StillburnTestSupport", dependencies: ["StillburnFlow"], swiftSettings: main),
        .executableTarget(name: "StillburnWalk", dependencies: ["StillburnFlow", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnDesk", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
        .executableTarget(name: "StillburnParity", dependencies: ["StillburnRules"]),
        .testTarget(name: "StillburnRulesTests", dependencies: ["StillburnRules"], resources: [.copy("Fixtures")]),
        .testTarget(name: "StillburnWireTests", dependencies: ["StillburnWire", "StillburnTestSupport"],
                    resources: [.copy("Contract")], swiftSettings: main),
        .testTarget(name: "StillburnFlowTests", dependencies: ["StillburnFlow", "StillburnTestSupport"],
                    resources: [.copy("Walks")], swiftSettings: main),
        .testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit", "StillburnTestSupport"], swiftSettings: main),
    ],
    // Swift 5 language mode (critic R1): the brief's rule, and the app target is SWIFT_VERSION 5.0 too.
    // Default isolation and NonisolatedNonsendingByDefault work in this mode (probe-contracts/).
    swiftLanguageModes: [.v5]
)
