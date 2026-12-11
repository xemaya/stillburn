// S0's stand-in for a content whose view its owner has not written yet (S0 review D1): E's scene stubs draw it until
// E lands. D sizes it to the web's footprint of that content (map-look 2, the reference layouts), so the screens
// around it are laid out where the web lays them out before E's views exist, and keeps S0's plain button per choice so
// Desk can be driven.

import SwiftUI
import StillburnRules
import StillburnFlow

struct Placeholder: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.place) private var place

    var body: some View {
        let size = Self.footprint(item, place: place, m)
        ZStack {
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(Palette.hair, lineWidth: 1)
            VStack(spacing: 6) {
                Text(verbatim: item.content.signature)
                    .font(Faces.mono(9))
                    .foregroundStyle(Palette.pearlFaint)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                ForEach(choices, id: \.index) { c in
                    Button { stage.answer(c.prompt, c.reply) } label: {
                        Text(verbatim: c.label).font(Faces.mono(9)).foregroundStyle(Palette.pearl)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
        }
        .frame(width: size.width, height: size.height)
        .opacity(t >= (item.showAt ?? item.at) ? 1 : 0)
    }

    /// The web's box for each of E's contents, in points.
    static func footprint(_ item: Item, place: Place, _ m: Metrics) -> CGSize {
        switch item.content {
        case .orb: return place.kind == .night ? CGSize(width: 150, height: 150) : CGSize(width: 190, height: 190)
        case .nights: return CGSize(width: 127, height: 7)
        case .seal(let s): return s.small ? CGSize(width: 64, height: 64) : CGSize(width: 134, height: 134)
        case .hexagram(let h): return h.large ? CGSize(width: 86, height: 87) : CGSize(width: 46, height: 49)
        case .ring: return CGSize(width: m.ring, height: m.ring + 4)   // the inline svg's baseline adds 4 below
        case .plate, .homeCard:
            let w = item.flags[.small] != nil ? m.plateSmall : m.plate
            return CGSize(width: w, height: (w / Metrics.plateAspect * 10).rounded() / 10)
        case .paper(let p):
            // `.paperline`: padding 24 x 22, a 1 pt border, 22 / 1.35 a line, at most 330 wide.
            let w = min(m.column, 330)
            let lines = p.lines.reduce(0) { $0 + max(1, Int(ceil(Double($1.count) / 28))) }
            return CGSize(width: w, height: Double(lines) * 29.7 + 50)
        case .knot: return CGSize(width: 240, height: 240)
        case .lights: return CGSize(width: 220, height: 220)
        case .mark: return CGSize(width: m.markWidth, height: (m.markWidth / Metrics.markAspect * 10).rounded() / 10)
        case .giftWords(let lines, _):
            // `.giftwords`: its lines (wrapped at 24, the vow's at 26) Cormorant 21 / 1.35, 2 apart.
            let n = max(1, lines.count)
            return CGSize(width: 240, height: Double(n) * 28.35 + Double(n - 1) * 2)
        default: return CGSize(width: m.column, height: 44)
        }
    }

    /// A `clicked` prompt is answered `.done`, a `choose` with the button's place among the prompt's buttons.
    private var choices: [(index: Int, label: String, prompt: PromptID, reply: Reply)] {
        guard let p = stage.prompt(for: item) else { return [] }
        return p.buttons.enumerated().compactMap { k, ref in
            guard ref.item == item.id, !item.hidden.contains(ref.index), let label = item.content.buttonLabel(ref.index) else { return nil }
            let reply: Reply
            if case .clicked = p.ask { reply = .done } else { reply = .index(k) }
            return (index: ref.index, label: label, prompt: p.id, reply: reply)
        }
    }
}
