// FlowHost on B's boot (architecture.md 3.10; stream C's first gate): what start() runs beside the boot, restart(),
// the scene (the cover, the live clock, err-retry, the night check, the foreground sync), dayTick (the 04:00 turn, the
// three-hour disclosure, the outbox's due records) and the purchases listener. Most tests launch on `Rig.keeping`: the
// "lit" seed's account, and a phone that tended its lamp tonight, so B's boot reads /api/me, finds the lamp burning and
// parks at rest with no prompt (`Rig.toPark` is empty); a later night tends it first (`Rig.laterNight`). A plain Rig
// is a first launch: its boot waits on its first prompt, which those tests leave unanswered. Walks F24b, N12b and N17
// take the same paths through the host.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// FlowHost on a FakeServer, a FakePurchases and memory stores, on virtual time. Prompts are answered by the walk
/// policy, as WalkRunner answers them.
@MainActor final class Rig {
    /// The answers that take a launch to its park: none. On a `keeping` phone the boot parks at rest by itself; a
    /// first launch's boot waits on its first prompt (the invitation's field, or the arrival).
    static let toPark: [WalkAnswer] = []
    /// A later night on a `keeping` phone, to its rest (as walk N03's): the main screen's lamp row (Tend the lamp), how
    /// it was (the same), the tap, no words for the lamp, the hold that tends it, Rest, and back on the main screen,
    /// which parks with the lamp lit until tomorrow night.
    static let laterNight: [WalkAnswer] = [.clicked(""), .choose("same"), .tap, .text(nil), .hold(nil), .tap]

    /// The "lit" seed's account (its chart, and a lamp sealed yesterday, tended once), on a phone that has been here
    /// before: the seed's chart (mansion 0, the first guardian), the warm-up, the guardian invited, and the seed's lamp
    /// tended tonight (night 2), on the phone and on the server alike. B's boot reads /api/me, raises the disclosure
    /// (every launch does, on its first screen), and the main screen finds the lamp tended tonight and parks, with no
    /// prompt.
    static func keeping(start: String = "2026-12-10T21:30:00", faults: [WalkFault] = [],
                        buys: [WalkAnswer.Buy] = []) async throws -> Rig {
        let rig = Rig(start: start, server: FakeServerConfig(ai: false, seed: "lit"), faults: faults, buys: buys)
        let lit = try #require(try await rig.server.me()?.litLamp)
        let now = rig.day.now()
        let tonight = FlowHost.civilNight(now, zone: rig.day.zone)
        #expect(try await rig.server.tend(TendRequest(id: lit.id, day: tonight)) == .tended(night: 2, missed: false))
        Reconcile.apply([.adopt(lit)], phone: rig.phone, outbox: rig.host.services.outbox, day: rig.day)
        rig.phone.set {
            $0.chart = Chart(birth: DayKey(y: 1994, m: 3, d: 2)!, natal: 0, guardian: GuardianKey.allCases[0])
            $0.warm = Warm(bucket: .even, ms: 4200, object: .lamp, first: .lamp, switched: false)
            $0.invited = true
            $0.lamp?.night = 2
            $0.lamp?.lastDay = tonight
            $0.lamp?.lastAt = (now.timeIntervalSince1970 - 3600) * 1000
        }
        #expect(rig.phone.get().lamp?.id == FakeServer.seedLampID)
        return rig
    }

    let clock: VirtualClock
    let day: WalkDayClock
    let tokens: MemoryTokenStore
    let log: RequestLog
    let server: FakeServer
    let phone: MemoryPhoneStore
    let store: MemoryOutboxStore
    let shop: FakePurchases
    let host: FlowHost
    /// The answers for the prompts still to come, in order.
    var answers: [WalkAnswer] = []
    private(set) var posted: [Prompt] = []
    private(set) var failure: String?
    private var timers: [TimerID] = []

