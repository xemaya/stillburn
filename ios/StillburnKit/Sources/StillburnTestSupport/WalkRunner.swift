// The Swift runner (architecture.md 5.2, 3.13), the prototype's ScriptedRun grown: virtual time, answers from the
// walk by the dwell rules, a transcript. It drives FlowHost, not a bare Flow, so the lifecycle is walk-tested (R5).
// Virtual time moves only when every tracked task is parked (ledger quiet), so a walk of seven nights runs in well
// under a second, and real I/O (live walks) holds time still until it answers.
//
// S0 review: an answer is timed steps, gesture events then the reply (SF1, B5); a `sheet` step waits for the menu's
// own run to finish before the prompt under it is answered (B1); a restart is never read as the end of a launch (B2);
// a kill cancels every tracked task and leaves no prompt (B3); a `.parked` prompt with no answers left is parked,
// whatever listeners stand beside it (B4); `buy` goes through the purchases service (C2); the API can be built from
// the runner's clocks (C5); snapshots hook in at three moments (D3, E2).

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow

public struct WalkResult {
    public let outcome: WalkOutcome
    public let transcript: Transcript
    public let phone: PhoneState
    public let requests: [RequestLog.Entry]
    public let stagedStrings: [String]
    /// Every content staged, in order: StringChecks needs to know which strings were a seal or a guardian (S0).
    public let staged: [Content]
}

nonisolated public enum WalkOutcome: Equatable, Sendable { case finished, parked, failed(String), stuck(String) }

/// When the snapshot hook is called (§6).
nonisolated public enum WalkMoment: Equatable, Sendable {
    /// The prompt at rest: its arm time + 400 ms (a parked prompt: posted + 400), if it is still open then.
    case settled
    /// Just before the reply is given (5.2 step 2).
    case answering
    /// A walk-file checkpoint (5.1 `checkpoints`), when the gesture reaches it.
    case named(String)
}

public final class WalkRunner {
    public let walk: Walk
    public let clock: VirtualClock
    public let day: WalkDayClock
    public private(set) var host: FlowHost
    /// Snapshots hook here, at the three moments of WalkMoment. The `settled` timers are scheduled only while a hook is
    /// set, so a run without one has no extra timers.
    public var checkpoint: ((Prompt, Stage, WalkMoment) -> Void)?
    /// Every prompt posted so far, in order, over all launches (S0).
    public private(set) var posted: [Prompt] = []

    private let phone: LoggedPhoneStore
    private let log: RequestLog?
    private var answers: [WalkAnswer] = []
    private var failure: String?
    private var stopAt: Int?
    private var stopped = false
    private var started = false
    private var timers: [TimerID] = []
    /// A prompt that arrived while a `sheet` step opened the corner sheet: answered once the menu's run has finished.
    private var deferred: Prompt?
    /// The menu's run that the last `sheet` step started; nil until its timer fires.
    private var sheetRun: Spawned<Void>?
    /// Named checkpoints already called.
    private var fired: Set<String> = []
    /// The account a purchase is made for when the flow has no `me` (never reached by a real walk).
    private static let noAccount = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

    /// `makeAPI` builds the API from the runner's own clocks, which FakeServer needs for its day windows, lapse and
    /// delays (S0 review C5). `requestLog`: the log the API writes to; each entry becomes an `api` transcript line and
    /// a WalkResult request (S0). `invite`: the invitation an invite walk is launched with; nil is the tape's
    /// `<invite>`. WalkWorld gives an ios walk FakeServer's code, and a live walk passes the live server's.
    public init(walk: Walk, makeAPI: (WalkDayClock, VirtualClock) -> StillburnAPI, phone: PhoneStore, outbox: OutboxStore,
                purchases: Purchases, tokens: TokenStore, requestLog: RequestLog? = nil, invite: String? = nil) {
        self.walk = walk
        let clock = VirtualClock(pace: (try? walk.stagePace) ?? .normal)
        self.clock = clock
        let zone = (try? walk.timeZone) ?? TimeZone(identifier: "UTC")!
        let day = WalkDayClock(start: (try? walk.startDate) ?? Date(timeIntervalSince1970: 0), zone: zone, clock: clock)
        self.day = day
        let logged = LoggedPhoneStore(phone)
        self.phone = logged
        self.log = requestLog
        let api = makeAPI(day, clock)
        let services = Services(api: api, tokens: tokens, phone: logged, outbox: Outbox(store: outbox, api: api, day: day), day: day,
                                purchases: purchases, haptics: SilentHaptics(), links: RecordingLinks(),
                                storefront: FixedStorefront(walk.storefront), languages: walk.languages,
                                session: walk.server.session == "open" ? .open : .invite)
        // The web joins an invite walk with `?i=<code>` (the gate's auto-join), and the oracle's tape writes the code
        // as `<invite>` (B lead request 1).
        let host = FlowHost(services: services, clock: clock,
                            flags: FlowFlags(invite: walk.server.session == "invite" ? (invite ?? "<invite>") : nil),
                            record: true)
        self.host = host
        logged.stage = host.stage
        if (try? walk.stagePace) == nil || (try? walk.timeZone) == nil || (try? walk.startDate) == nil {
            failure = "walk \(walk.id): bad start, zone or pace"
        }
        host.stage.onPrompt = { [unowned self] p in self.plan(p) }
        let stage = host.stage
        requestLog?.observe { [weak stage] e in
            let line = "api \(e.method) \(e.path)" + (e.body.map { " " + $0 } ?? "") + " -> \(e.status)"
            if Thread.isMainThread {
                MainActor.assumeIsolated { stage?.log(line) }
            } else {
                DispatchQueue.main.async { MainActor.assumeIsolated { stage?.log(line) } }
            }
        }
    }

