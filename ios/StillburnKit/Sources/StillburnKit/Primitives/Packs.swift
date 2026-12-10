// PacksView (D; architecture.md 3.12, map-look 3.20): the packs side by side, 12 apart, each at most 150 wide: a hair
// border, radius 10, padding 16 x 12, the name (Cormorant 20) over its line (a note), 6 apart, and the App Store's
// price when it is known. Under an open buy prompt a pack is a button: it buys through `\.stageActions.buy` and
// answers `.bought` with what the App Store said (S0 review C2, D2). On the web the packs are only shown.

import SwiftUI
import StillburnRules
import StillburnFlow

struct PacksView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.stageActions) private var actions
    @Environment(\.access) private var access
    @State private var buying = false

    var body: some View {
        if case .packs(let packs) = item.content {
            HStack(alignment: .top, spacing: 12) {
                ForEach(packs.indices, id: \.self) { i in
                    Button { buy(packs[i]) } label: { pack(packs[i]) }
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

    private func pack(_ p: PackOffer) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            RoleText(text: p.title, role: .packName, align: .leading)
            RoleText(text: p.line, role: .note, color: Palette.faint(access), align: .leading)
            if let price = p.displayPrice {
                RoleText(text: price, role: .meta, color: Palette.pearlDim, align: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.vertical, 17)      // 16 and the 1 pt border
        .padding(.horizontal, 13)
        .frame(maxWidth: 150)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.hairline(access), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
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