    /// `start`: local time in `zone`. `buys`: what the App Store answers to each purchase.
    init(start: String = "2026-12-10T21:30:00", zone: String = "America/New_York",
         server config: FakeServerConfig = FakeServerConfig(ai: false), faults: [WalkFault] = [], buys: [WalkAnswer.Buy] = []) {
        let tz = TimeZone(identifier: zone)!
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tz
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let clock = VirtualClock(pace: .normal)
        let day = WalkDayClock(start: f.date(from: start)!, zone: tz, clock: clock)
        let tokens = MemoryTokenStore()
        let log = RequestLog()
        let server = FakeServer(config, day: day, clock: clock, tokens: tokens, faults: faults, log: log, oracle: .standIn)
        let phone = MemoryPhoneStore()
        let store = MemoryOutboxStore()
        let shop = FakePurchases(script: buys, offers: nil, canPay: true)
        let services = Services(api: server, tokens: tokens, phone: phone, outbox: Outbox(store: store, api: server, day: day),
                                day: day, purchases: shop, haptics: SilentHaptics(), links: RecordingLinks(),
                                storefront: FixedStorefront("USA"), languages: ["en-US"],
                                session: config.session == "open" ? .open : .invite)
        self.clock = clock
        self.day = day
        self.tokens = tokens
        self.log = log
        self.server = server
        self.phone = phone
        self.store = store
        self.shop = shop
        host = FlowHost(services: services, clock: clock, flags: FlowFlags(), record: true)
        host.stage.onPrompt = { [unowned self] p in self.plan(p) }
    }

    /// The app opened: start(), and the boot answered to its park.
    func launch() async {
        answers = Self.toPark
        host.start()
        await settle(until: { self.host.parked })
    }

    /// Until a launch other than `old` is parked, or nothing moves.
    func settleRelaunched(from old: Flow) async {
        await settle(until: { self.host.flow !== old && !self.host.restarting && self.host.parked })
    }

    /// The walk's `tick`: the day clock to the next `HH:mm`, then the host's minute check.
    func tick(_ hhmm: String) {
        day.tick(to: WalkDayClock.time(hhmm)!)
        host.dayTick()
    }

    /// Stage time passes, and the day clock with it.
    func pass(_ ms: StageMS) async {
        let until = clock.now + ms
        timers.append(clock.schedule(at: until) {})
        await settle(until: { self.clock.now >= until })
    }

    /// Moves virtual time only when every tracked task waits, until `done` or nothing is left to wake.
    func settle(until done: () -> Bool = { false }) async {
        var idle = 0
        var spins = 0
        while !done() && spins < 200_000 {
            spins += 1
            if clock.ledger.quiet {
                if clock.advance() { idle = 0; continue }
                idle += 1
                if idle > 50 { return }
            } else {
                idle = 0
            }
            await Task.yield()
        }
    }

    /// The requests since `mark` (a count of log entries) as "METHOD path", the funnel's events left out.
    func requests(since mark: Int = 0) -> [String] {
        log.entries.dropFirst(mark).filter { $0.path != "/api/event" }.map { $0.method + " " + $0.path }
    }

    var said: [String] { StillburnFlowTests.said(host.stage) }

    /// The app killed: every timer, prompt and tracked task ends (WalkRunner.kill).
    func end() async {
        for t in timers { clock.cancel(t) }
        timers = []
        host.purchases.stop()
        host.cancel()
        host.stage.cancelAll()
        await host.stop()
        var spins = 0
        while (clock.ledger.live > 0 || clock.ledger.blocked > 0) && spins < 10_000 {
            spins += 1
            await Task.yield()
        }
    }

    private func plan(_ p: Prompt) {
        posted.append(p)
        if case .parked = p.ask { return }
        guard !answers.isEmpty else { return }
        let a = answers.removeFirst()
        let steps: [WalkStep]
        do { steps = try WalkPolicy.steps(p, answer: a, stage: host.stage) } catch {
            failure = String(describing: error)
            return
        }
        for step in steps {
            timers.append(clock.schedule(at: max(step.at, clock.now)) { [weak self] in
                guard let stage = self?.host.stage else { return }
                switch step.what {
                case .event(let e): stage.press(p.id, e)
                case .reply(let r): stage.answer(p.id, r)
                }
            })
        }
    }
}

/// The transcript's lines without their time column.
func said(_ stage: Stage) -> [String] {
    (stage.transcript?.render() ?? "").split(separator: "\n").map { line in
        line.drop { $0 == " " }.drop { $0.isNumber || $0 == "." }.trimmingCharacters(in: .whitespaces)
    }
}

