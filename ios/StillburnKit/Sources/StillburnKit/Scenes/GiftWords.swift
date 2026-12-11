// GiftWords (E; architecture.md 3.12, map-look 3.19): her words, a centred column of lines 2 apart, Cormorant 21 /
// 1.35, never wrapped here: the content carries the lines as lamp.js wraps them (24 for a gift, 26 for the vow's
// line), and the vow night's (`vow`, div.giftline.dim) are pearl-dim. The vow night's box is `.fade`: it comes in as
// any faded item does (the item's `fades` and `on`), not here. They leave by turning to light: from a `.dissolve` post
// on this item each line goes as its dots set off (the style's stagger apart). The words live here only as long as
// the item does: never stored, logged or sent (privacySensitive).

import SwiftUI
import StillburnFlow

struct GiftWords: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    /// The dissolve, once seen: the queue lets the post go when its time is up, and the words must stay gone.
    @State private var memory = GiftMemory()

    var body: some View {
        var lines: [String] = []
        var vow = false
        if case .giftWords(let l, let v) = item.content { lines = l; vow = v }
        if let post = GiftLook.dissolve(stage: stage, item: item, t: t) { memory.seen = post }
        return VStack(spacing: 2) {
            ForEach(lines.indices, id: \.self) { i in
                Text(verbatim: lines[i])
                    .font(Faces.cormorant(21))
                    .foregroundStyle(vow ? Palette.pearlDim : Palette.pearl)
                    .fixedSize()
                    .frame(height: 21 * 1.35)
                    .opacity(memory.gone(line: i, t: t) ? 0 : 1)
            }
        }
        .privacySensitive()
    }
}

/// A dissolve's time and stagger, kept once seen (a class: written while drawing, never observed).
final class GiftMemory {
    var seen: (at: StageMS, stagger: StageMS)?

    func gone(line i: Int, t: StageMS) -> Bool {
        guard let seen else { return false }
        return t >= seen.at + seen.stagger * Double(i)
    }
}

enum GiftLook {
    /// The latest dissolve of this item posted by `t`: when, and the stagger between its lines.
    static func dissolve(stage: Stage, item: Item, t: StageMS) -> (at: StageMS, stagger: StageMS)? {
        for post in stage.fx.posted.reversed() where post.at <= t {
            if case .dissolve(let i, _, _, _, let style) = post.fx, i == item.id { return (post.at, style.stagger) }
        }
        return nil
    }
}
