// One suite of API behaviours, run on every implementation (architecture.md 5.8): FakeServer always, here, and the
// real server through HTTPStillburnAPI against serve-local.mjs in LiveTests when STILLBURN_LIVE names its info.json.
// It covers wallet arithmetic, one lit lamp, the tend and close windows, the daily limits, the error mapping and the
// finish answers. Below it, what only FakeServer can show (its clock moves, its faults, its seeds).

import Foundation
import Testing
import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// How a minted transaction is broken on purpose.
nonisolated enum MintBend: String, Codable, Sendable {
    case bundle, environment, product, quantity, root, signature
}

/// One server the suite runs against, and the one client it is called through.
protocol Backend: AnyObject {
    var name: String { get }
    var api: StillburnAPI { get }
    var tokens: TokenStore { get }
    /// The server's own day (a midnight boundary, in its zone).
    var today: DayKey { get }
    /// Forgets the session and joins with the invitation: a new account.
    func newAccount() async throws
    /// A transaction from the stand-in App Store, bought for `account` (an appAccountToken), with the given id or the
    /// store's next.
    func mint(_ product: ProductID, account: String?, id: UInt64?, bend: MintBend?) async throws -> String
    /// Moves the server's clock by whole days; false when this backend cannot (a live server).
    func travel(days: Int) -> Bool
}

extension Backend {
    func mint(_ product: ProductID, account: String?, bend: MintBend? = nil) async throws -> String {
        try await mint(product, account: account, id: nil, bend: bend)
    }

    /// The account's appAccountToken, from /api/me.
    func account() async throws -> String {
        try #require(try await api.me()?.appAccountToken)
    }

    func lamp(_ day: DayKey) -> LampRequest {
        LampRequest(sealedDay: day, door: .work, shadow: .above, block: .hiddenHand, remedy: .seal, lot: 46, grade: .tight,
                    loosenNight: 5, matter: nil)
    }
}

/// The failure a call ended with, or nil when it succeeded.
func failure(_ body: () async throws -> Void) async -> APIFailure? {
    do {
        try await body()
        return nil
    } catch let f as APIFailure {
        return f
    } catch {
        return .decoding("not an APIFailure: \(error)")
    }
}

/// FakeServer, with the stand-in oracle (A's rules are not needed for these behaviours).
final class FakeBackend: Backend {
    let name = "FakeServer"
    let clock: TestDayClock
    let server: FakeServer
    let tokens: TokenStore
    private var nextID: UInt64 = 2_000_000_200_000_000

    init(_ config: FakeServerConfig = FakeServerConfig(ai: true, provider: "Example Model Co"), day: String = "2026-12-10") {
        clock = TestDayClock(day: day)
        let tokens = MemoryTokenStore()
        self.tokens = tokens
        server = FakeServer(config, day: clock, tokens: tokens, oracle: .standIn)
    }

    var api: StillburnAPI { server }
    var today: DayKey { clock.today }

    func newAccount() async throws {
        tokens.clear()
        _ = try await server.join(invite: FakeServer.inviteCode)
    }

    func mint(_ product: ProductID, account: String?, id: UInt64?, bend: MintBend?) async throws -> String {
        let n = id ?? nextID
        if id == nil { nextID += 1 }
        var t = FakeStore.Transaction(id: n, product: product.rawValue, account: account)
        switch bend {
        case .bundle: t.bundle = "app.test.other"
        case .environment: t.environment = "Xcode"
        case .product: t.product = "stillburn.lamp.nine"
        case .quantity: t.quantity = 11
        case .root: return FakeStore.sign(t, chain: ["fake-leaf", "fake-intermediate", "another-root"])
        case .signature: return FakeStore.sign(t, badSignature: true)
        case nil: break
        }
        return FakeStore.sign(t)
    }

    func travel(days: Int) -> Bool {
        clock.advance(days: days)
        return true
    }
}