@MainActor private func today(_ rig: Rig) -> DayKey { FlowHost.civilNight(rig.day.now(), zone: rig.day.zone) }

// MARK: start and restart

@Test func startRunsTheLaunchsWorkBesideTheBoot() async throws {
    let rig = try await Rig.keeping()
    let account = try #require(try await rig.server.me()?.appAccountToken)
    // Left from the last launch: tonight's tend, kept by the outbox when its answer was lost, and a purchase the App
    // Store still holds unfinished.
    let lamp = try #require(rig.phone.get().lamp)
    rig.store.save([.tend(TendRequest(id: FakeServer.seedLampID, day: today(rig)), lamp: lamp.local,
                          at: rig.day.now().addingTimeInterval(-3600))])
    let bought = rig.shop.make(.one, account: account)
    rig.shop.leaveUnfinished(bought)
    let mark = rig.log.entries.count
    await rig.launch()
    #expect(rig.failure == nil)
    #expect(rig.host.parked, "the boot ran to its park beside the launch's work")
    let sent = rig.requests(since: mark)
    #expect(sent.filter { $0 != "GET /api/me" } == ["POST /api/lamp/tend", "POST /api/iap/verify"],
            "the outbox first, then the unfinished purchases; under the invite policy no session is made")
    #expect(sent.filter { $0 == "GET /api/me" }.count == 1, "the boot's own read, beside them")
    #expect(rig.store.load().isEmpty)
    #expect(rig.shop.finished == [bought.transactionID])
    let who = try #require(rig.server.currentAccount)
    #expect(rig.server.walletOf(who)?.bought == 1)
    await rig.end()
}

@Test func underTheOpenPolicyTheAccountIsMadeAtLaunchAndKept() async throws {
    let rig = Rig(server: FakeServerConfig(ai: false, session: "open"))
    await rig.launch()
    // The boot's own read finds the account: it waits for the launch's session (FlushingAPI.session).
    #expect(rig.requests() == ["POST /api/session", "GET /api/me", "GET /api/me"],
            "the account made at launch and read, then the boot's own read")
    #expect(rig.host.flow.me != nil && rig.tokens.load() != nil)
    #expect(rig.posted.last?.ask.kind == "tap", "a first launch: the boot waits on the arrival, not on the gate")
    let old = rig.host.flow
    let mark = rig.log.entries.count
    rig.answers = Rig.toPark
    await rig.host.restart()
    await rig.settleRelaunched(from: old)
    #expect(rig.requests(since: mark) == ["GET /api/me", "GET /api/me"],
            "the stored token is still known: no second account; the launch reads it, and so does the boot")
    #expect(rig.server.accounts == 1 && rig.host.flow.me != nil)
    await rig.end()
}

/// The merge of B (2026-12-11): under `.open` the launch makes the account beside the boot, and the boot's first read
/// waits for it. The server here answers the join two seconds late (the account is made at once, the answer and its
/// token come later). Sent at once, the boot's read would find no account (401), and the first launch would ask for an
/// invitation; it waits, finds the account, and the first launch goes to the arrival.
@Test func underTheOpenPolicyTheBootsFirstReadWaitsForALateJoin() async throws {
    let rig = Rig(server: FakeServerConfig(ai: false, session: "open"), faults: [WalkFault(call: "join", delayMs: 2000)])
    await rig.launch()
    #expect(rig.log.entries.filter { $0.path != "/api/event" }.map { "\($0.method) \($0.path) \($0.status)" }
            == ["POST /api/session 201", "GET /api/me 200", "GET /api/me 200"],
            "the account made and read at launch, then the boot's own read")
    #expect(!rig.posted.contains { $0.ask.kind == "text" } && !rig.said.contains { $0.contains(GATE.line) },
            "no invitation's field")
    #expect(rig.posted.last?.ask.kind == "tap", "a first launch: the boot waits on the arrival")
    #expect(rig.server.accounts == 1 && rig.host.flow.me != nil && rig.tokens.load() != nil)
    await rig.end()
}

