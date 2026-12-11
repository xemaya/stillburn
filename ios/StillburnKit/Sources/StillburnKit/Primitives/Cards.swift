// CardsView (D; architecture.md 3.12, map-look 3.12): the shadow cards, full width, 10 apart. Each is Cormorant 22 /
// 1.2 at the left, padding 17 x 20, a hair border, radius 14, a near-clear fill. The chosen card lights (a warm .7
// border and its glow) and the others fade to 0 over .6 s; once the script hides them they leave the column.

import SwiftUI
import StillburnRules
import StillburnFlow

struct CardsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access

    var body: some View {
        if case .cards(let cards) = item.content {
            VStack(spacing: 10) {
                ForEach(cards.indices.filter { !item.hidden.contains($0) }, id: \.self) { i in
                    Button { choose(i) } label: { card(cards[i], i) }
                        .buttonStyle(.plain)
                        .opacity(faded(i))
                        .accessibilityLabel(Text(verbatim: cards[i].label))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func faded(_ i: Int) -> Double {
        guard let at = item.flags[.chosen], let picked = item.picked, picked != i else { return 1 }
        return 1 - Transition.rise(from: at, t: t, ms: Tempo.card)
    }

    private func card(_ c: Card, _ i: Int) -> some View {
        let on = item.picked == i ? Transition.rise(from: item.flags[.chosen] ?? item.flags[.on] ?? item.at, t: t, ms: 500) : 0
        let shape = RoundedRectangle(cornerRadius: 14)
        return RoleText(text: c.label, role: .card, align: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 18)     // 17 and the 1 pt border
            .padding(.horizontal, 21)
            .background(shape.fill(Palette.shadowCard))
            .overlay(shape.strokeBorder(Palette.hairline(access), lineWidth: 1).opacity(1 - on))
            .overlay(shape.strokeBorder(Palette.cardChosen, lineWidth: 1).opacity(on))
            .background(shape.fill(Palette.cardGlow).blur(radius: 15).opacity(on))
            .contentShape(shape)
    }

    private func choose(_ i: Int) {
        let ref = ButtonRef(item: item.id, index: i)
        guard let p = stage.prompts.last(where: { $0.buttons.contains(ref) }) else { return }
        stage.answer(p.id, .index(p.buttons.firstIndex(of: ref) ?? i))
    }
}