    /// An API made before the runner (NullAPI, TapeAPI).
    public convenience init(walk: Walk, api: StillburnAPI, phone: PhoneStore, outbox: OutboxStore, purchases: Purchases,
                            tokens: TokenStore, requestLog: RequestLog? = nil, invite: String? = nil) {
        self.init(walk: walk, makeAPI: { _, _ in api }, phone: phone, outbox: outbox, purchases: purchases, tokens: tokens,
                  requestLog: requestLog, invite: invite)
    }

    /// Every launch in the walk. Ends with the run killed, so no prompt or task is left behind.
    public func run() async -> WalkResult {
        let outcome = await launches()
        await kill()
        return result(outcome)
    }

    /// Runs until the k-th prompt (1-based, over all launches, `park` included) is posted, then kills the run there.
    /// The outcome is `.finished` when the prompt was reached, else whatever ended the walk first (KillTests).
    public func run(toPrompt k: Int) async -> WalkResult {
        stopAt = k
        let outcome = await launches()
        await kill()
        return result(outcome)
    }

    /// Relaunches after a kill, as the app does after being killed: same stores, server, clocks and day; FlowHost
    /// restarts (transcript `relaunch`), then `answers` are given in order until `until` (KillTests' resume) (S0).
    public func relaunch(answers: [WalkAnswer], until: String) async -> WalkResult {
        stopAt = nil
        stopped = false
        failure = nil
        await host.restart()
        let outcome = await launch(answers: answers, until: until)
        await kill()
        return result(outcome)
    }

    /// The app killed: the answers not yet given are dropped, every tracked task is cancelled at once (the boot, the
    /// menu, a commit's body, a request) and every prompt ends; then it waits, without moving virtual time, until
    /// nothing is left running or parked (S0 review B3).
    public func kill() async {
        for t in timers { clock.cancel(t) }
        timers = []
        deferred = nil
        sheetRun = nil
        host.cancel()
        host.stage.cancelAll()
        await host.stop()
        var spins = 0
        while (clock.ledger.live > 0 || clock.ledger.blocked > 0) && spins < 10_000 {
            spins += 1
            await Task.yield()
        }
    }

    // MARK: Launches

    private func launches() async -> WalkOutcome {
        for (i, l) in walk.launches.enumerated() {
            if i == 0 {
                if !started {
                    started = true
                    answers = l.answers
                    host.start()
                }
            } else {
                await kill()
                if let a = l.advance {
                    let at = a.at.flatMap(WalkDayClock.time)
                    if a.at != nil && at == nil { return .failed("advance at \(a.at ?? ""): not HH:mm") }
                    day.advance(days: a.days, at: at)
                }
                if l.cleared == true {
                    phone.inner.clear()
                    host.services.outbox.clear()
                }
                answers = l.answers
                await host.restart()
            }
            let outcome = await loop(until: l.until)
            if stopped { return outcome }
            if !expected(outcome, l.until) { return describe(outcome, l.until) }
            if i == walk.launches.count - 1 { return outcome }
        }
        return .finished
    }

    private func launch(answers: [WalkAnswer], until: String) async -> WalkOutcome {
        self.answers = answers
        let outcome = await loop(until: until)
        return expected(outcome, until) ? outcome : describe(outcome, until)
    }

    private func expected(_ o: WalkOutcome, _ until: String) -> Bool {
        switch (o, until) {
        case (.parked, "park"), (.finished, "end"): return true
        case (.finished, _) where until.hasPrefix("prompt:"): return true
        default: return false
        }
    }