@Test func aRestartClearsTheStageAndRunsTheLaunchAgain() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let old = rig.host.flow
    // A tend that failed in this launch: the next launch tries it again at once.
    rig.host.services.outbox.enqueue(.tend(TendRequest(id: FakeServer.seedLampID, day: today(rig)), lamp: UUID(),
                                           at: rig.day.now()))
    let mark = rig.log.entries.count
    rig.answers = Rig.toPark
    await rig.host.restart()
    await rig.settleRelaunched(from: old)
    #expect(rig.host.flow !== old && rig.host.parked && !rig.host.restarting && rig.host.main != nil)
    #expect(rig.said.filter { $0 == "relaunch" }.count == 1)
    #expect(rig.posted.filter { $0.ask.kind == "parked" }.count == 2, "the rest, once in each launch")
    #expect(rig.requests(since: mark).sorted() == ["GET /api/me", "POST /api/lamp/tend"], "the tend; the boot's read")
    #expect(rig.store.load().isEmpty)
    await rig.end()
}

@Test func aRestartAskedFromInsideTheLaunchHappensOnce() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let old = rig.host.flow
    rig.answers = Rig.toPark
    old.requestRestart()
    old.requestRestart()
    #expect(rig.host.restarting, "from the moment it is asked for, the launch is ending, not finished")
    await rig.settleRelaunched(from: old)
    #expect(rig.said.filter { $0 == "relaunch" }.count == 1)
    #expect(rig.host.flow !== old && rig.host.parked)
    await rig.end()
}

// MARK: Purchases

@Test func theListenerStartsOnceAndACountedPurchaseReachesTheFlow() async throws {
    let rig = Rig(server: FakeServerConfig(ai: false, session: "open"), buys: [WalkAnswer.Buy(product: .one, outcome: .pending)])
    await rig.launch()
    for _ in 0..<2 {
        let old = rig.host.flow
        rig.answers = Rig.toPark
        await rig.host.restart()
        await rig.settleRelaunched(from: old)
    }
    let me = try #require(rig.host.flow.me)
    #expect(me.wallet.bought == 0)
    let token = try #require(me.accountToken)
    let outcome = try await rig.shop.buy(.one, account: token)
    guard case .pending = outcome else { Issue.record("\(outcome)"); return }
    let mark = rig.log.entries.count
    rig.shop.approvePending()
    await rig.settle(until: { !rig.shop.finished.isEmpty })
    await rig.settle()
    #expect(rig.requests(since: mark) == ["POST /api/iap/verify"], "one listener for the app's life, after three launches")
    #expect(rig.shop.finished.count == 1)
    #expect(rig.host.flow.me?.wallet.bought == 1, "the flow's /api/me carries the new wallet")
    let who = try #require(rig.server.currentAccount)
    #expect(rig.host.flow.me?.wallet == rig.server.walletOf(who))
    await rig.end()
}

@Test func theScriptsCallThroughTheFlushingAPIAndVerifyIsTheCoordinators() async throws {
    let rig = Rig(server: FakeServerConfig(ai: false, seed: "lit"))
    #expect(rig.host.flow.s.api is FlushingAPI)
    #expect(rig.host.services.api is FakeServer)
    let account = try #require(try await rig.server.me()?.appAccountToken)
    let p = rig.shop.make(.three, account: account)
    rig.shop.leaveUnfinished(p)
    let outcome = await rig.host.services.verify(p)
    let who = try #require(rig.server.currentAccount)
    let wallet = try #require(rig.server.walletOf(who))
    #expect(outcome == .counted(wallet))
    #expect(rig.shop.finished == [p.transactionID])
    // A script's successful call flushes what the outbox holds.
    rig.host.services.outbox.enqueue(.profile(ProfileRequest(mansion: 3, guardian: .manjushri), at: rig.day.now()))
    _ = try await rig.host.flow.s.api.me()
    await rig.settle()
    #expect(rig.store.load().isEmpty)
    #expect(rig.server.profile(of: who)?.mansion == 3)
    await rig.end()
}

// MARK: The scene

