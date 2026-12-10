// KeepingSheet (D; architecture.md 3.12, map-look 2.9; R7): the Privacy & help sheet's paragraphs (Inter 300 14.5 /
// 1.55, pearl, at the left) and its status line (pearl, at least 1.5em, a live region that says what failed). On the
// notice's page a plain paragraph is its foot (Inter 13 / 1.5, pearl-dim).

import SwiftUI
import StillburnFlow

struct KeepingSheet: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.place) private var place

    var body: some View {
        switch item.content {
        case .para(let text):
            if place.noticeRest {
                RoleText(text: text, role: .noticeFoot, color: Palette.pearlDim, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                RoleText(text: text, role: .sheetPara, align: place.family.left ? .leading : .center)
                    .frame(maxWidth: .infinity, alignment: place.family.left ? .leading : .center)
            }
        case .status(let text):
            RoleText(text: text, role: .sheetPara, align: .leading)
                .frame(maxWidth: .infinity, minHeight: 14.5 * 1.5, alignment: .topLeading)
                .accessibilityAddTraits(.updatesFrequently)
        default:
            EmptyView()
        }
    }
}