    private func describe(_ o: WalkOutcome, _ until: String) -> WalkOutcome {
        switch o {
        case .failed, .stuck: return o
        case .parked: return .failed("parked, the walk said until \(until)")
        case .finished: return .failed("the run ended, the walk said until \(until)")
        }
    }

    /// 5.2 step 3: wake the next sleeper or timer only when every tracked task is parked.
    private func loop(until: String) async -> WalkOutcome {
        var launchStop: Int?
        var wanted = 0
        if until.hasPrefix("prompt:") {
            guard let n = Int(until.dropFirst("prompt:".count)), n > 0 else { return .failed("until \(until)") }
            launchStop = posted.count + n
            wanted = n
        }
        let since = ContinuousClock.now
        var spins = 0
        var idle = 0
        while true {
            if let failure { return .failed(failure) }
            if let stopAt, posted.count >= stopAt {
                stopped = true
                return .finished
            }
            if let launchStop, posted.count >= launchStop { return .finished }
            // A restart takes `main` out before it waits for it, and says it is restarting from the moment it is asked
            // for, so a cancelled launch is never read as a finished one (S0 review B2).
            if !host.restarting, let main = host.main, let r = main.result {
                if case .failure(let e) = r, !(e is CancellationError) { return .failed(String(describing: e)) }
                // A launch that said `until: prompt:N` and whose run ended before prompt N dead-ended early: F14b on the
                // old firstLamp "finished" at 13 of its 14 prompts, and only its golden saw it (B's request 10).
                if let launchStop, posted.count < launchStop {
                    return .failed("the run ended at prompt \(wanted - (launchStop - posted.count)) of \(wanted), before \(until)")
                }
                return .finished
            }
            // The prompt under a sheet is answered once the menu's own run has finished (S0 review B1).
            if let p = deferred, let run = sheetRun, run.result != nil {
                deferred = nil
                sheetRun = nil
                answerNow(p)
                continue
            }
            if clock.ledger.quiet {
                spins = 0
                if clock.advance() { idle = 0; continue }
                // Nothing to wake: give a cancellation's main-actor hop a few turns before judging.
                idle += 1
                if idle <= 50 {
                    await Task.yield()
                    continue
                }
                let open = host.stage.prompts
                // Parked: lamp.js resting() waits forever, perhaps beside standing listeners such as the mark's button;
                // with no answer left for them, the launch is at rest (S0 review B4).
                if open.contains(where: { if case .parked = $0.ask { return true } else { return false } }),
                   answers.isEmpty, deferred == nil {
                    return .parked
                }
                if open.isEmpty { return .stuck("quiet with nothing open or pending") }
                return .stuck("quiet; open prompts: " + open.map { $0.ask.kind }.joined(separator: ", ")
                              + (answers.isEmpty ? "; no answers left" : "; next answer \(answers[0].kind)"))
            }
            idle = 0
            spins += 1
            await Task.yield()
            if spins > 10_000 {
                // Real I/O in flight (live walks): give it real time, but not forever.
                if ContinuousClock.now - since > .seconds(120) { return .stuck("busy for 120 s: the ledger never went quiet") }
                try? await Task.sleep(for: .milliseconds(1))
            }
        }
    }

    // MARK: Answers

    /// 5.2 step 2: take the next answer, check its kind, and give it at the dwell time.
    private func plan(_ p: Prompt) {
        posted.append(p)
        if let stopAt, posted.count >= stopAt { return }
        settle(p)
        // Steps the runner applies itself (sheet, approve, phase, tick) come first, at the prompt's time.
        while let next = answers.first, next.isControl {
            answers.removeFirst()
            if case .sheet = next {
                control(next, at: p.at)
                deferred = p
                return
            }
            control(next, at: p.at)
        }
        if case .parked = p.ask { return }
        guard !answers.isEmpty else { return }
        give(p, answers.removeFirst(), from: p.at)
    }

    /// A prompt that waited under the sheet: its dwell counts from the moment the sheet's run finished.
    private func answerNow(_ p: Prompt) {
        guard host.stage.prompts.contains(where: { $0.id == p.id }) else { return }
        if case .parked = p.ask { return }
        guard !answers.isEmpty else { return }
        give(p, answers.removeFirst(), from: clock.now)
    }