@Test func theSceneCoversTheStageAndPausesALiveClock() async {
    let live = LiveClock(pace: .normal)
    let day = WalkDayClock(start: Date(timeIntervalSince1970: 1_765_420_200), zone: TimeZone(identifier: "UTC")!, clock: live)
    let api = NullAPI()
    let services = Services(api: api, tokens: MemoryTokenStore(), phone: MemoryPhoneStore(),
                            outbox: Outbox(store: MemoryOutboxStore(), api: api, day: day), day: day, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                            languages: ["en-US"], session: .invite)
    let host = FlowHost(services: services, clock: live, flags: FlowFlags(), record: true)
    #expect(!host.covered && !live.paused && host.phase == .active)
    host.scene(.inactive)
    #expect(host.covered && live.paused && host.phase == .inactive)
    host.scene(.background)
    #expect(host.covered && live.paused)
    host.scene(.active)
    #expect(!host.covered && !live.paused && host.phase == .active)
    #expect(said(host.stage).suffix(3) == ["phase inactive", "phase background", "phase active"])
    host.stage.cancelAll()
    await host.stop()
}

@Test func returningToActiveFlushesResendsReadsMeAndReconciles() async throws {
    let rig = try await Rig.keeping()
    let account = try #require(try await rig.server.me()?.appAccountToken)
    await rig.launch()
    let old = rig.host.flow
    #expect(rig.phone.get().lamp?.id == FakeServer.seedLampID, "the boot read /api/me and reconciled at launch")
    rig.host.scene(.inactive)
    rig.host.scene(.background)
    // While away: the phone lost its lamp, a profile call failed, and a purchase made on the App Store was left
    // unfinished.
    rig.phone.set { $0.lamp = nil }
    rig.host.services.outbox.enqueue(.profile(ProfileRequest(mansion: 11, guardian: .acala), at: rig.day.now()))
    let bought = rig.shop.make(.one, account: account)
    rig.shop.leaveUnfinished(bought)
    let mark = rig.log.entries.count
    rig.host.scene(.active)
    await rig.settle()
    #expect(rig.requests(since: mark) == ["POST /api/profile", "POST /api/iap/verify", "GET /api/me"])
    #expect(rig.store.load().isEmpty && rig.shop.finished == [bought.transactionID])
    let who = try #require(rig.server.currentAccount)
    #expect(rig.server.profile(of: who)?.mansion == 11)
    // The lit lamp the phone lacked is adopted (contract A.3, row 1), and the flow holds the fresh /api/me.
    #expect(rig.phone.get().lamp?.id == FakeServer.seedLampID)
    #expect(rig.host.flow === old && rig.host.flow.me?.wallet.bought == 1)
    #expect(!rig.said.contains("relaunch"))
    await rig.end()
}

/// Merge review 8: the phone let its lamp go (the vow returned on night 8) and the close failed. On the return the
/// close fails again (a 500, kept) and /api/me still shows the lamp lit: it is not adopted back, since the phone did not
/// lose it. Once the close lands, nothing is archived twice.
@Test func aLampLetGoWhileItsCloseWaitsIsNotAdoptedOnTheReturn() async throws {
    let rig = try await Rig.keeping(faults: [WalkFault(call: "close", status: 500)])
    await rig.launch()
    let lit = try #require(try await rig.server.me()?.litLamp)
    for n in 1...6 {
        _ = try await rig.server.tend(TendRequest(id: lit.id, day: Rules.addDays(lit.sealedDay, n)))
    }
    #expect(try await rig.server.me()?.litLamp?.night == 7)
    let past = [PastLamp(day: lit.sealedDay, outcome: .returned)]
    rig.phone.set { $0.lamp = nil; $0.past = past }
    let close = CloseRequest(id: lit.id, outcome: .returned, day: Rules.addDays(lit.sealedDay, 7))
    rig.host.services.outbox.enqueue(.close(close, lamp: UUID(), at: rig.day.now()))
    func away() async {
        rig.host.scene(.inactive)
        rig.host.scene(.background)
        rig.host.scene(.active)
        await rig.settle()
    }
    var mark = rig.log.entries.count
    await away()
    #expect(rig.requests(since: mark) == ["POST /api/lamp/close", "GET /api/me"])
    #expect(rig.phone.get().lamp == nil, "not adopted back")
    #expect(rig.store.load().map(\.kind) == [.close])
    // Two minutes on, the close lands; the next return finds nothing lit and nothing to archive.
    await rig.pass(120_000)
    mark = rig.log.entries.count
    await away()
    #expect(rig.requests(since: mark) == ["POST /api/lamp/close", "GET /api/me"])
    #expect(rig.server.status(ofLamp: lit.id) == .returned)
    #expect(rig.phone.get().lamp == nil && rig.phone.get().past == past)
    #expect(rig.store.load().isEmpty)
    await rig.end()
}

