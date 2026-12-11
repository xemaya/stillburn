// The share sheet for `Ask.keep` (D; architecture.md 3.12, R11). iOS: UIActivityViewController with the PNG,
// answering `.kept(completed)`. macOS (Desk, snapshots): writes the PNG to a temporary folder and answers
// `.kept(true)`. The platform switch is SystemShare, in Platform/ShareSheet+System.swift (S0 review D6). KeepShare
// presents it for the stage as soon as a keep prompt is posted (StageFrame draws one).

import SwiftUI
import StillburnFlow

public struct ShareSheet: View {
    let png: Data
    let done: (Bool) -> Void

    public init(png: Data, done: @escaping (Bool) -> Void) {
        self.png = png
        self.done = done
    }

    public var body: some View { SystemShare(png: png, done: done) }
}

/// The mark's share sheet, presented as soon as a `.keep(mark:)` prompt is posted, once per prompt: mark.js calls
/// navigator.share inside the Save click, so one tap answers the script's choose and the sheet follows (the review of
/// 2026-12-10, item 1: it opened only on a second tap, and a tap on Next meanwhile answered "not kept"). It answers
/// kept or not from the sheet; with no picture to give it answers not kept at once, so the loop never waits on a
/// prompt nothing can answer. Live only: in snapshots and replays the walk answers. Each new prompt (the loop asks again
/// after a cancel) gets a fresh sheet.
struct KeepShare: View {
    let stage: Stage
    @Environment(\.renderMode) private var mode
    @State private var sharing: Sharing?

    struct Sharing: Equatable {
        let png: Data
        let prompt: PromptID
    }

    var body: some View {
        let open = mode == .live ? Self.prompt(stage)?.id : nil
        Color.clear
            .frame(width: 0, height: 0)
            .background {
                if let s = sharing {
                    ShareSheet(png: s.png) { done in
                        guard sharing?.prompt == s.prompt else { return }
                        stage.answer(s.prompt, .kept(done))
                        sharing = nil
                    }
                    .id(s.prompt)
                }
            }
            .onChange(of: open, initial: true) { _, id in
                guard let id, sharing?.prompt != id, let p = stage.prompts.first(where: { $0.id == id }) else { return }
                if let png = Self.picture(p, stage) {
                    sharing = Sharing(png: png, prompt: id)
                } else {
                    stage.answer(id, .kept(false))
                }
            }
    }

    /// The newest open keep prompt.
    static func prompt(_ stage: Stage) -> Prompt? {
        stage.prompts.last { if case .keep = $0.ask { return true } else { return false } }
    }

    /// The picture a keep prompt gives: its mark, painted (E's MarkImage, 1080 x 1620); nil when its item is no mark.
    static func picture(_ p: Prompt, _ stage: Stage) -> Data? {
        guard case .keep(let id) = p.ask, let it = stage.item(id), case .mark(let glyph, _) = it.content else { return nil }
        return MarkImage.png(glyph)
    }
}
