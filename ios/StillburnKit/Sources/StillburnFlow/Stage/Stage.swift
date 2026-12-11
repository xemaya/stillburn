// The Stage (architecture.md 3.8), grown from proto-script/swift/Sources/Flow/Stage.swift.
// What is on screen, as data with timestamps: one or two screens (two only during a cross-fade), an optional sheet,
// the open prompts and the fx queue. Views are functions of (stage, stage time), so a snapshot at any instant is
// deterministic. One method per ui.js primitive (design-script 3.2); each writes its transcript line (5.4).
// A gesture's events before its answer (press, release, progress, a pick) come through `press(_:_:)` to the handlers
// the script gave `hold` or `ask`, as the web's pointer listeners (S0 review: the gesture channel).

import Foundation
import Observation
import StillburnRules

@Observable public final class Stage {
    @ObservationIgnored public let clock: StageClock
    public private(set) var screens: [Screen] = []
    public private(set) var prompts: [Prompt] = []
    /// The sheet's own screen of items (R7).
    public internal(set) var sheet: SheetStage?
    /// View-only, never in a transcript (R19): when the "no person on the other side" line became due (the first
    /// screen of each night; again after three hours in one sitting), raised only through `raiseDisclosure()`.
    public private(set) var disclosureAt: StageMS?
    /// When the line ended: her first answer to a prompt opened at or after the raise (`answer`). The chrome fades the
    /// line out from here. Nil while it is up (the review of 2026-12-10: nothing ended it before).
    public private(set) var disclosureEnd: StageMS?
    @ObservationIgnored public let fx: FXQueue
    @ObservationIgnored public private(set) var transcript: Transcript?
    /// The walk runner plans answers here.
    @ObservationIgnored public var onPrompt: ((Prompt) -> Void)?
    /// Every content put on the stage while recording (walks): StringChecks and the invariants read it. Empty when
    /// not recording, so the app keeps nothing (S0).
    @ObservationIgnored public private(set) var staged: [Content] = []

    /// The boot error screen is up (S0 review C8): the newest screen is of kind `.err` and has not begun to leave.
    /// B's error screen is the only one made with `.err`; FlowHost reads this on `.active` (deviation err-retry).
    public var showsError: Bool {
        guard let s = screens.last else { return false }
        return s.kind == .err && s.leftAt == nil
    }

    @ObservationIgnored private var waiters: [PromptID: Waiter<Reply>] = [:]
    /// The script's pointer listeners, per open prompt (hold's onDown/onUp/onProgress, ask's onEvent).
    @ObservationIgnored private var handlers: [PromptID: (GestureEvent) -> Void] = [:]
    @ObservationIgnored private var items: [Int: Item] = [:]
    @ObservationIgnored private var running: [Int: () -> Void] = [:]
    @ObservationIgnored private var seq = 0

    public init(clock: StageClock, record: Bool) {
        self.clock = clock
        self.fx = FXQueue()
        self.transcript = record ? Transcript() : nil
        fx.stage = self
    }

    // MARK: Sheets (keeping.js view(); prompts inside are tagged sheet)

    /// Opens the sheet with its look. The line is `sheet open keeping` whatever the look: the oracle names every sheet
    /// keeping (shim.mjs: `n._sheetKind || 'keeping'`, and nothing sets `_sheetKind`).
    public func openSheet(_ kind: Sheet) -> Screen {
        let s = Screen(id: nextID(), kind: .scroll, tags: [], at: clock.now)
        sheet = SheetStage(kind: kind, screen: s)
        log("sheet open keeping")
        return s
    }

    /// A class on the open sheet itself (keeping.js noticeView: `el.classList.add('notice')`): the look changes, and
    /// the oracle writes nothing for it.
    public func setSheetLook(_ kind: Sheet) {
        guard let open = sheet, open.kind != kind else { return }
        open.kind = kind
    }

    /// The sheet starts to leave (keeping.js close() and mark.js: `sheet.classList.remove('in')`, then the node is
    /// removed 400 ms later): the views fade it from now, and it still takes taps until `closeSheet` removes it, as on the
    /// web. No line: the oracle writes `sheet close` when the node goes, and nothing for the `in` class (the review of
    /// 2026-12-10: the sheet stood still for 400 ms, then faded).
    public func leaveSheet() {
        guard let open = sheet, open.screen.leftAt == nil else { return }
        open.screen.leftAt = clock.now
    }