/// The review of 2026-12-10 (C12): a close is written into the outbox before it goes out. The app is killed while the
/// call is on its way (it has not reached the server a minute on, and nothing is cancelled, so no catch runs):
/// the record is still in the outbox's file, the next launch's forced flush sends it before anything reads /api/me,
/// and nothing is left lit to adopt. The killed call's late answer changes nothing.
@Test func aCloseKilledInFlightIsSentByTheNextLaunch() async throws {
    let h = Harness()
    let day = WalkDayClock(start: Date(timeIntervalSince1970: 1_765_420_200), zone: TimeZone(identifier: "UTC")!, clock: h.clock)
    let tokens = MemoryTokenStore(), log = RequestLog(), phone = MemoryPhoneStore(), store = MemoryOutboxStore()
    let server = FakeServer(FakeServerConfig(ai: false, seed: "seventh"), day: day, clock: h.clock, tokens: tokens,
                            faults: [WalkFault(call: "close", delayMs: 60_000, offline: true)], log: log, oracle: .standIn)
    func launch() -> Outbox {
        let outbox = Outbox(store: store, api: server, day: day)
        outbox.attach(phone: phone)
        outbox.launched()
        return outbox
    }
    let services = Services(api: server, tokens: tokens, phone: phone, outbox: launch(), day: day, purchases: NoPurchases(),
                            haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                            languages: ["en-US"], session: .invite)
    let flow = Flow(stage: h.stage, services: services, flags: FlowFlags())
    // "Not yet" on the seventh night; a night later the lamp is let go.
    let lit = try #require(try await server.me()?.litLamp)
    let lamp = StoredLamp(id: lit.id, night: 7, lastDay: lit.lastDay, lastAt: 0, vow: "no", reading: Reconcile.reading(lit))
    phone.set { $0.lamp = lamp }
    flow.letGo(lamp)
    #expect(store.load().map(\.kind) == [.close], "queued before it is sent")
    #expect(phone.get().lamp == nil && phone.get().past == [PastLamp(day: lit.sealedDay, outcome: .tied)])
    // Its call goes out and has not arrived when the app is killed.
    for _ in 0..<100 { await Task.yield() }
    #expect(server.status(ofLamp: lit.id) == .lit)
    #expect(store.load().map(\.kind) == [.close], "still queued while in flight")
    // The next launch: its outbox, on the same file, flushes first (FlowHost.launch).
    #expect(await launch().flush(force: true) == [.close: 1])
    #expect(server.status(ofLamp: lit.id) == .tied && store.load().isEmpty)
    let me = try #require(try await server.me())
    #expect(Reconcile.plan(phone: phone.get(), me: me, today: Civil.night(of: day.now(), in: day.zone)).isEmpty)
    // The killed launch's call fails at last (here, where nothing was killed): its record is gone, nothing changes.
    await h.settle()
    #expect(server.status(ofLamp: lit.id) == .tied && store.load().isEmpty)
}

/// The review of 2026-12-10: the vow returned, the lamp archived, and its close lost with the app while in flight, so
/// nothing waits in the outbox. On the return /api/me still shows the lamp lit at its seventh night: it is not adopted
/// back, and its close is sent again behind /api/me. The next return finds nothing to do.
@Test func aLampLetGoWhoseCloseWasLostIsNotAdoptedAndItsCloseIsSentAgain() async throws {
    let rig = Rig(server: FakeServerConfig(ai: false, seed: "seventh"))
    await rig.launch()
    let lit = try #require(try await rig.server.me()?.litLamp)
    #expect(lit.night == 7)
    let past = [PastLamp(day: lit.sealedDay, outcome: .returned)]
    rig.phone.set { $0.lamp = nil; $0.past = past }
    func away() async {
        rig.host.scene(.inactive)
        rig.host.scene(.background)
        rig.host.scene(.active)
        await rig.settle()
    }
    var mark = rig.log.entries.count
    await away()
    #expect(rig.requests(since: mark) == ["GET /api/me", "POST /api/lamp/close"])
    #expect(rig.server.status(ofLamp: lit.id) == .returned)
    #expect(rig.phone.get().lamp == nil, "not adopted back")
    #expect(rig.phone.get().past == past && rig.store.load().isEmpty)
    mark = rig.log.entries.count
    await away()
    #expect(rig.requests(since: mark) == ["GET /api/me"])
    #expect(rig.phone.get().lamp == nil && rig.phone.get().past == past)
    await rig.end()
}

