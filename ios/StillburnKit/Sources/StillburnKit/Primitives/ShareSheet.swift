// The share sheet for `Ask.keep` (D; architecture.md 3.12, R11). iOS: UIActivityViewController with the PNG,
// answering `.kept(completed)`. macOS (Desk, snapshots): writes the PNG to a temporary folder and answers
// `.kept(true)`. The platform switch is SystemShare, in Platform/ShareSheet+System.swift (S0 review D6).

import SwiftUI

public struct ShareSheet: View {
    let png: Data
    let done: (Bool) -> Void

    public init(png: Data, done: @escaping (Bool) -> Void) {
        self.png = png
        self.done = done
    }

    public var body: some View { SystemShare(png: png, done: done) }
}
