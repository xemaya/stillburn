// ButtonsView (D; architecture.md 3.12, map-look 3.1, 3.2): one button, a `.row` (wraps, centred), a `.stack` (full
// width, 10 apart), the lamp room's `.answers` (290 wide, 8 apart) and the sheet's left buttons (one under another, 14
// apart). The notice's row is part of the notice's rest (NoticeView). A press answers the prompt the button belongs to
// (`choose` with its place, `clicked` with done) or, with none, gives the screen's form (Submit).

import SwiftUI
import StillburnRules
import StillburnFlow

struct ButtonsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.place) private var place
    @Environment(\.drafts) private var drafts
    @Environment(\.stageActions) private var actions
    @State private var sharing: Sharing?

    struct Sharing: Equatable {
        let png: Data
        let prompt: PromptID
    }

    var body: some View {
        if case .buttons(let g) = item.content {
            let shown = g.buttons.indices.filter { !item.hidden.contains($0) }
            Group {
                if g.buttons.allSatisfy(\.left) {
                    VStack(alignment: .leading, spacing: place.family.gap) { buttons(g, shown, stretch: false) }
                } else if g.stacked && place.slot == .below {
                    VStack(spacing: 8) { buttons(g, shown, stretch: true) }.frame(width: min(m.column, 290))
                } else if g.stacked {
                    VStack(spacing: 10) { buttons(g, shown, stretch: true) }.frame(maxWidth: .infinity)
                } else if shown.count == 1 {
                    buttons(g, shown, stretch: place.family.left)
                } else {
                    RowFlow { buttons(g, shown, stretch: false) }
                }
            }
            .background {
                if let s = sharing {
                    ShareSheet(png: s.png) { done in
                        stage.answer(s.prompt, .kept(done))
                        sharing = nil
                    }
                }
            }
        }
    }

    @ViewBuilder private func buttons(_ g: ButtonGroup, _ shown: [Int], stretch: Bool) -> some View {
        let submit = drafts.flatMap { Submit.bound(item, stage, drafts: $0) }
        let own = Set(stage.prompts.flatMap(\.buttons).filter { $0.item == item.id }.map(\.index))
        ForEach(shown, id: \.self) { i in
            let spec = g.buttons[i]
            let bound = !own.contains(i) ? submit : nil
            Btn(spec: spec, stretch: stretch, disabled: bound.map { spec.quiet ? false : $0.value(t: t) == nil }) {
                press(i, spec, bound)
            }
        }
    }

    private func press(_ i: Int, _ spec: ButtonSpec, _ bound: Submit?) {
        let ref = ButtonRef(item: item.id, index: i)
        if let p = stage.prompts.last(where: { $0.buttons.contains(ref) }) {
            switch p.ask {
            case .clicked: stage.answer(p.id, .done)
            default: stage.answer(p.id, .index(p.buttons.firstIndex(of: ref) ?? 0))
            }
            return
        }
        // No prompt owns it: a button tagged to open a sheet goes to the chrome (the resting lamp's mark again).
        if spec.opens == .mark {
            actions.openMark()
            return
        }
        guard let s = bound else { return }
        if spec.quiet {
            if let r = s.nothing { stage.answer(s.prompt.id, r) }
            return
        }
        if case .keep = s.prompt.ask, let mark = s.target, case .mark(let glyph, _) = mark.content {
            if let png = MarkImage.png(glyph) { sharing = Sharing(png: png, prompt: s.prompt.id) }
            return
        }
        if let r = s.value(t: t) { stage.answer(s.prompt.id, r) }
    }
}