    private func give(_ p: Prompt, _ a: WalkAnswer, from t: StageMS) {
        let shifted = Prompt(id: p.id, ask: p.ask, at: t, armAt: max(p.armAt, t), sheet: p.sheet, buttons: p.buttons, values: p.values)
        if case .buy(let b) = a {
            guard case .buy = p.ask else {
                failure = WalkPolicyError.mismatch(expected: a.kind, prompt: p.ask.kind).description
                return
            }
            buy(p, b, at: shifted.at + 1200)
            return
        }
        let steps: [WalkStep]
        do {
            steps = try WalkPolicy.steps(shifted, answer: a, stage: host.stage)
        } catch {
            failure = String(describing: error)
            return
        }
        for step in steps {
            let id = clock.schedule(at: max(step.at, clock.now)) { [weak self] in
                guard let self else { return }
                let stage = self.host.stage
                switch step.what {
                case .event(let e):
                    stage.press(p.id, e)
                    self.named(p, after: e)
                case .reply(let r):
                    self.checkpoint?(p, stage, .answering)
                    stage.answer(p.id, r)
                }
            }
            timers.append(id)
        }
    }

    /// A `buy` prompt (S0 review C2): at the dwell time she taps the pack; the purchases service is asked as the
    /// paywall would ask it, a tracked task, and its answer is the reply.
    private func buy(_ p: Prompt, _ b: WalkAnswer.Buy, at t: StageMS) {
        let id = clock.schedule(at: max(t, clock.now)) { [weak self] in
            guard let self else { return }
            let host = self.host
            let stage = host.stage
            let purchases = host.services.purchases
            let account = host.flow.me?.accountToken ?? Self.noAccount
            _ = stage.spawn { () async -> Void in
                let outcome: BuyOutcome
                do {
                    outcome = try await purchases.buy(b.product, account: account)
                } catch {
                    outcome = .failed(String(describing: error))
                }
                self.checkpoint?(p, stage, .answering)
                stage.answer(p.id, .bought(outcome))
            }
        }
        timers.append(id)
    }

    private func control(_ a: WalkAnswer, at t: StageMS) {
        let id = clock.schedule(at: max(t, clock.now)) { [weak self] in
            guard let self else { return }
            switch a {
            case .sheet(.keeping): self.sheetRun = self.host.openMenu()
            case .sheet(.mark):
                // lamp.js resting's "See your mark again": nothing to open when the lamp gave no mark (C-13).
                guard let run = self.host.openMark() else { self.failure = "sheet mark: the lamp gave no mark"; return }
                self.sheetRun = run
            case .approve: (self.host.services.purchases as? FakePurchases)?.approvePending()
            case .phase(let p): self.host.scene(p)
            case .tick(let s):
                guard let at = WalkDayClock.time(s) else { self.failure = "tick \(s): not HH:mm"; return }
                self.day.tick(to: at)
                self.host.dayTick()
            default: break
            }
        }
        timers.append(id)
    }

    // MARK: Snapshot moments (§6)

    /// The prompt at rest, if a hook is set: arm time + 400 (a parked prompt: posted + 400).
    private func settle(_ p: Prompt) {
        guard checkpoint != nil else { return }
        let parked: Bool
        if case .parked = p.ask { parked = true } else { parked = false }
        let at = (parked || !p.armAt.isFinite ? p.at : p.armAt) + 400
        let id = clock.schedule(at: max(at, clock.now)) { [weak self] in
            guard let self, self.host.stage.prompts.contains(where: { $0.id == p.id }) else { return }
            self.checkpoint?(p, self.host.stage, .settled)
        }
        timers.append(id)
    }

    /// The walk's named checkpoints for this prompt's kind, at the first event that reaches them.
    private func named(_ p: Prompt, after e: GestureEvent) {
        guard let hook = checkpoint, let all = walk.checkpoints else { return }
        let stage = host.stage
        for c in all where c.ask == p.ask.kind && !fired.contains(c.name) {
            if let target = c.progress {
                guard case .progress(let v) = e, v >= target else { continue }
                fired.insert(c.name)
                if let item = p.ask.item.flatMap({ stage.item($0) }) {
                    stage.setProgress(item, target)
                    hook(p, stage, .named(c.name))
                    stage.setProgress(item, v)
                } else {
                    hook(p, stage, .named(c.name))
                }
            } else {
                fired.insert(c.name)
                hook(p, stage, .named(c.name))
            }
        }
    }

    private func result(_ outcome: WalkOutcome) -> WalkResult {
        let staged = host.stage.staged
        return WalkResult(outcome: outcome, transcript: host.stage.transcript ?? Transcript(), phone: phone.get(),
                          requests: log?.entries ?? [], stagedStrings: staged.flatMap(\.strings), staged: staged)
    }
}
