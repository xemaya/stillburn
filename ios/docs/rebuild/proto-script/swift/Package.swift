// swift-tools-version: 6.0
import PackageDescription

// Throwaway prototype for design-script.md: proves the Stage + script + virtual-clock idea
// compiles under Swift 6 with the Command Line Tools and the 26.5 SDK, and that a scripted
// run can be rendered headlessly to PNG.
let package = Package(
    name: "ScriptProto",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "Flow"),
        .target(name: "StageUI", dependencies: ["Flow"]),
        .executableTarget(name: "proto-snap", dependencies: ["Flow", "StageUI"]),
        .testTarget(name: "FlowTests", dependencies: ["Flow"]),
    ],
    swiftLanguageModes: [.v6]
)