/// The return waits for a flush already running (the minute tick's), so /api/me is read after the outbox's turn
/// (merge review 8), not beside it.
@Test func theReturnWaitsForAFlushAlreadyRunning() async throws {
    let rig = try await Rig.keeping(faults: [WalkFault(call: "profile", delayMs: 5000)])
    await rig.launch()
    rig.host.services.outbox.enqueue(.profile(ProfileRequest(mansion: 11, guardian: .acala), at: rig.day.now()), tried: false)
    let mark = rig.log.entries.count
    rig.tick("21:59")
    await Task.yield()
    rig.host.scene(.inactive)
    rig.host.scene(.background)
    rig.host.scene(.active)
    await rig.settle()
    #expect(rig.requests(since: mark) == ["POST /api/profile", "GET /api/me"])
    #expect(rig.store.load().isEmpty)
    await rig.end()
}

@Test func anErrorScreenStartsTheLaunchAgainOnTheReturn() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let stage = rig.host.stage
    let old = rig.host.flow
    _ = stage.spawn { _ = try await stage.screen(.err) }
    await rig.settle(until: { stage.showsError })
    #expect(stage.showsError)
    rig.host.scene(.background)
    let mark = rig.log.entries.count
    rig.answers = Rig.toPark
    rig.host.scene(.active)
    await rig.settleRelaunched(from: old)
    #expect(rig.said.filter { $0 == "relaunch" }.count == 1)
    #expect(!stage.showsError && rig.host.parked)
    #expect(rig.requests(since: mark).filter { $0 == "GET /api/me" }.count == 1,
            "only the new launch's own read: err-retry relaunches; it is not the foreground sync")
    await rig.end()
}

@Test func aParkedFlowStartsAgainWhenTheNightTurnedWhileAway() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let old = rig.host.flow
    rig.host.scene(.background)
    rig.day.tick(to: WalkDayClock.time("04:30")!)
    let mark = rig.log.entries.count
    rig.answers = Rig.laterNight
    rig.host.scene(.active)
    await rig.settleRelaunched(from: old)
    #expect(rig.failure == nil)
    #expect(rig.host.flow !== old && rig.host.parked)
    #expect(rig.said.filter { $0 == "relaunch" }.count == 1)
    #expect(rig.requests(since: mark).filter { $0 == "GET /api/me" }.count == 1,
            "only the new launch's own read, before it tends the lamp: the foreground sync does not run")
    #expect(rig.phone.get().lamp?.night == 3)
    await rig.end()
}

@Test func theSameNightOrAnOpenPromptIsNotStartedAgain() async throws {
    // Away past midnight but back before 04:00: the same civil night, so the foreground sync runs instead.
    let rig = try await Rig.keeping()
    await rig.launch()
    #expect(rig.host.parked)
    let old = rig.host.flow
    rig.host.scene(.background)
    rig.day.tick(to: WalkDayClock.time("03:30")!)
    let mark = rig.log.entries.count
    rig.host.scene(.active)
    await rig.settle()
    #expect(rig.host.flow === old && !rig.said.contains("relaunch"))
    #expect(rig.requests(since: mark) == ["GET /api/me"], "resume-active reads /api/me")
    await rig.end()

    // A flow waiting on a prompt, not parked, is never started again, whatever the night.
    let open = Rig()
    open.host.start()
    await open.settle(until: { !open.posted.isEmpty })
    let first = open.host.flow
    open.host.scene(.background)
    open.day.tick(to: WalkDayClock.time("04:30")!)
    open.host.scene(.active)
    await open.settle()
    #expect(open.host.flow === first && !open.said.contains("relaunch"))
    await open.end()
}

// MARK: The minute tick

