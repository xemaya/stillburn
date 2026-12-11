// LampView (E; architecture.md 3.12, map-look 3.8): the seven night dots under the lamp, 7 pt and 13 apart. Unlit: a
// 1 pt ring, pearl-faint. Lit: #FFF6E4 with a warm glow. With `gold` (the vow returned) the lit dots turn gold over
// .8 s. Read by the meta line beside them, so hidden from VoiceOver.

import SwiftUI
import StillburnFlow

struct LampView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        var lit = 0
        if case .nights(let n) = item.content { lit = n }
        let gold = Ease.css(Since.k(t, from: item.flags[.gold], ms: 800))
        return HStack(spacing: 13) {
            ForEach(0..<7, id: \.self) { i in
                if i < lit {
                    Circle()
                        .fill(Palette.mix(Palette.star, Palette.gold, gold))
                        .frame(width: 7, height: 7)
                        .shadow(color: Palette.mix(Palette.starGlow, Palette.gold, gold, opacity: 0.7 + 0.1 * gold), radius: 5)
                } else {
                    Circle()
                        .strokeBorder(Palette.pearlFaint, lineWidth: 1)
                        .frame(width: 7, height: 7)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