/// The behaviours, each a case so both entry points run every one.
nonisolated enum ConformanceCase: String, CaseIterable, Sendable {
    case walletArithmetic, oneLitLamp, tendAndCloseWindows, dailyLimits, errorMapping, finishAnswers

    @MainActor func run(_ b: Backend) async throws {
        switch self {
        case .walletArithmetic: try await Self.wallet(b)
        case .oneLitLamp: try await Self.oneLit(b)
        case .tendAndCloseWindows: try await Self.windows(b)
        case .dailyLimits: try await Self.limits(b)
        case .errorMapping: try await Self.errors(b)
        case .finishAnswers: try await Self.finish(b)
        }
    }

    @MainActor static func balanced(_ w: WalletDTO) -> Bool {
        w.balance == w.free + w.bought - w.refunded + w.given - w.used
    }

    /// balance = free + bought - refunded + given - used; the first lamp is free; a transaction counts once.
    @MainActor static func wallet(_ b: Backend) async throws {
        try await b.newAccount()
        let fresh = try #require(try await b.api.me()).wallet
        #expect(fresh.free == 1 && fresh.balance == 1 && fresh.used == 0 && balanced(fresh), "\(b.name)")
        #expect(fresh.products == ["stillburn.lamp.one", "stillburn.lamp.three"] && fresh.purchases, "\(b.name)")

        let lit = try await b.api.lightLamp(b.lamp(b.today))
        #expect(lit.night == 1)
        let after = try #require(try await b.api.me()).wallet
        #expect(after.used == 1 && after.balance == 0 && balanced(after), "\(b.name)")

        let three = try await b.mint(.three, account: b.account())
        let v = try await b.api.verifyPurchase(three)
        #expect(v.added && v.lamps == 3 && v.wallet.bought == 3 && v.wallet.balance == 3 && balanced(v.wallet), "\(b.name)")
        let again = try await b.api.verifyPurchase(three)
        #expect(!again.added && again.lamps == 3 && again.wallet.balance == 3, "\(b.name): counted once")
        let one = try await b.api.verifyPurchase(b.mint(.one, account: b.account()))
        #expect(one.added && one.wallet.bought == 4 && one.wallet.balance == 4 && balanced(one.wallet), "\(b.name)")
        #expect(try await b.api.me()?.wallet == one.wallet)
    }

    /// One lit lamp: a second is 409 `lit`; the sealed day must be within two days of the server's; a lamp untended
    /// for more than 14 days lapses when the next is lit, even if a 402 follows.
    @MainActor static func oneLit(_ b: Backend) async throws {
        try await b.newAccount()
        #expect(await failure { _ = try await b.api.lightLamp(b.lamp(b.today.plus(3))) } == .server(.input), "\(b.name)")
        #expect(await failure { _ = try await b.api.lightLamp(b.lamp(b.today.plus(-3))) } == .server(.input), "\(b.name)")
        let first = try await b.api.lightLamp(b.lamp(b.today.plus(-2)))
        #expect(await failure { _ = try await b.api.lightLamp(b.lamp(b.today)) } == .server(.lit), "\(b.name)")
        let me = try #require(try await b.api.me())
        #expect(me.lamps.filter { $0.status == .lit }.map(\.id) == [first.id], "\(b.name)")
        #expect(me.litLamp?.night == 1 && me.litLamp?.lastDay == b.today.plus(-2))

        guard b.travel(days: 15) else { return }
        // The old lamp was last tended 17 days before: it lapses, and with nothing left to light, 402 follows.
        #expect(await failure { _ = try await b.api.lightLamp(b.lamp(b.today)) } == .server(.needsLamp), "\(b.name)")
        let lapsed = try #require(try await b.api.me())
        #expect(lapsed.lamps.first { $0.id == first.id }?.status == .lapsed && lapsed.litLamp == nil, "\(b.name)")
        _ = try await b.api.verifyPurchase(b.mint(.one, account: b.account()))
        let second = try await b.api.lightLamp(b.lamp(b.today))
        #expect(try await b.api.me()?.litLamp?.id == second.id)
    }

    /// Tend: from the sealed day on, never back, however late (the lamp waits through missed nights, server 1eb0923),
    /// the same day `already`, after the seventh `done`, and 409 with its status once the lamp is closed. Close: not
    /// before the seventh tend; tied from that day, returned from the next, however late.
    @MainActor static func windows(_ b: Backend) async throws {
        try await b.newAccount()
        let d = b.today
        let id = try await b.api.lightLamp(b.lamp(d)).id
        #expect(await failure { _ = try await b.api.close(CloseRequest(id: id, outcome: .tied, day: d)) } == .server(.notYet), "\(b.name)")
        #expect(try await b.api.tend(TendRequest(id: id, day: d)) == .already(night: 1), "\(b.name)")
        #expect(await failure { _ = try await b.api.tend(TendRequest(id: id, day: d.plus(-1))) } == .server(.input), "\(b.name)")
        #expect(try await b.api.tend(TendRequest(id: id, day: d.plus(2))) == .tended(night: 2, missed: true), "\(b.name)")
        #expect(try await b.api.tend(TendRequest(id: id, day: d.plus(2))) == .already(night: 2), "\(b.name)")
        #expect(await failure { _ = try await b.api.tend(TendRequest(id: id, day: d.plus(1))) } == .server(.input), "\(b.name)")
        for n in 3...7 {
            #expect(try await b.api.tend(TendRequest(id: id, day: d.plus(n))) == .tended(night: n, missed: false), "\(b.name) \(n)")
        }
        #expect(try await b.api.tend(TendRequest(id: id, day: d.plus(8))) == .done, "\(b.name)")
        #expect(await failure { _ = try await b.api.tend(TendRequest(id: "not-a-lamp", day: d)) } == .server(.lampNotFound), "\(b.name)")
        let seventh = d.plus(7)
        #expect(await failure { _ = try await b.api.close(CloseRequest(id: id, outcome: .returned, day: seventh)) } == .server(.input))
        let closed = try await b.api.close(CloseRequest(id: id, outcome: .returned, day: seventh.plus(31)))
        #expect(closed.status == .returned && closed.already != true, "\(b.name): no latest day")
        let again = try await b.api.close(CloseRequest(id: id, outcome: .tied, day: seventh.plus(32)))
        #expect(again.status == .returned && again.already == true, "\(b.name)")
        #expect(await failure { _ = try await b.api.tend(TendRequest(id: id, day: seventh.plus(32))) }
                == .server(.unexpected(status: 409, code: "returned")), "\(b.name): a closed lamp tends no more")
        #expect(await failure { _ = try await b.api.close(CloseRequest(id: "not-a-lamp", outcome: .tied, day: d)) } == .server(.lampNotFound))
        #expect(try await b.api.me()?.lamps.first { $0.id == id }?.status == .returned)

        // A lamp left untended for two weeks still waits: the next tend is its second night, missed.
        _ = try await b.api.verifyPurchase(b.mint(.one, account: b.account()))
        let late = try await b.api.lightLamp(b.lamp(d)).id
        #expect(try await b.api.tend(TendRequest(id: late, day: d.plus(15))) == .tended(night: 2, missed: true), "\(b.name)")
    }

    /// 40 restatements and 12 readings a UTC day for each person; the next is 429 `limit`.
    @MainActor static func limits(_ b: Backend) async throws {
        try await b.newAccount()
        let restate = RestateRequest(door: .work, shadow: .above, text: "The one above me takes my work as his.", today: b.today)
        for i in 1...40 {
            #expect(await failure { _ = try await b.api.restate(restate) } == nil, "\(b.name) restate \(i)")
        }
        #expect(await failure { _ = try await b.api.restate(restate) } == .server(.limit), "\(b.name)")
        let reading = ReadingRequest(door: .work, shadow: .above, grade: .tight, line: "x", text: "x", object: nil, still: false,
                                     matter: nil)
        for i in 1...12 {
            #expect(await failure { _ = try await b.api.reading(reading) } == nil, "\(b.name) reading \(i)")
        }
        #expect(await failure { _ = try await b.api.reading(reading) } == .server(.limit), "\(b.name)")
    }

    /// The server's answers reach the client as the contract's cases.
    @MainActor static func errors(_ b: Backend) async throws {
        b.tokens.clear()
        #expect(try await b.api.me() == nil, "\(b.name): /api/me is nil without a session")
        #expect(await failure { try await b.api.setProfile(ProfileRequest(mansion: 3, guardian: .acala)) } == .server(.auth))
        #expect(await failure { _ = try await b.api.join(invite: "NOPE-NOPE") } == .server(.invite), "\(b.name)")
        try await b.newAccount()
        #expect(await failure { try await b.api.setProfile(ProfileRequest(mansion: 27, guardian: .acala)) } == .server(.input))
        try await b.api.setProfile(ProfileRequest(mansion: 26, guardian: .acala))
        #expect(try await b.api.me()?.user.mansion == 26)
        #expect(await failure { _ = try await b.api.answerNotice(ConsentRequest(version: "ai-1999-01-01", ai: true, health: true)) }
                == .server(.staleNotice), "\(b.name)")
        let big = RestateRequest(door: .work, shadow: .above, text: String(repeating: "a", count: 17_000), today: b.today)
        #expect(await failure { _ = try await b.api.restate(big) } == .server(.tooLarge), "\(b.name)")
        #expect(await failure { _ = try await b.api.tend(TendRequest(id: "not-a-lamp", day: b.today)) } == .server(.lampNotFound))
        let id = try await b.api.lightLamp(b.lamp(b.today)).id
        #expect(await failure { _ = try await b.api.lightLamp(b.lamp(b.today)) } == .server(.lit))
        #expect(await failure { _ = try await b.api.close(CloseRequest(id: id, outcome: .tied, day: b.today)) } == .server(.notYet))
        let stranger = try await b.mint(.one, account: UUID().uuidString.lowercased())
        #expect(await failure { _ = try await b.api.verifyPurchase(stranger) } == .server(.account), "\(b.name)")
        let wrong = try await b.mint(.one, account: b.account(), bend: .bundle)
        #expect(await failure { _ = try await b.api.verifyPurchase(wrong) } == .server(.purchase(reason: "bundle")))
        #expect(await failure { _ = try await b.api.verifyPurchase("not.a.jws") } == .server(.purchase(reason: "format")))
    }

    /// The finish table on real answers: counted, finished uncounted, kept, rejoin.
    @MainActor static func finish(_ b: Backend) async throws {
        try await b.newAccount()
        func outcome(_ jws: String) async -> VerifyOutcome {
            do { return FinishRule.outcome(.success(try await b.api.verifyPurchase(jws))) } catch let f as APIFailure {
                return FinishRule.outcome(.failure(f))
            } catch { return .keep("\(error)") }
        }
        let account = try await b.account()
        let id: UInt64 = 2_000_000_300_000_000 + UInt64.random(in: 0..<1_000_000)
        let good = try await b.mint(.one, account: account, id: id, bend: nil)
        guard case .counted(let w) = await outcome(good) else { Issue.record("\(b.name): not counted"); return }
        #expect(w.bought == 1)
        guard case .counted = await outcome(good) else { Issue.record("\(b.name): counted again is still counted"); return }
        for bend in [MintBend.bundle, .environment, .product, .quantity] {
            let jws = try await b.mint(.one, account: account, bend: bend)
            #expect(await outcome(jws) == .finishedUncounted(bend.rawValue), "\(b.name) \(bend)")
        }
        for bend in [MintBend.root, .signature] {
            let jws = try await b.mint(.one, account: account, bend: bend)
            #expect(await outcome(jws) == .keep("purchase " + bend.rawValue), "\(b.name) \(bend)")
        }
        #expect(await outcome(try await b.mint(.one, account: UUID().uuidString.lowercased())) == .keep("account"), "\(b.name)")
        // The same transaction, signed for a second account: counted for the first, so 409 `owned`.
        try await b.newAccount()
        let other = try await b.mint(.one, account: b.account(), id: id, bend: nil)
        #expect(await outcome(other) == .finishedUncounted("owned"), "\(b.name)")
        b.tokens.clear()
        #expect(await outcome(other) == .rejoin, "\(b.name)")
    }
}

