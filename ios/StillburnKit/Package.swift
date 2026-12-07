// swift-tools-version: 6.0
import PackageDescription

// All of Stillburn's logic and UI lives here so it can be compiled and tested
// with `swift build` / `swift test` on macOS. The iOS app target is a thin shell.
let package = Package(
    name: "StillburnKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StillburnKit", targets: ["StillburnKit"])
    ],
    targets: [
        .target(name: "StillburnKit", resources: [.process("Resources")]),
        .executableTarget(name: "StillburnSnapshots", dependencies: ["StillburnKit"]),
        .testTarget(name: "StillburnKitTests", dependencies: ["StillburnKit"])
    ],
    swiftLanguageModes: [.v5]
)