@Test func theFourOClockTurnStartsAParkedFlowAgain() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let old = rig.host.flow
    rig.tick("23:59")
    rig.tick("03:59")
    await rig.settle()
    #expect(rig.host.flow === old, "until 04:00 it is still the night of the 10th")
    rig.answers = Rig.laterNight
    rig.tick("04:00")
    await rig.settleRelaunched(from: old)
    #expect(rig.failure == nil)
    #expect(rig.host.flow !== old && rig.host.parked)
    #expect(rig.said.filter { $0.hasPrefix("tick") || $0 == "relaunch" } == ["tick 23:59", "tick 03:59", "tick 04:00", "relaunch"])
    // The new launch began in the night of the 11th: the next tick leaves it be.
    let now = rig.host.flow
    rig.tick("05:00")
    await rig.settle()
    #expect(rig.host.flow === now)
    await rig.end()
}

@Test func theFourOClockTurnLeavesAFlowThatIsNotParked() async {
    let rig = Rig()
    rig.host.start()
    await rig.settle(until: { !rig.posted.isEmpty })
    let first = rig.host.flow
    rig.tick("04:01")
    await rig.settle()
    #expect(rig.host.flow === first && !rig.said.contains("relaunch"))
    await rig.end()
}

@Test func theDisclosureIsRaisedAgainAfterThreeHoursInOneSitting() async throws {
    let rig = try await Rig.keeping(start: "2026-12-10T18:00:00")
    await rig.launch()
    let stage = rig.host.stage
    #expect(rig.host.parked)
    #expect(stage.disclosureAt != nil, "every launch raises it on its first screen, the main screen at rest included")
    rig.tick("19:00")
    // A raise after it (by hand here: the scripts raise it only as a launch begins) is seen by the host at its next
    // tick.
    stage.raiseDisclosure()
    let byScript = stage.disclosureAt
    rig.tick("19:01")
    rig.tick("21:30")
    #expect(stage.disclosureAt == byScript, "three hours since the sitting began, but not since the last disclosure")
    await rig.pass(1000)
    rig.tick("22:01")
    let raised = stage.disclosureAt
    #expect(raised != byScript && raised == stage.clock.now, "three hours since the last one: raised again")
    #expect(stage.disclosureEnd == nil, "a raise starts the line again")
    await rig.pass(1000)
    rig.tick("01:00")
    #expect(stage.disclosureAt == raised)
    await rig.pass(1000)
    rig.tick("01:02")
    #expect(stage.disclosureAt != raised && stage.disclosureAt == stage.clock.now)
    #expect(!rig.said.contains { $0.hasPrefix("disclos") }, "view-only: nothing is logged")
    await rig.end()
}

@Test func aReturnToActiveBeginsANewSitting() async throws {
    let rig = try await Rig.keeping(start: "2026-12-10T18:00:00")
    await rig.launch()
    let stage = rig.host.stage
    // The launch raises it on its first screen; the host sees it at its next tick.
    let atLaunch = stage.disclosureAt
    #expect(rig.host.parked && atLaunch != nil)
    rig.tick("18:01")
    rig.tick("20:00")
    rig.host.scene(.background)
    rig.host.scene(.active)
    await rig.settle()
    rig.tick("21:30")
    #expect(stage.disclosureAt == atLaunch, "three and a half hours since the launch's line, one and a half since she came back")
    rig.tick("23:00")
    #expect(stage.disclosureAt != atLaunch)
    await rig.end()
}

@Test func aTickSendsWhatTheOutboxHasDue() async throws {
    let rig = try await Rig.keeping()
    await rig.launch()
    let mark = rig.log.entries.count
    rig.tick("21:40")
    await rig.settle()
    #expect(rig.requests(since: mark).isEmpty, "nothing queued, nothing sent")
    rig.host.services.outbox.enqueue(.tend(TendRequest(id: FakeServer.seedLampID, day: today(rig)), lamp: UUID(),
                                           at: rig.day.now()))
    #expect(!rig.host.services.outbox.hasDue, "its first retry is 30 s away")
    rig.tick("21:41")
    await rig.settle()
    #expect(rig.requests(since: mark) == ["POST /api/lamp/tend"])
    #expect(rig.store.load().isEmpty)
    #expect(rig.said.filter { $0.hasPrefix("tick") } == ["tick 21:40", "tick 21:41"])
    await rig.end()
}
