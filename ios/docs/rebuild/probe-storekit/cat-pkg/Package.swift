// swift-tools-version: 6.2
import PackageDescription
let package = Package(name: "CatProbe", platforms: [.iOS(.v17), .macOS(.v14), .macCatalyst(.v17)],
    targets: [.target(name: "Lib", swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v5])
