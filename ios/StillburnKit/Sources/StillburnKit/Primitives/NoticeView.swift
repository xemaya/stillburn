// NoticeView (D; architecture.md 3.12, map-look 2.10, 3.20): the AI notice before her words go to the model, in the two
// parts consent.js builds. The body (`.notice-body`): three paragraphs, Inter 300 14.5 / 1.55, 12 apart. The rest
// (`.notice-rest`, 10 apart): the two agreements, `.tick` buttons with a 1 pt pearl .22 border (on: .5 and a .03 fill),
// radius 12, padding 14 x 16, an 18 pt ring 2 down from the top that fills cinnabar with a 6 pt paper dot when on, and
// the words at the left (Inter 14 / 1.5); the legal links; the row (`.notice .row`: 6 further down, one under another,
// 4 apart, Agree bordered and "Keep my words here" quiet without side padding); and the foot (Inter 13 / 1.5,
// pearl-dim). "This page is read, not felt. Nothing on it is faint." The ticks live in Drafts under the rest's id until
// Agree gives them, and Agree opens only once both are on (consent.js update).

import SwiftUI
import StillburnRules
import StillburnFlow

struct NoticeView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.drafts) private var drafts

    var body: some View {
        switch item.content {
        case .notice(let spec):
            VStack(alignment: .leading, spacing: 12) {
                ForEach(spec.paragraphs.indices, id: \.self) { i in
                    RoleText(text: spec.paragraphs[i], role: .sheetPara, align: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .noticeRest(let ticks, let links, let buttons, let foot):
            // A part the rest does not have takes no room and no gap (the controls sheet shows the ticks alone).
            VStack(alignment: .leading, spacing: 10) {
                ForEach(ticks.indices, id: \.self) { i in
                    tick(ticks[i], i).part(item.id, "tick\(i)")
                }
                if !links.isEmpty {
                    LinkRow(links: links.indices.map { LinkSpec(label: links[$0], target: Self.legal($0)) })
                        .part(item.id, "links")
                }
                if !buttons.isEmpty {
                    row(buttons, agreements: ticks.count)
                        .part(item.id, "row")
                        .padding(.top, 6)
                }
                if !foot.isEmpty {
                    RoleText(text: foot, role: .noticeFoot, color: Palette.pearlDim, align: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .part(item.id, "foot")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            EmptyView()
        }
    }

    /// consent.js legalLinks, in its order: the privacy notice, health data, the terms.
    static func legal(_ i: Int) -> LinkTarget {
        let order: [LinkTarget] = [.privacy, .healthData, .terms]
        return order[min(max(i, 0), order.count - 1)]
    }

    // MARK: The agreements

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

    // MARK: The row

    /// Agree, then "Keep my words here". A prompt that holds the button answers with its place; otherwise the open
    /// notice prompt on this screen takes the agreements (Agree) or nothing (the quiet one), as Submit gives them.
    private func row(_ labels: [String], agreements: Int) -> some View {
        let submit = drafts.flatMap { Submit.bound(item, stage, drafts: $0) }
        let all = (drafts?.ticks[item.id]?.count ?? 0) >= agreements
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(labels.indices, id: \.self) { i in
                let quiet = i > 0
                Btn(spec: ButtonSpec(label: labels[i], quiet: quiet), disabled: quiet ? false : !all, flush: true) {
                    press(i, quiet: quiet, submit)
                }
            }
        }
    }

    private func press(_ i: Int, quiet: Bool, _ bound: Submit?) {
        let ref = ButtonRef(item: item.id, index: i)
        if let p = stage.prompts.last(where: { $0.buttons.contains(ref) }) {
            switch p.ask {
            case .clicked: stage.answer(p.id, .done)
            default: stage.answer(p.id, .index(p.buttons.firstIndex(of: ref) ?? 0))
            }
            return
        }
        guard let s = bound else { return }
        if quiet {
            if let r = s.nothing { stage.answer(s.prompt.id, r) }
        } else if let r = s.value(t: t) {
            stage.answer(s.prompt.id, r)
        }
    }
}
