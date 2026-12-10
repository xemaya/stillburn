// swift-tools-version: 6.2
// Probe: what ImageRenderer draws on macOS 14+ under the CLT (Canvas, filters, fonts, TimelineView, platform controls), plus Vision OCR.
import PackageDescription
let package = Package(
    name: "ProbeRender",
    platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "Render", resources: [.copy("Res")],
                                swiftSettings: [.defaultIsolation(MainActor.self)])],
    swiftLanguageModes: [.v5]
)