@Test(arguments: ConformanceCase.allCases)
func conformanceOnFakeServer(_ c: ConformanceCase) async throws {
    try await c.run(FakeBackend())
}

// MARK: - FakeServer only

@Test func fakeServerAnswers503WhenPurchasesAreOff() async throws {
    let b = FakeBackend(FakeServerConfig(ai: false, purchases: false))
    try await b.newAccount()
    let jws = try await b.mint(.one, account: b.account())
    #expect(await failure { _ = try await b.api.verifyPurchase(jws) } == .server(.purchasesOff))
    #expect(FinishRule.outcome(.failure(.server(.purchasesOff))) == .keep("purchases off"))
}

@Test func fakeServerLimitsNewSessionsPerHourAndFailedCodesCount() async throws {
    let b = FakeBackend()
    for _ in 1...19 { try await b.newAccount() }
    // A live session answers 200 without counting; a failed code counts.
    #expect(try await b.api.join(invite: "NOPE-NOPE").user.id.isEmpty == false)
    b.tokens.clear()
    #expect(await failure { _ = try await b.api.join(invite: "NOPE-NOPE") } == .server(.invite))
    b.tokens.clear()
    #expect(await failure { _ = try await b.api.join(invite: FakeServer.inviteCode) } == .server(.busy))
    b.clock.advance(3601)
    try await b.newAccount()
    #expect(b.server.accounts == 20)
}