    public func closeSheet() {
        guard let open = sheet else { return }
        for p in prompts where p.sheet { waiters[p.id]?.settle(.failure(CancellationError())) }
        open.screen.leftAt = open.screen.leftAt ?? clock.now
        sheet = nil
        log("sheet close")
    }

    // MARK: ui.js, one method per primitive

    /// ui.js screen(...classes): the old screen fades out (W560) and is removed, then the new one is put in.
    /// Returns once the new screen is there, without waiting for its own fade.
    public func screen(_ kind: ScreenKind = .centred, _ tags: ScreenTag...) async throws -> Screen {
        try await screen(kind, tags: tags)
    }

    func screen(_ kind: ScreenKind, tags: [ScreenTag]) async throws -> Screen {
        if let current = screens.last {
            current.leftAt = clock.now
            try await wait(560)
            screens.removeAll { $0 === current }
        }
        let next = Screen(id: nextID(), kind: kind, tags: tags, at: clock.now)
        screens.append(next)
        log("screen " + next.signature)
        return next
    }

    /// ui.js say(parent, text, {cls, stagger, before}): the line comes in sentence by sentence.
    /// Sentence k (from 1) shows at 60 + (k-1)·stagger; done = 60 + (k-1)·stagger + 800.
    @discardableResult public func say(_ r: Region, _ text: String, style: Voice = .voice, stagger: StageMS = 1000,
                                       before: Item? = nil) -> Line {
        let parts = Sentences.split(text)
        let item = add(r, .voice(style, sentences: parts), before: before)
        let t0 = clock.now + 60
        item.revealAt = parts.indices.map { t0 + Double($0) * stagger }
        return Line(item: item, doneAt: (item.revealAt.last ?? t0) + 800, clock: clock)
    }

    /// el.append(h(...)), or parent.insertBefore(el, before).
    /// `fades`: the web made the element with `.fade`, and an `.on` shows it (D lead request 1).
    @discardableResult public func add(_ r: Region, _ c: Content, before: Item? = nil, fades: Bool = false) -> Item {
        let item = place(r, c, before: before, attach: true)
        item.fades = fades
        if isLive(item) { log("+ " + c.signature) }
        return item
    }

    /// el.replaceWith(n).
    @discardableResult public func replace(_ old: Item, with c: Content) -> Item {
        let live = isLive(old)
        let item = place(old.region, c, before: old, attach: live)
        detach([old])
        if live {
            log("remove " + ref(old.id))
            log("+ " + c.signature)
        }
        return item
    }

    /// An element changed in place: the gate's message, the take label, a meta's text, the night dots, the orb's parts,
    /// Save becoming Saved, the erase status (S0 review B6). Same item, same number; logged `update #<n> <signature>`
    /// (a 5.4 line S0 added). Setting the content it already has changes nothing. As the oracle's contentChanged, the
    /// line is written only when the signature changes and the item is not vanishing: a button turned off and on, or a
    /// seal stamped, changes the view and writes nothing (signature audit, 2026-12-10).
    public func update(_ i: Item, to c: Content) {
        guard i.content != c else { return }
        let was = i.content.signature
        i.content = c
        if transcript != nil { staged.append(c) }
        if isLive(i), i.fade == nil, c.signature != was { log("update " + ref(i.id) + " " + c.signature) }
    }

    /// el.classList.add(flag). Adding a flag the item already has changes nothing, as on the web. `logged: false`: the
    /// web puts the class on an element inside the item (the orb's gold and away, the ring's quiet, the gathered core's
    /// done), and the oracle writes a line only for a class on the item itself (C-3).
    public func set(_ i: Item?, _ f: Flag, logged: Bool = true) {
        guard let i, i.flags[f] == nil else { return }
        i.flags[f] = clock.now
        if logged, isLive(i) { log(f.rawValue + " " + ref(i.id)) }
    }

