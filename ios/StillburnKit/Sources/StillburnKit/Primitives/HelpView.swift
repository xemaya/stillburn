// HelpView (D; architecture.md 3.12, map-look 2.8, 3.20): help.js helpLines. The crisis page stages its parts one item
// each (HelpBox.parts): the title is MetaView's, the word and the danger line KeepingSheet's, and the rows and the page
// link are drawn here. The Privacy & help sheet stages keeping.js's helpView, `div.help.helpbox`, as one item: the
// same parts in a column 18 apart, drawn here as the sheet's CSS has them (`.sheet h1` keeps its 4 below and `.sheet p`
// is the sheet's 14.5, both written after `.help`'s). A row (`.help a`) is a card: a pearl .3 border, radius 12,
// padding 16 x 18; what she taps in Inter 16 at the left, who answers in mono 11 at the right. The page link
// (`a.more`) is underlined Inter 14, pearl-dim, 41 tall. Each opens with `\.stageActions.open`: a row its own href as
// copy.js writes it (help.js: `h('a', { href })`), so a text line keeps its body (`sms:741741?&body=HOME`).

import SwiftUI
import StillburnRules
import StillburnFlow

struct HelpView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.stageActions) private var actions
    @Environment(\.access) private var access

    var body: some View {
        switch item.content {
        case .helpLines(let box):
            VStack(alignment: .leading, spacing: 18) {
                ForEach(box.parts.indices, id: \.self) { i in
                    part(box.parts[i])
                        .part(item.id, "part\(i)")
                        .padding(.bottom, Self.margin(box.parts[i]))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .helpLine(let line):
            row(line)
        case .helpMore(let text):
            more(text)
        default:
            EmptyView()
        }
    }

    /// One of the box's parts, as the sheet draws it.
    @ViewBuilder private func part(_ c: Content) -> some View {
        switch c {
        case .title(let text):
            RoleText(text: text, role: .sheetTitle, align: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        case .para(let text):
            RoleText(text: text, role: .sheetPara, align: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .helpLine(let line):
            row(line)
        case .helpMore(let text):
            more(text)
        default:
            EmptyView()
        }
    }

    /// The margin below a part, outside its box: `.sheet h1`'s 4.
    static func margin(_ c: Content) -> Double {
        if case .title = c { return 4 }
        return 0
    }

    private func row(_ line: HelpLine) -> some View {
        Button { actions.open(Self.target(line)) } label: {
            // `justify-content: space-between; gap: 12px`: one gap between the two, the rest of the room between them.
            HStack(alignment: .center, spacing: 12) {
                RoleText(text: line.what, role: .helpLink, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RoleText(text: line.service, role: .helpService, color: Palette.faint(access), align: .trailing)
                    .fixedSize()
            }
            .padding(.vertical, 17)      // 16 and the 1 pt border
            .padding(.horizontal, 19)
            .frame(maxWidth: .infinity)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line30, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isLink)
    }

    private func more(_ text: String) -> some View {
        Button { actions.open(.crisisPage) } label: {
            RoleText(text: text, role: .helpMore, color: Palette.pearlDim, align: .leading)
                .fixedSize()
                .overlay(alignment: .bottom) { Rectangle().fill(Palette.pearlDim).frame(height: 1).offset(y: 4) }
                .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isLink)
    }

    /// Where a row goes: its href as written (S0 review A1; map-requirements: "the `tel:` and `sms:` URLs exactly as
    /// `copy.js` writes them"). Rebuilt from digits, a text line lost its keyword (the review of 2026-12-10, item 4).
    static func target(_ line: HelpLine) -> LinkTarget {
        .href(line.href)
    }
}
