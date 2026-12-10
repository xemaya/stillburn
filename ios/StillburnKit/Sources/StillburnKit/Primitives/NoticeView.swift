// NoticeView (D; architecture.md 3.12, map-look 2.10, 3.20): the AI notice before her words go to the model. Its
// three paragraphs (Inter 300 14.5 / 1.55, 12 apart), then, 18 below, the two agreements: `.tick` buttons with a 1 pt
// pearl .22 border (on: .5 and a .03 fill), radius 12, padding 14 x 16, an 18 pt ring 2 down from the top that fills
// cinnabar with a 6 pt paper dot when on, and the words at the left (Inter 14 / 1.5), 10 apart. "This page is read,
// not felt. Nothing on it is faint." The ticks live in Drafts until Agree gives them.

import SwiftUI
import StillburnRules
import StillburnFlow

struct NoticeView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.drafts) private var drafts

    var body: some View {
        if case .notice(let spec) = item.content {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(spec.paragraphs.indices, id: \.self) { i in
                        RoleText(text: spec.paragraphs[i], role: .sheetPara, align: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(spec.ticks.indices, id: \.self) { i in tick(spec.ticks[i], i) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func on(_ i: Int) -> Bool { drafts?.ticks[item.id]?.contains(i) ?? false }

    private func tick(_ text: String, _ i: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        let lit = on(i)
        return Button {
            guard let d = drafts else { return }
            var set = d.ticks[item.id] ?? []
            if set.contains(i) { set.remove(i) } else { set.insert(i) }
            d.ticks[item.id] = set
        } label: {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle().fill(lit ? Palette.cinnabar : Color.clear)
                    Circle().strokeBorder(lit ? Palette.cinnabar : Palette.tickRing, lineWidth: 1)
                    if lit { Circle().fill(Palette.paper).frame(width: 6, height: 6) }
                }
                .frame(width: 18, height: 18)
                .padding(.top, 2)
                RoleText(text: text, role: .tick, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 15)      // 14 and the 1 pt border
            .padding(.horizontal, 17)
            .background(shape.fill(lit ? Palette.tickFill : Color.clear))
            .overlay(shape.strokeBorder(lit ? Palette.tickOn : Palette.tickBorder, lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}