    /// A style transition the web starts and does not wait for (the sealed paper dimming to .35, the knot fading): a
    /// motion for the views, with no line and no wait (C-10). `animate` is the one that writes `fx` and waits.
    public func style(_ i: Item, _ m: Motion, ms: StageMS) {
        i.motion.append(MotionRun(motion: m, at: clock.now, ms: ms))
    }

    /// An element the web appends inside another item (reading.js's big lot, in the ring's centre). The oracle sees
    /// only the host's signature, so the part is neither numbered nor written; the views draw it all the same (D's
    /// `Bay.onRing`). Nil when the region's screen is gone (C-2).
    @discardableResult public func addPart(_ r: Region, _ c: Content) -> Item? {
        guard let s = screen(id: r.screen) else { return nil }
        let item = Item(id: nextID(), region: r, at: clock.now, order: 0, content: c)
        if transcript != nil { staged.append(c) }
        s.items.append(item)
        return item
    }

    /// el.classList.remove(flag).
    public func unset(_ i: Item?, _ f: Flag) {
        guard let i, i.flags[f] != nil else { return }
        i.flags[f] = nil
        if isLive(i) { log("unset " + f.rawValue + " " + ref(i.id)) }
    }

    /// ui.js vanish(el, ms), and Promise.all over several: fade stamped, wait ms, removed. All nil: no wait.
    public func vanish(_ items: Item?..., ms: StageMS = 600) async throws {
        try await vanish(items, ms: ms)
    }

    func vanish(_ items: [Item?], ms: StageMS) async throws {
        let some = items.compactMap { $0 }
        guard !some.isEmpty else { return }
        for it in some {
            it.fade = Fade(at: clock.now, ms: ms)
            if isLive(it) { log("vanish " + ref(it.id) + " " + JSNumber.format(ms)) }
        }
        try await wait(ms)
        detach(some)
    }

    /// el.remove(), and a hint's clear().
    public func remove(_ items: Item?...) {
        remove(items)
    }

    func remove(_ items: [Item?]) {
        let some = items.compactMap { $0 }
        for it in some where isLive(it) { log("remove " + ref(it.id)) }
        detach(some)
    }

    /// ui.js hint(parent, text, delay): a quiet instruction at the foot of the screen, shown after `delay`.
    @discardableResult public func hint(_ r: Region, _ text: String, delay: StageMS = 2200) -> Item {
        let item = place(r, .hint(text), before: nil, attach: true)
        item.showAt = clock.now + delay
        if isLive(item) { log("hint \"" + text + "\" @" + JSNumber.format(clock.now + delay)) }
        return item
    }

    /// ui.js holdHint: a hint whose `down()` removes it at the press and whose `up()` puts a new one up 1400 ms after an
    /// early release; `clear()` once the hold is done. Pass it to `hold(hint:)`, or its methods as onDown and onUp.
    public func holdHint(_ r: Region, _ text: String, delay: StageMS) -> HoldHint {
        HoldHint(stage: self, region: r, text: text, item: hint(r, text, delay: delay))
    }

    /// ui.js wait(ms), in stage time.
    public func wait(_ ms: StageMS) async throws {
        try await clock.sleep(until: clock.now + ms)
    }

    /// ui.js tap(parent, {text, delay}): the hint, and a prompt armed after a raw 350 ms. Taps on controls don't count.
    public func tap(_ r: Region, text: String = INLINE.tapToGoOn, delay: StageMS = 2400) async throws {
        let hl = hint(r, text, delay: delay)
        _ = try await post(.tap(hint: text, delay: delay), armAfter: clock.pace.stage(raw: 350), screen: r.screen)
        remove(hl)
    }

    /// ui.js choose([[button, value]]): the first press wins. The pressed button is recorded as `picked` on its item
    /// (the web's `door.open`, `card.on`); buttons stay enabled, as on the web.
    public func choose<V: Sendable>(_ options: [(ButtonRef, V)]) async throws -> V {
        let refs = options.map(\.0)
        let reply = try await post(.choose(item: refs.first?.item ?? 0, labels: refs.map(label(of:))),
                                   buttons: refs, values: options.map { Self.walkName($0.1) },
                                   screen: refs.first.flatMap { item($0.item)?.region.screen })
        guard case .index(let i) = reply, options.indices.contains(i) else { throw StageError.unexpected(reply) }
        item(refs[i].item)?.picked = refs[i].index
        return options[i].1
    }

