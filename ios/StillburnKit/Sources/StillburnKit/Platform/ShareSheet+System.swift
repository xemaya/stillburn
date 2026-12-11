// The share sheet's platform switch (D; architecture.md 3.12, R11, R16; S0 review D6). iOS presents
// Platform/iOS/ShareController.swift (UIActivityViewController with the PNG) and answers its completion; macOS (Desk,
// snapshots) writes the PNG to a temporary folder and answers true. Primitives/ShareSheet.swift draws SystemShare, so
// the `#if os(iOS)` stays in Platform/.

import SwiftUI

/// The file the mark is shared as.
enum MarkFile {
    static let name = "Stillburn mark.png"
}

#if os(iOS)
struct SystemShare: View {
    let png: Data
    let done: (Bool) -> Void
    @State private var opened = false

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                guard !opened else { return }
                opened = true
                ShareController().present(png: png, name: MarkFile.name, done: done)
            }
    }
}
#else
struct SystemShare: View {
    let png: Data
    let done: (Bool) -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stillburn-share", isDirectory: true)
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try? png.write(to: folder.appendingPathComponent(MarkFile.name), options: .atomic)
                done(true)
            }
    }
}
#endif
