// HexagramView (E; architecture.md 3.12, map-look 3.13): the lot's six lines, bottom line first. Whole lines run the
// width; broken ones are two 41 % bars; the moving line is cinnabar. Large in the sky (86 wide, lines 7 tall, 9
// apart), else small (46, 4, 5).
//
// What it reads: the content (lines, moving, large) and `revealAt`: line i grows from its centre and fades in over
// .7 s from revealAt[i] (the web adds `.on` one line every 420 ms); with no reveal times every line is shown. The
// caption beside it names the lot, so it is hidden from VoiceOver.

import SwiftUI
import StillburnFlow

struct HexagramView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        var spec = HexagramSpec(lines: [], moving: 0)
        if case .hexagram(let h) = item.content { spec = h }
        let size = spec.large ? (width: 86.0, thick: 7.0, gap: 9.0) : (width: 46.0, thick: 4.0, gap: 5.0)
        return VStack(spacing: size.gap) {
            ForEach((0..<6).reversed(), id: \.self) { i in
                let k = HexLook.shown(item, line: i, t: t)
                HexLook.line(whole: spec.lines.indices.contains(i) ? spec.lines[i] != 0 : true, moving: i + 1 == spec.moving,
                             width: size.width, thick: size.thick)
                    .scaleEffect(x: Ease.bezier(0.2, 0.8, 0.2, 1, k), y: 1)
                    .opacity(Ease.css(k))
            }
        }
        .accessibilityHidden(true)
    }
}

enum HexLook {
    /// How far line i has come in: 0...1.
    static func shown(_ item: Item, line i: Int, t: StageMS) -> Double {
        if item.revealAt.isEmpty { return 1 }
        guard item.revealAt.indices.contains(i) else { return 0 }
        return Since.k(t, from: item.revealAt[i], ms: 700)
    }

    @ViewBuilder
    static func line(whole: Bool, moving: Bool, width: Double, thick: Double) -> some View {
        let color = moving ? Palette.cinnabar : Palette.pearl
        let glow = moving ? Palette.cinnabar.opacity(0.5) : Palette.warm.opacity(0.35)
        let bar = RoundedRectangle(cornerRadius: 1).fill(color).shadow(color: glow, radius: 5)
        HStack(spacing: 0) {
            bar.frame(width: whole ? width : width * 0.41, height: thick)
            if !whole {
                Spacer(minLength: 0)
                bar.frame(width: width * 0.41, height: thick)
            }
        }
        .frame(width: width, height: thick)
    }
}
