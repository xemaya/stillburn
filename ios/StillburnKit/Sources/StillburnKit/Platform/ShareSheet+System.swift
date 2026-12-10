// The share sheet's platform switch (D; architecture.md 3.12, R11, R16; S0 review D6). iOS presents
// Platform/iOS/ShareController.swift (UIActivityViewController with the PNG) and answers its completion; macOS (Desk,
// snapshots) writes the PNG to a temporary folder and answers true. Primitives/ShareSheet.swift draws SystemShare, so
// the `#if os(iOS)` stays in Platform/. S0 stub: D writes both platforms.

import SwiftUI

#if os(iOS)
struct SystemShare: View {
    let png: Data
    let done: (Bool) -> Void

    var body: Never { fatalError("stream D") }
}
#else
struct SystemShare: View {
    let png: Data
    let done: (Bool) -> Void

    var body: Never { fatalError("stream D") }
}
#endif
