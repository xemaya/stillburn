// LinksView (D; architecture.md 3.12, map-look 3.20): plain links in a wrapping row, 24 apart, from the left: mono
// 10.5, .2em, uppercase, pearl, a pearl .35 underline 5 below, padded 12 top and bottom. Each opens with
// `\.stageActions.open` (S0 review D2). Not named Links: StillburnFlow's protocol has that name (S0 review D5).

import SwiftUI
import StillburnRules
import StillburnFlow

struct LinksView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        if case .links(let links) = item.content { LinkRow(links: links) }
    }
}

/// The row itself: a `.links` item, and the notice's legal links (consent.js legalLinks, in NoticeView).
struct LinkRow: View {
    let links: [LinkSpec]

    @Environment(\.stageActions) private var actions

    var body: some View {
        RowFlow(spacing: 24, centred: false) {
            ForEach(links.indices, id: \.self) { i in
                Button { actions.open(links[i].target) } label: {
                    RoleText(text: links[i].label, role: .link)
                        .fixedSize()
                        .overlay(alignment: .bottom) { Rectangle().fill(Palette.linkLine).frame(height: 1).offset(y: 5) }
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
                .accessibilityLabel(Text(verbatim: links[i].label))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
