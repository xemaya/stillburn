// keeping.js (C): Privacy & help, a quiet sheet over whatever screen she is on, reached from a word in the top corner
// of the resting screens (the doors, the lamp at rest, the sanctuary). It says what is kept and where, lets her erase
// all of it (asked twice), lets her change her answer to the notice, links the privacy notice and the terms, and has
// someone to talk to tonight. Closing it leaves the screen under it as it was.
//
// The web's buttons each carry their own click listener; here each view waits on its buttons in one choose, in the
// order the web made them, and returns the view that comes next.

import Foundation
import StillburnRules
import StillburnWire

/// What a view of the sheet leads to: the buttons' answers, as a walk names them.
enum KeepingStep: String, Sendable {
    case main, forget, stop, read, help, close, back, no, yes, erased
}

extension Flow {
    // js: keeping.js#keepingEntry b26d0c6b
    /// The way in: a quiet word in the top corner of a resting screen. Its click is the chrome's: StageView ->
    /// AppModel.openMenu -> FlowHost.openMenu -> openKeeping.
    @discardableResult public func keepingEntry(_ el: Screen) -> Item {
        add(el.corner, .corner(KEEPING.entry))
    }

    // js: keeping.js#openKeeping c7f599ee
    /// The sheet: a ledger-tracked child run (FlowHost.openMenu starts it), one at a time. Ended from outside (the sheet
    /// closed under it, or the run cancelled), it returns without touching the stage.
    public func openKeeping() async {
        guard stage.sheet == nil else { return }
        let sheet = stage.openSheet(.keeping)
        do {
            var step = KeepingStep.main
            while true {
                switch step {
                case .main, .back, .no: step = try await mainView(sheet)
                case .read: step = try await noticeView(sheet)
                case .forget: step = try await forgetView(sheet)
                case .help: step = try await helpView(sheet)
                case .erased: return
                case .close, .stop, .yes:
                    // The sheet starts to slide away now, and is gone 400 ms later.
                    stage.leaveSheet()
                    try await wait(400)
                    stage.closeSheet()
                    return
                }
            }
        } catch {
            return
        }
    }

    // js: keeping.js#view c47eb2d5
    /// Clear the sheet and start a view at its top.
    func view(_ sheet: Screen) {
        stage.remove(sheet.items)
    }

