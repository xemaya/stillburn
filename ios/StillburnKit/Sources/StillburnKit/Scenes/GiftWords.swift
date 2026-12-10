// GiftWords (E; architecture.md 3.12, map-look 3.19): her words, a centred column of lines 2 apart, Cormorant 21 /
// 1.35, never wrapped: a gift broken at about 24 characters (lamp.js wrap), the vow (`dim`) at 26 in pearl-dim. They
// leave by turning to light: from a `.dissolve` post on this item each line goes as its dots set off (the style's
// stagger apart). The words live here only as long as the item does: never stored, logged or sent (privacySensitive).

import SwiftUI
import StillburnFlow

struct GiftWords: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    /// The dissolve, once seen: the queue lets the post go when its time is up, and the words must stay gone.
    @State private var memory = GiftMemory()

    var body: some View {
        let dim = item.flags[.dim] != nil
        var text = ""
        if case .giftWords(let s) = item.content { text = s }
        let lines = GiftLook.lines(text, width: dim ? 26 : 24)
        if let post = GiftLook.dissolve(stage: stage, item: item, t: t) { memory.seen = post }
        let shown = item.showAt.map { Ease.css(Since.k(t, from: $0, ms: 1100)) } ?? 1
        return VStack(spacing: 2) {
            ForEach(lines.indices, id: \.self) { i in
                Text(verbatim: lines[i])
                    .font(Faces.cormorant(21))
                    .foregroundStyle(dim ? Palette.pearlDim : Palette.pearl)
                    .fixedSize()
                    .frame(height: 21 * 1.35)
                    .opacity(memory.gone(line: i, t: t) ? 0 : 1)
            }
        }
        .opacity(shown)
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
    /// lamp.js wrap(text, n); lines she broke herself stay as they are.
    static func lines(_ text: String, width n: Int) -> [String] {
        if text.contains("\n") { return text.split(separator: "\n").map(String.init) }
        var out: [String] = []
        var line = ""
        for w in text.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            if !line.isEmpty && line.count + 1 + w.count > n {
                out.append(line)
                line = w
            } else {
                line = line.isEmpty ? w : line + " " + w
            }
        }
        if !line.isEmpty { out.append(line) }
        return out
    }

    /// The latest dissolve of this item posted by `t`: when, and the stagger between its lines.
    static func dissolve(stage: Stage, item: Item, t: StageMS) -> (at: StageMS, stagger: StageMS)? {
        for post in stage.fx.posted.reversed() where post.at <= t {
            if case .dissolve(let i, _, _, _, let style) = post.fx, i == item.id { return (post.at, style.stagger) }
        }
        return nil
    }
}