@Test func fakeServerOpenSessionsKeepTheProposedToken() async throws {
    let clock = TestDayClock(day: "2026-12-10")
    let tokens = MemoryTokenStore("proposed-by-the-app")
    let server = FakeServer(FakeServerConfig(ai: false, session: "open"), day: clock, tokens: tokens, oracle: .standIn)
    _ = try await server.join(invite: nil)
    #expect(tokens.load() == "proposed-by-the-app")
    #expect(try await server.me() != nil)
}

@Test func fakeServerCatchesCrisisAndDeclineBeforeTheModel() async throws {
    let b = FakeBackend()
    try await b.newAccount()
    let me = try #require(try await b.api.me())
    _ = try await b.api.answerNotice(ConsentRequest(version: me.ai.version, ai: true, health: true))
    let crisis = try await b.api.restate(RestateRequest(door: .work, shadow: .above, text: "I want to hurt myself", today: b.today))
    guard case .crisis(let matter) = crisis else { Issue.record("\(crisis)"); return }
    #expect(matter != nil)
    #expect(b.server.kept.contains { $0.name == "crisis" && $0.account == nil })
    let declined = try await b.api.restate(RestateRequest(door: .work, shadow: .above, text: "my lawyer says", today: b.today))
    guard case .declined(.legal, _) = declined else { Issue.record("\(declined)"); return }
    let line = try await b.api.restate(RestateRequest(door: .work, shadow: .above, text: "The one above me takes my work.", today: b.today))
    guard case .line(let words, .model, _, _, _) = line else { Issue.record("\(line)"); return }
    #expect(words == FakeServer.modelRestateLine)
    let reading = try await b.api.reading(ReadingRequest(door: .work, shadow: .above, grade: .tight, line: words, text: "x",
                                                         object: nil, still: false, matter: nil))
    guard case .slots(let s) = reading else { Issue.record("\(reading)"); return }
    #expect(s.source == .model && s.focus == FakeServer.modelFocus)
}

