// HelpView (D; architecture.md 3.12, map-look 2.8, 3.20): help.js helpLines: the title, a word, the lines where she
// is, what to do in danger, and the public page with every country's lines. Everything at the left and full width,
// 18 apart: the title (Cormorant 500 31 / 1.15), the word (Inter 15 / 1.55), each line a card (a pearl .3 border,
// radius 12, padding 16 x 18; what she taps in Inter 16 at the left, who answers in mono 11 at the right), and an
// underlined "Lines in other countries" (Inter 14, pearl-dim, 41 tall). Each opens with `\.stageActions.open`.
// In the sheet the word is the softer one (keeping.js helpView).

import SwiftUI
import StillburnRules
import StillburnFlow

struct HelpView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.stageActions) private var actions
    @Environment(\.place) private var place
    @Environment(\.access) private var access

    var body: some View {
        if case .helpLines(_, let lines, let emergency) = item.content {
            VStack(alignment: .leading, spacing: 18) {
                RoleText(text: HelpWords.title, role: .sheetTitle, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                RoleText(text: place.sheet != nil ? HelpWords.sheetBody : HelpWords.body, role: .helpPara, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(lines.indices, id: \.self) { i in
                    line(lines[i].what, lines[i].service, Self.target(lines[i].href))
                }
                if let first = emergency.first {
                    RoleText(text: HelpWords.danger, role: .helpPara, align: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    line("Call " + emergency.joined(separator: " or "), HelpWords.emergencyName, .call(first))
                } else {
                    RoleText(text: HelpWords.dangerElsewhere, role: .helpPara, align: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button { actions.open(.crisisPage) } label: {
                    RoleText(text: HelpWords.everywhere, role: .helpMore, color: Palette.pearlDim, align: .leading)
                        .fixedSize()
                        .overlay(alignment: .bottom) { Rectangle().fill(Palette.pearlDim).frame(height: 1).offset(y: 4) }
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func line(_ what: String, _ who: String, _ target: LinkTarget) -> some View {
        Button { actions.open(target) } label: {
            // `justify-content: space-between; gap: 12px`: one gap between the two, the rest of the room between them.
            HStack(alignment: .center, spacing: 12) {
                RoleText(text: what, role: .helpLink, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RoleText(text: who, role: .helpService, color: Palette.faint(access), align: .trailing)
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

    /// The web's href as a link target: `tel:` calls, `sms:` texts, anything else is the help directory.
    static func target(_ href: String) -> LinkTarget {
        if href.hasPrefix("tel:") { return .call(String(href.dropFirst(4))) }
        if href.hasPrefix("sms:") { return .text(String(href.dropFirst(4))) }
        return .helpDirectory
    }
}

/// copy.js CRISIS and KEEPING.helpBody, as helpLines draws them: copied from web/js/copy.js on 2026-12-10, as S0's
/// placeholders are; A's generated CRISIS and KEEPING replace them.
enum HelpWords {
    static let title = "You don't have to carry this alone tonight."
    static let body = "What you wrote sounds heavier than a lamp can hold. Please reach someone now. They are there all night."
    static let sheetBody = "If tonight is heavier than a lamp can hold, reach someone now. They are there all night."
    static let emergencyName = "Emergency"
    static let danger = "If you are in danger right now:"
    static let dangerElsewhere = "If you are in danger right now, call your local emergency number."
    static let everywhere = "Lines in other countries"
}