    // js: keeping.js#button 053cc68e
    func button(_ sheet: Screen, _ text: String, quiet: Bool = false, danger: Bool = false) -> Item {
        add(sheet.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: text, quiet: quiet, left: true, danger: danger)])))
    }

    // js: keeping.js#mainView 9eaca4dc
    func mainView(_ sheet: Screen) async throws -> KeepingStep {
        view(sheet)
        add(sheet.main, .meta(KEEPING.entry, red: false))
        add(sheet.main, .title(KEEPING.title))
        add(sheet.main, .para(KEEPING.phone))
        add(sheet.main, .para(KEEPING.server))
        var ways = [(button(sheet, KEEPING.forget, quiet: true).button(0), KeepingStep.forget)]

        // Her answer to the notice, and the way to change it.
        add(sheet.main, .heading(KEEPING.aiMeta))
        var stop: Item?
        // native: notice-version. A notice on the server other than the one in the app counts as the model off: the
        // notice is not shown, so no answer can be given under a text she never saw (the review of 2026-12-10).
        if !(me?.ai.on ?? false) || me?.ai.version != AI_NOTICE.version {
            add(sheet.main, .para(KEEPING.aiNone))
        } else if aiAllowed {
            add(sheet.main, .para(KEEPING.aiOn(me?.ai.provider ?? KEEPING.unset)))
            add(sheet.main, .para(AI_NOTICE.minors))
            let b = button(sheet, KEEPING.stop, quiet: true)
            stop = b
            ways.append((b.button(0), .stop))
        } else {
            add(sheet.main, .para(KEEPING.aiOff))
            add(sheet.main, .para(AI_NOTICE.minors))
            ways.append((button(sheet, KEEPING.read, quiet: true).button(0), .read))
        }
        add(sheet.main, .links(legalLinks()))

        add(sheet.main, .heading(KEEPING.helpMeta))
        ways.append((button(sheet, KEEPING.help).button(0), .help))
        ways.append((button(sheet, KEEPING.close, quiet: true).button(0), .close))

        let step = try await choose(ways)
        guard step == .stop, let stop else { return step }
        // Her words stay here from now on. The button goes quiet while the server is asked (no line: the web's
        // `disabled` is not in a signature, and Stage.update writes only a changed one), and the view is drawn again
        // with her new answer.
        update(stop, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: KEEPING.stop, quiet: true, disabled: true, left: true)])))
        _ = try await answerNotice(version: AI_NOTICE.version, yes: false)
        return .main
    }

    // js: keeping.js#noticeView a129eaa2
    func noticeView(_ sheet: Screen) async throws -> KeepingStep {
        view(sheet)
        stage.setSheetLook(.notice)
        _ = try await notice(sheet.main, me: me, quick: true)
        stage.setSheetLook(.keeping)
        return .main
    }

    // js: keeping.js#forgetView 184106f1
    /// The second ask: what goes, that it cannot be undone. Then the server forgets her, and so does this phone.
    func forgetView(_ sheet: Screen) async throws -> KeepingStep {
        let api = s.api
        let cached = me
        let fresh = try await commit("me") { try? await api.me() }
        let account = fresh ?? cached
        view(sheet)
        add(sheet.main, .meta(KEEPING.entry, red: false))
        add(sheet.main, .title(KEEPING.forgetTitle))
        add(sheet.main, .para(KEEPING.forgetServer))
        add(sheet.main, .para(KEEPING.forgetPhone))
        if s.phone.get().lamp != nil { add(sheet.main, .para(KEEPING.forgetLamp)) }
        if let w = account?.wallet, w.bought - w.refunded > 0, w.balance > 0 { add(sheet.main, .para(KEEPING.forgetBought)) }
        add(sheet.main, .para(KEEPING.forgetUndo))
        let no = button(sheet, KEEPING.forgetNo)
        let yes = button(sheet, KEEPING.forgetYes, quiet: true, danger: true)
        let status = add(sheet.main, .status(""))

        while true {
            guard try await choose([(no.button(0), KeepingStep.no), (yes.button(0), .yes)]) == .yes else { return .main }
            set(no, yes, disabled: true)
            update(status, to: .status(""))
            let erased: Bool = try await commit("deleteAccount") {
                do {
                    try await api.deleteAccount()
                    return true
                } catch {
                    return false
                }
            }
            guard erased else {
                update(status, to: .status(KEEPING.forgetFailed))
                set(no, yes, disabled: false)
                continue
            }
            // native: erase-wipe. The outbox and the session token go with what the phone keeps, so that nothing
            // queued and no token reaches whoever comes next.
            s.phone.clear()
            s.outbox.clear()
            s.tokens.clear()
            view(sheet)
            add(sheet.main, .title(KEEPING.forgetDone))
            // Back to the door, as someone who has not been here.
            try await wait(flags.fast ? 400 : 1800)
            requestRestart()
            return .erased
        }
    }

    /// The erase buttons, off while the server is asked and on again if it fails (no line: the web's `disabled` is not
    /// in a signature).
    private func set(_ no: Item, _ yes: Item, disabled: Bool) {
        update(no, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: KEEPING.forgetNo, disabled: disabled, left: true)])))
        update(yes, to: .buttons(ButtonGroup(buttons: [ButtonSpec(label: KEEPING.forgetYes, quiet: true, disabled: disabled, left: true,
                                                                  danger: true)])))
    }

    // js: keeping.js#helpView 51fb7bc2
    func helpView(_ sheet: Screen) async throws -> KeepingStep {
        view(sheet)
        // help.js helpLines filled into the sheet's div.help.helpbox: one item (keeping.js:133-135).
        add(sheet.main, .helpLines(await helpBox(body: KEEPING.helpBody)))
        try await clicked(button(sheet, KEEPING.back, quiet: true).button(0))
        return .main
    }
}