    /// ui.js clicked(button).
    public func clicked(_ b: ButtonRef) async throws {
        _ = try await post(.clicked(item: b.item, label: label(of: b)), buttons: [b], screen: item(b.item)?.region.screen)
    }

    /// ui.js hold(el, {ms, accumulate, onProgress, onDown, onUp}): resolves once held for `ms` (raw) in all.
    /// The presses come before the reply as GestureEvents (`press(_:_:)`): `.down` runs `hint?.down()` then onDown;
    /// `.up` runs `hint?.up()` then onUp, and without `accumulate` puts the progress back to 0 and calls onProgress(0);
    /// `.progress(p)` calls onProgress(p). The reply (`.held(presses)`) is the frame where held reaches ms: progress 1,
    /// onProgress(1), and it returns. Nothing is removed at completion: the script calls `hint.clear()` where the web
    /// calls `hl.clear()` (S0 review SF1).
    public func hold(_ target: Item, ms: Double, accumulate: Bool = false, hint: HoldHint? = nil, onDown: (() -> Void)? = nil,
                     onUp: (() -> Void)? = nil, onProgress: ((Double) -> Void)? = nil) async throws {
        let handler: (GestureEvent) -> Void = { [weak self] e in
            switch e {
            case .down:
                hint?.down()
                onDown?()
            case .up:
                hint?.up()
                onUp?()
                if !accumulate {
                    self?.setProgress(target, 0)
                    onProgress?(0)
                }
            case .progress(let p): onProgress?(p)
            case .pick: break
            }
        }
        _ = try await post(.hold(item: target.id, ms: ms, accumulate: accumulate), screen: target.region.screen, onEvent: handler)
        setProgress(target, 1)
        onProgress?(1)
    }

    /// Bespoke prompts (3.9): breath, take, dates, field, notice, wipe, eyes, ring, trace, swipe, gather, buy, keep.
    /// `onEvent` is the script's pointer listener, called with the gesture's events before the reply: the breath's
    /// press (opening.js:89-97), each object lifted (opening.js:146-153), each eye touched (opening.js:272-281),
    /// sendoff's grab and release, gather's presses.
    public func ask(_ a: Ask, onEvent: ((GestureEvent) -> Void)? = nil) async throws -> Reply {
        try await post(a, screen: a.item.flatMap { item($0)?.region.screen }, onEvent: onEvent)
    }

    /// A timed motion on an item (the ring's spin, the plate's zoom, the paper's flight).
    public func animate(_ i: Item, _ m: Motion, ms: StageMS) async throws {
        i.motion.append(MotionRun(motion: m, at: clock.now, ms: ms))
        if isLive(i) { log("fx " + Self.motionName(m) + " " + ref(i.id) + " " + JSNumber.format(ms)) }
        try await wait(ms)
    }

    /// `return new Promise(() => {})`, as home.js's choice with a lamp lit until tomorrow night. Parks until the task is
    /// cancelled.
    public func park() async throws -> Never {
        log("park")
        _ = try await post(.parked, armAfter: .infinity, screen: nil)
        throw StageError.parkedAnswered
    }

    // MARK: Concurrency (the only forms allowed in Scripts/)

    /// A tracked concurrent task: the request that runs while the sky turns. Counted in the ledger while it runs.
    public func spawn<T: Sendable>(_ body: @escaping () async throws -> T) -> Spawned<T> {
        let s = Spawned<T>()
        let ledger = clock.ledger
        let key = nextID()
        ledger.live += 1
        running[key] = { s.cancel() }
        s.task = Task {
            let r: Result<T, Error>
            do { r = .success(try await body()) } catch { r = .failure(error) }
            ledger.live -= 1
            self.running[key] = nil
            s.finish(r)
        }
        return s
    }

    /// JS `Promise.race([asked, wait(ms)])`: the value, or nil on the deadline or an error (`.catch(() => null)`).
    /// Cancellation of the waiting task still throws.
    public func value<T: Sendable>(of s: Spawned<T>, within d: Deadline) async throws -> T? {
        try await park { (w: Waiter<T?>) in
            let timer = clock.schedule(at: d.due(from: clock.now, pace: clock.pace)) { w.settle(.success(nil)) }
            w.onSettle = { [clock] in clock.cancel(timer) }
            s.whenDone { r in w.settle(.success(try? r.get())) }
        }
    }