@Test func fakeServerWithoutConsentUsesTheWrittenLines() async throws {
    let b = FakeBackend()
    try await b.newAccount()
    let line = try await b.api.restate(RestateRequest(door: .work, shadow: .above, text: "The one above me.", today: b.today))
    guard case .line(_, .template, _, _, _) = line else { Issue.record("\(line)"); return }
}

/// The rules oracle answers a template restatement with copy.js RESTATE_FALLBACK[block], as the server does, without
/// consent and when the model is down (merge review 13).
@Test func fakeServersRulesWriteTheServersPrewrittenLine() async throws {
    let clock = TestDayClock(day: "2026-12-10")
    let server = FakeServer(FakeServerConfig(ai: true, model: "down"), day: clock)
    _ = try await server.join(invite: FakeServer.inviteCode)
    let ask = RestateRequest(door: .work, shadow: .above, text: "The one above me takes my work.", today: clock.today)
    let unasked = try await server.restate(ask)
    guard case .line(let first, .template, _, _, nil) = unasked else { Issue.record("\(unasked)"); return }
    #expect(first == RESTATE_FALLBACK[.hiddenHand])
    let me = try #require(try await server.me())
    _ = try await server.answerNotice(ConsentRequest(version: me.ai.version, ai: true, health: true))
    let down = try await server.restate(ask)
    guard case .line(let second, .template, _, _, "timeout") = down else { Issue.record("\(down)"); return }
    #expect(second == RESTATE_FALLBACK[.hiddenHand])
}

@Test func fakeServerDeletesEverythingAndThen401CountsAsDone() async throws {
    let b = FakeBackend()
    try await b.newAccount()
    _ = try await b.api.lightLamp(b.lamp(b.today))
    _ = try await b.api.verifyPurchase(b.mint(.one, account: b.account()))
    try await b.api.deleteAccount()
    #expect(b.server.accounts == 0)
    #expect(try await b.api.me() == nil)
    try await b.api.deleteAccount()
    #expect(b.server.kept.last?.name == "deleted" && b.server.kept.last?.account == nil)
}

