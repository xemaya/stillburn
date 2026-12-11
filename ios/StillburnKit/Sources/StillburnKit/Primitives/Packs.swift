// PacksView (D; architecture.md 3.12, map-look 3.20): the packs side by side, 12 apart, each at most 150 wide: a hair
// border, radius 10, padding 16 x 12, the name (Cormorant 20) over its line (a note, pearl-faint), 6 apart, and the
// App Store's price when it is known, all centred: `.pack` sets no text-align, so the screen's `text-align: center`
// reaches them (refs 20-paywall, 43-shop). Under an open buy prompt a pack is a button: it buys through
// `\.stageActions.buy` and answers `.bought` with what the App Store said (S0 review C2, D2). On the web the packs are
// only shown.

import SwiftUI
import StillburnRules
import StillburnFlow

struct PacksView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.stageActions) private var actions
    @State private var buying = false

    var body: some View {
        if case .packs(let packs) = item.content {
            HStack(alignment: .top, spacing: 12) {
                ForEach(packs.indices, id: \.self) { i in
                    Button { buy(packs[i]) } label: { PackFace(offer: packs[i], item: item.id, index: i) }
                        .buttonStyle(.plain)
                        .disabled(prompt == nil || buying)
                        .accessibilityLabel(Text(verbatim: [packs[i].title, packs[i].line, packs[i].displayPrice ?? ""].joined(separator: ", ")))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var prompt: Prompt? {
        stage.prompts.last { if case .buy(let packs) = $0.ask { return packs == item.id } else { return false } }
    }

    private func buy(_ p: PackOffer) {
        guard let prompt, !buying else { return }
        buying = true
        Task {
            let outcome = await actions.buy(p.product)
            stage.answer(prompt.id, .bought(outcome))
            buying = false
        }
    }
}

/// One pack as `.pack` draws it, the label of PacksView's button. A view of its own so that the layout tests can draw it
/// alone and read where its name and its line sit (parts `name<i>` and `line<i>` of the packs item): a part inside a
/// button's label does not reach past the button.
struct PackFace: View {
    let offer: PackOffer
    /// The packs item, and this pack's place in it.
    let item: Int
    let index: Int

    @Environment(\.access) private var access

    var body: some View {
        VStack(alignment: .center, spacing: 6) {
            RoleText(text: offer.title, role: .packName).part(item, "name\(index)")
            RoleText(text: offer.line, role: .note, color: Palette.faint(access)).part(item, "line\(index)")
            if let price = offer.displayPrice {
                RoleText(text: price, role: .meta, color: Palette.pearlDim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.vertical, 17)      // 16 and the 1 pt border
        .padding(.horizontal, 13)
        .frame(maxWidth: 150)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.hairline(access), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}