    /// JS `Promise.race([a, b])` of two tracked tasks: returns when either has finished; rethrows its error.
    public func first(_ a: Spawned<Void>, _ b: Spawned<Void>) async throws {
        let r = try await park { (w: Waiter<Result<Void, Error>>) in
            a.whenDone { w.settle(.success($0)) }
            b.whenDone { w.settle(.success($0)) }
        }
        if case .failure(let e) = r, !(e is CancellationError) { throw e }
    }

    /// The outcome of a tracked task, waited for while counted as parked, and shielded from the caller's
    /// cancellation (Flow.commit).
    func outcome<T: Sendable>(of s: Spawned<T>) async -> Result<T, Error> {
        let w = Waiter<Result<T, Error>>(ledger: clock.ledger)
        let r: Result<Result<T, Error>, Error> = await withCheckedContinuation { (c: CheckedContinuation<Result<Result<T, Error>, Error>, Never>) in
            w.waitShielded(c)
            s.whenDone { w.settle(.success($0)) }
        }
        switch r {
        case .success(let inner): return inner
        case .failure(let e): return .failure(e)
        }
    }

    // MARK: Driver and views

    /// A gesture's event for an open prompt, before its answer (views live, the walk policy headless). `.progress` is
    /// put on the prompt's item, unlogged; then the script's handler runs. Logs nothing itself. Unknown prompts are ignored.
    public func press(_ id: PromptID, _ e: GestureEvent) {
        guard let p = prompts.first(where: { $0.id == id }) else { return }
        if case .progress(let v) = e, let i = p.ask.item.flatMap({ item($0) }) { setProgress(i, v) }
        handlers[id]?(e)
    }

    /// A gesture's progress on an item, 0...1, unlogged: the live views while she holds, wipes or traces, the walk
    /// policy's checkpoints, snapshots (S0 review D3, E2).
    public func setProgress(_ i: Item, _ value: Double) {
        i.progress = StageProgress(value: value, at: clock.now)
    }

    /// Views (live) or the walk policy (headless) answer here. Unknown or parked prompts are ignored.
    public func answer(_ id: PromptID, _ r: Reply) {
        guard let p = prompts.first(where: { $0.id == id }), let w = waiters[id] else { return }
        if case .parked = p.ask { return }
        log(Self.answerLine(p, r))
        // The no-person line ends at her first answer to a prompt opened at or after its raise. An answer to a prompt
        // that was already open leaves a line raised meanwhile (the three-hour one) up until the next.
        if let at = disclosureAt, disclosureEnd == nil, p.at >= at { disclosureEnd = clock.now }
        w.settle(.success(r))
    }

    /// Raises the no-person line (R19): a later night's first screen, the vow's return, and FlowHost after three hours
    /// in one sitting. View-only: nothing is logged.
    public func raiseDisclosure() {
        disclosureAt = clock.now
        disclosureEnd = nil
    }

    /// The open prompt an item answers, if any.
    public func prompt(for item: Item) -> Prompt? {
        prompts.last { p in p.ask.item == item.id || p.buttons.contains { $0.item == item.id } }
    }

    public func log(_ line: String) {
        transcript?.append(clock.now, line)
    }

    /// Cancels every tracked task and ends every open prompt and wait; what is on screen and the transcript stay (the
    /// walk runner's kill: no task, prompt or effect is left behind, S0 review B3).
    public func cancelAll() {
        for cancel in Array(running.values) { cancel() }
        for w in Array(waiters.values) { w.settle(.failure(CancellationError())) }
        handlers = [:]
        fx.clear()
    }

    /// Empties the stage for a restart (FlowHost): cancelAll(), then every screen and the sheet go. The transcript is
    /// kept.
    public func clear() {
        cancelAll()
        screens = []
        prompts = []
        sheet = nil
        disclosureAt = nil
        disclosureEnd = nil
        items = [:]
    }

    // MARK: Internals