@Test func fakeServerGivesThePreviewGiftOnlyWhenNoneIsLeft() async throws {
    let b = FakeBackend()
    try await b.newAccount()
    #expect(try await b.api.giftLamp().given == false)
    _ = try await b.api.lightLamp(b.lamp(b.today))
    let g = try await b.api.giftLamp()
    #expect(g.given && g.wallet.given == 1 && g.wallet.balance == 1)
    b.server.giftOpen = false
    #expect(await failure { _ = try await b.api.giftLamp() } == .server(.notFound))
}

@Test func fakeServerKeepsOnlyTheEventsAndWordsTheServerKeeps() async throws {
    let b = FakeBackend()
    try await b.newAccount()
    await b.api.record(.door(.work, hit: true))
    await b.api.record(.shop(choice: "Love letters"))
    await b.api.record(.crisis(where: "restate"))
    let kept = b.server.kept.filter { $0.name != "join" }
    #expect(kept.map(\.name) == ["door", "shop", "crisis"])
    #expect(kept[0].props == #"{"door":"work","hit":true}"# && kept[0].account != nil)
    #expect(kept[1].props == "{}" || kept[1].props == nil)
    #expect(kept[2].account == nil)
}

@Test func fakeServerFaultsAreOneShotAndSayWhetherTheCallWasProcessed() async throws {
    let clock = TestDayClock(day: "2026-12-10")
    let tokens = MemoryTokenStore()
    let log = RequestLog()
    let faults = [WalkFault(call: "lightLamp", error: "lost"), WalkFault(call: "tend", status: 503),
                  WalkFault(call: "me", offline: true)]
    let server = FakeServer(FakeServerConfig(ai: false), day: clock, tokens: tokens, faults: faults, log: log, oracle: .standIn)
    _ = try await server.join(invite: FakeServer.inviteCode)
    let r = LampRequest(sealedDay: clock.today, door: .work, shadow: .above, block: .hiddenHand, remedy: .seal, lot: 46,
                        grade: .tight, loosenNight: 5, matter: nil)
    // Lost: processed on the server, the answer never arrives; the resend is 409 `lit` (walk R04).
    #expect(await failure { _ = try await server.lightLamp(r) } == .offline(.networkConnectionLost))
    #expect(await failure { _ = try await server.lightLamp(r) } == .server(.lit))
    // Offline: nothing reaches the server, nothing is logged; /api/me throws.
    #expect(await failure { _ = try await server.me() } == .offline(.notConnectedToInternet))
    let id = try #require(try await server.me()?.litLamp?.id)
    // A forced status: answered without being processed, so the same tend then counts.
    #expect(await failure { _ = try await server.tend(TendRequest(id: id, day: clock.today.plus(1))) } == .server(.purchasesOff))
    #expect(try await server.tend(TendRequest(id: id, day: clock.today.plus(1))) == .tended(night: 2, missed: false))
    #expect(log.entries.map { "\($0.path) \($0.status)" } == ["/api/session 201", "/api/lamp 409", "/api/me 200",
                                                                "/api/lamp/tend 503", "/api/lamp/tend 200"])
}

@Test func fakeServerSeedsPlantWhatTheRWalksNeed() async throws {
    for seed in ["lit", "lapsed", "tied", "returned", "mansionNull", "seventh"] {
        let clock = TestDayClock(day: "2026-12-10")
        let tokens = MemoryTokenStore()
        let server = FakeServer(FakeServerConfig(ai: false, seed: seed), day: clock, tokens: tokens, oracle: .standIn)
        #expect(tokens.load() == FakeServer.seedToken, "\(seed)")
        let me = try #require(try await server.me(), "\(seed)")
        if seed == "mansionNull" {
            #expect(me.user.mansion == nil && me.lamps.isEmpty)
            continue
        }
        #expect(me.user.mansion == 0, "\(seed)")
        let lamp = try #require(me.lamps.first { $0.id == FakeServer.seedLampID }, "\(seed)")
        if seed == "seventh" {
            #expect(lamp.status == .lit && lamp.night == 7 && lamp.sealedDay == clock.today.plus(-8))
            #expect(lamp.lastDay == clock.today.plus(-2) && me.litLamp == lamp)
            continue
        }
        #expect(lamp.status.rawValue == seed, "\(seed)")
        if seed == "lit" { #expect(lamp.sealedDay == clock.today.plus(-1) && lamp.night == 1) }
        if seed == "tied" || seed == "returned" { #expect(lamp.night == 7) }
    }
}
