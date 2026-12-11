// mark.js (C): the mark, a light-drawn sign for the day she walks in (doc 12 §3 and §11.1). The guardian's seed
// syllable in its seal at the top, the six lines of her lot in the middle, her star at the bottom, on one stroke of
// light. She traces it once, top to bottom, and keeps it as a picture. It comes with the lamp, is never sold on its
// own, and is never said to ward anything off.
//
// markOf, markOfLamp and the stamp are A's (Compose). drawMark and markImage paint a canvas: in the app the views draw
// the mark from the item's MarkGlyph (D's mark view, E's trace and its glow), and the share sheet builds the picture
// (D, E; deviation photos-add). What is left here is the order of things on screen, and the answers.

import Foundation
import StillburnRules

extension Flow {
    /// mark.js SEAL.y / H: where the seal sits in the mark's unit square (the flare when the trace is done).
    static let markSeal = Point2(x: 0.5, y: 74.0 / 470.0)

    // js: mark.js#giveMark e22a56a5
    /// Give the mark: she traces it once, top to bottom, and may keep it. `lampLit`: the lamp was already lit in the
    /// clearing, so she goes back to it rather than lighting it.
    public func giveMark(_ mark: MarkGlyph, lampLit: Bool = false) async throws {
        let el = try await screen()
        let v = say(el.main, MARK.give(mark.label), style: .small)
        let canvas = add(el.main, .mark(mark, traced: false))
        try await v.done
        let tip = hint(el.main, MARK.hint, delay: 1200)

        // Trace: her finger has to stay near the stroke and move down it, a little at a time (the view's trace). The
        // answer comes once it is lit to 0.97, or at the press when the flow runs fast. At the press the hint goes:
        // the web takes its `on` away, which the oracle does not write.
        _ = try await ask(.trace(mark: canvas.id)) { e in
            if case .down = e { tip.showAt = .infinity }
        }
        remove(tip)
        stage.fx.post(.flare(item: canvas.id, use: .mark, at: Self.markSeal))
        set(canvas, .lit)
        try await vanish(v.item, ms: 400)

        let d = say(el.main, MARK.done, style: .small, before: canvas)
        try await d.done
        let next = lampLit ? MARK.back : MARK.next
        let row = add(el.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.save), ButtonSpec(label: next, quiet: true)])))
        var saved = false
        while true {
            let pick = try await choose([(row.button(0), "save"), (row.button(1), "next")])
            if pick == "next" { break }
            saved = try await keep(canvas) || saved
            if saved {
                update(row, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.saved, disabled: true),
                                                               ButtonSpec(label: next, quiet: true)])))
            }
        }
        event(.mark(saved: saved))
        try await wait(200)
    }

    // js: mark.js#keep 9f5b50f0
    /// Keep the picture: the share sheet, where Save Image puts it in Photos. The view makes the picture (markImage) and
    /// answers whether it was kept; a cancelled sheet is false, as the web's AbortError.
    func keep(_ canvas: Item) async throws -> Bool {
        let r = try await ask(.keep(mark: canvas.id))
        guard case .kept(let kept) = r else { throw StageError.unexpected(r) }
        return kept
    }

    // js: mark.js#showMark 77abc852
    /// The mark again, opened from the lamp at rest: lit as she traced it, with its day, over the lamp. She may keep the
    /// picture, or go back to the lamp. A sheet over the parked screen, opened by the chrome (FlowHost.openMark), as the
    /// corner opens Privacy & help; one at a time (the web's `showing`: no other sheet open). Ended from outside (the
    /// sheet closed under it, or the run cancelled), it returns without touching the stage. Its look is mark.js's
    /// `div.sheet-in.mark-again` (centred); the oracle names it keeping, as every sheet (`sheet open keeping`).
    public func showMark(_ mark: MarkGlyph) async {
        guard stage.sheet == nil else { return }
        let sheet = stage.openSheet(.mark)
        add(sheet.main, .meta(mark.stamp, red: false))
        let canvas = add(sheet.main, .mark(mark, traced: true))
        let row = add(sheet.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.save), ButtonSpec(label: MARK.back, quiet: true)])))
        var saved = false
        do {
            while true {
                let pick = try await choose([(row.button(0), "save"), (row.button(1), "back")])
                if pick == "back" { break }
                saved = try await keep(canvas) || saved
                if saved {
                    update(row, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: MARK.saved, disabled: true),
                                                                   ButtonSpec(label: MARK.back, quiet: true)])))
                }
            }
            event(.markAgain(saved: saved))
            // The sheet starts to slide away now, and is gone 400 ms later.
            stage.leaveSheet()
            try await wait(400)
        } catch {
            return
        }
        stage.closeSheet()
    }
}