    func nextID() -> Int {
        seq += 1
        return seq
    }

    /// The item with this id, on screen or not (until the next clear): a prompt's `ask.item` and `buttons` name items
    /// by id.
    public func item(_ id: Int) -> Item? { items[id] }

    /// `#<n>`: the item's number on its screen, for transcripts.
    func ref(_ id: Int) -> String { items[id].map { "#\($0.order)" } ?? "#?" }

    func label(of b: ButtonRef) -> String { item(b.item)?.content.buttonLabel(b.index) ?? "#\(b.index)" }

    private func screen(id: Int) -> Screen? {
        if let s = screens.first(where: { $0.id == id }) { return s }
        if let open = sheet, open.screen.id == id { return open.screen }
        return nil
    }

    /// On a screen that is still there (a fading screen counts, as on the web until it is removed).
    func isLive(_ i: Item) -> Bool {
        guard let s = screen(id: i.region.screen) else { return false }
        return s.items.contains { $0 === i }
    }

    private func place(_ r: Region, _ c: Content, before: Item?, attach: Bool) -> Item {
        let s = attach ? screen(id: r.screen) : nil
        if let s { s.appeared += 1 }
        let item = Item(id: nextID(), region: r, at: clock.now, order: s?.appeared ?? 0, content: c)
        items[item.id] = item
        if transcript != nil { staged.append(c) }
        if let s {
            if let before, let i = s.items.firstIndex(where: { $0 === before }) { s.items.insert(item, at: i) } else { s.items.append(item) }
        }
        return item
    }

    private func detach(_ gone: [Item]) {
        for it in gone {
            if let s = screen(id: it.region.screen) { s.items.removeAll { $0 === it } }
        }
    }

    /// Posts a prompt and waits for its answer. Cancellation ends it with CancellationError.
    func post(_ a: Ask, armAfter: StageMS = 0, buttons: [ButtonRef] = [], values: [String] = [], screen: Int?,
              onEvent: ((GestureEvent) -> Void)? = nil) async throws -> Reply {
        try Task.checkCancellation()
        let p = Prompt(id: PromptID(raw: nextID()), ask: a, at: clock.now, armAt: clock.now + armAfter,
                       sheet: screen != nil && screen == sheet?.screen.id, buttons: buttons, values: values)
        return try await park { (w: Waiter<Reply>) in
            waiters[p.id] = w
            handlers[p.id] = onEvent
            prompts.append(p)
            w.onSettle = { [weak self] in
                self?.waiters[p.id] = nil
                self?.handlers[p.id] = nil
                self?.prompts.removeAll { $0.id == p.id }
            }
            onPrompt?(p)
        }
    }

    /// Parks the current task on the stage (counted as blocked in the ledger) until `setup`'s waker settles it.
    func park<T>(_ setup: (Waiter<T>) -> Void) async throws -> T {
        try Task.checkCancellation()
        let w = Waiter<T>(ledger: clock.ledger)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<T, Error>) in
                w.wait(c)
                setup(w)
            }
        } onCancel: {
            Task { @MainActor in w.settle(.failure(CancellationError())) }
        }
    }

    /// The value a walk names a choice by: a String as is, a raw value, else its description.
    static func walkName<V>(_ v: V) -> String {
        if let s = v as? String { return s }
        if let r = v as? any RawRepresentable { return "\(r.rawValue)" }
        return String(describing: v)
    }

    static func motionName(_ m: Motion) -> String {
        let n = JSNumber.format
        switch m {
        case .lift(let d): return "lift " + n(d)
        case .drop: return "drop"
        case .spin(let from, let to): return "spin " + n(from) + " " + n(to)
        case .zoom(let to, let scale): return "zoom " + (to.map { n($0.x) + "," + n($0.y) } ?? "-") + " " + n(scale)
        case .fly(let p): return "fly " + n(p.x) + "," + n(p.y)
        case .fadeTo(let o): return "fade " + n(o)
        }
    }

    /// The answer's transcript line (5.4).
    static func answerLine(_ p: Prompt, _ r: Reply) -> String {
        let n = JSNumber.format
        switch (p.ask, r) {
        case (.tap, _): return "tap"
        case (.choose(_, let labels), .index(let i)): return "choose -> " + (labels.indices.contains(i) ? labels[i] : "#\(i)")
        case (.clicked(_, let label), _): return "clicked " + label
        case (.hold, .held(let presses)): return (["hold"] + presses.map(n)).joined(separator: " ")
        case (.breath, .breath(let ms)): return "breath " + n(ms)
        case (.take, .take(let object, _, _)): return "take " + object.rawValue
        case (.dates, .dates(let day)): return "dates " + day.description
        case (.field, .text(let s)): return s.map { "text \"" + $0 + "\"" } ?? "text null"
        case (.notice, .notice(let ai, let health)): return "notice ai=\(ai) health=\(health)"
        case (.wipe, _): return "wipe"
        case (.eyes(_, let count), _): return "eyes \(count)"
        case (.ring, .velocity(let v, _)): return "ring " + n(v)
        case (.trace, _): return "trace"
        case (.swipe, _): return "swipe"
        case (.gather, _): return "gather"
        case (.dust, _): return "dust"
        case (.buy, .bought(let o)): return "buy " + o.transcript
        case (.keep, .kept(let b)): return "keep \(b)"
        default: return p.ask.kind + " " + String(describing: r)
        }
    }
}

nonisolated enum StageError: Error, Equatable {
    case unexpected(Reply)
    case parkedAnswered
}

/// One wait on the stage: a prompt, a race, a deadline. Settles once; counts as blocked in the ledger from the moment
/// it parks until the moment its waker settles it.
final class Waiter<T> {
    private var continuation: CheckedContinuation<T, Error>?
    private var shielded: CheckedContinuation<Result<T, Error>, Never>?
    private var early: Result<T, Error>?
    private(set) var settled = false
    private let ledger: Ledger
    var onSettle: (() -> Void)?

    init(ledger: Ledger) { self.ledger = ledger }

    // As Spawned's: Swift 6.3.3's optimizer crashes inlining a generic class's implicit deinit in a Release build.
    @inline(never) deinit {}

    func wait(_ c: CheckedContinuation<T, Error>) {
        if let early {
            c.resume(with: early)
            return
        }
        continuation = c
        ledger.blocked += 1
    }

    /// A wait that cancellation cannot end: the result, success or failure, is handed over as a value.
    func waitShielded(_ c: CheckedContinuation<Result<T, Error>, Never>) {
        if let early {
            c.resume(returning: early)
            return
        }
        shielded = c
        ledger.blocked += 1
    }

    @discardableResult func settle(_ r: Result<T, Error>) -> Bool {
        guard !settled else { return false }
        settled = true
        let tidy = onSettle
        onSettle = nil
        tidy?()
        if let c = continuation {
            continuation = nil
            ledger.blocked -= 1
            c.resume(with: r)
        } else if let c = shielded {
            shielded = nil
            ledger.blocked -= 1
            c.resume(returning: r)
        } else {
            early = r
        }
        return true
    }
}

extension BuyOutcome {
    /// `<product> -> <outcome>` for the transcript's `buy` line.
    var transcript: String {
        switch self {
        case .purchased(let p): return p.product.rawValue + " -> purchased"
        case .pending: return "- -> pending"
        case .cancelled: return "- -> cancelled"
        case .failed: return "- -> failed"
        }
    }
}

nonisolated public enum Sentences {
    /// ui.js: t.match(/[^.!?]+[.!?]+["'’”]?|[^.!?]+$/g) || [t], trimmed as JS trims, empties dropped.
    public static func split(_ t: String) -> [String] {
        let ns = t as NSString
        let found = pattern.matches(in: t, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
        return (found.isEmpty ? [t] : found).map(jsTrim).filter { !$0.isEmpty }
    }

    /// JS String.prototype.trim, A's JS.trim: the WhiteSpace and LineTerminator code points, not Foundation's set,
    /// which strips U+0085 and keeps U+FEFF (S0 review SF3). Nonisolated, as `Content.signature` calls it.
    static func jsTrim(_ s: String) -> String { JS.trim(s) }
    private static let pattern = try! NSRegularExpression(pattern: "[^.!?]+[.!?]+[\"'\u{2019}\u{201D}]?|[^.!?]+$")
}
