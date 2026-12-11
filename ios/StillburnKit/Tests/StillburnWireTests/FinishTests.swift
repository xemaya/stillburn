// When StoreKit may forget a transaction (architecture.md 0.4, 3.11): each row of the finish table, then the
// coordinator that applies it (verify, finish, the daily retry of a 403, the updates listener), then the stand-in
// App Store the walks buy from.

import Foundation
import Testing
import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

private func verified(_ fixture: String) throws -> VerifyResponse {
    try WireCodec.decode(VerifyResponse.self, status: 200, data: Fixtures.data(fixture))
}

nonisolated struct FinishRow: Sendable, CustomStringConvertible {
    let failure: APIFailure
    let expected: VerifyOutcome
    var description: String { "\(failure)" }
}

nonisolated private let failureRows: [FinishRow] = [
    // 400 purchase: never countable by this app, finished uncounted.
    FinishRow(failure: .server(.purchase(reason: "bundle")), expected: .finishedUncounted("bundle")),
    FinishRow(failure: .server(.purchase(reason: "environment")), expected: .finishedUncounted("environment")),
    FinishRow(failure: .server(.purchase(reason: "product")), expected: .finishedUncounted("product")),
    FinishRow(failure: .server(.purchase(reason: "quantity")), expected: .finishedUncounted("quantity")),
    FinishRow(failure: .server(.purchase(reason: "format")), expected: .finishedUncounted("format")),
    // 400 purchase about the chain or the signature: the server's trust may be fixed, so kept.
    FinishRow(failure: .server(.purchase(reason: "root")), expected: .keep("purchase root")),
    FinishRow(failure: .server(.purchase(reason: "chain")), expected: .keep("purchase chain")),
    FinishRow(failure: .server(.purchase(reason: "intermediate")), expected: .keep("purchase intermediate")),
    FinishRow(failure: .server(.purchase(reason: "leaf")), expected: .keep("purchase leaf")),
    FinishRow(failure: .server(.purchase(reason: "expired")), expected: .keep("purchase expired")),
    FinishRow(failure: .server(.purchase(reason: "key")), expected: .keep("purchase key")),
    FinishRow(failure: .server(.purchase(reason: "signature")), expected: .keep("purchase signature")),
    FinishRow(failure: .server(.purchase(reason: "alg")), expected: .keep("purchase alg")),
    FinishRow(failure: .server(.purchase(reason: "der")), expected: .keep("purchase der")),
    // 403 account: kept, tried at most daily (E6). 409 owned: finished uncounted. 401: rejoin.
    FinishRow(failure: .server(.account), expected: .keep("account")),
    FinishRow(failure: .server(.owned), expected: .finishedUncounted("owned")),
    FinishRow(failure: .server(.auth), expected: .rejoin),
    // Everything else keeps it.
    FinishRow(failure: .server(.busy), expected: .keep("busy")),
    FinishRow(failure: .server(.purchasesOff), expected: .keep("purchases off")),
    FinishRow(failure: .server(.server), expected: .keep("server")),
    FinishRow(failure: .server(.unexpected(status: 502, code: nil)), expected: .keep("unexpected(status: 502, code: nil)")),
    FinishRow(failure: .server(.input), expected: .keep("input")),
    FinishRow(failure: .offline(.notConnectedToInternet), expected: .keep("offline -1009")),
    FinishRow(failure: .offline(.timedOut), expected: .keep("offline -1001")),
    FinishRow(failure: .decoding("VerifyResponse: wallet"), expected: .keep("unreadable")),
]

@Test(arguments: failureRows)
func eachFailureRowOfTheFinishTable(_ row: FinishRow) {
    #expect(FinishRule.outcome(.failure(row.failure)) == row.expected)
}

@Test func aTwoHundredIsCountedEvenWhenItWasCountedBefore() throws {
    let added = try verified("iap-verify-200-added")
    let again = try verified("iap-verify-200-again")
    #expect(FinishRule.outcome(.success(added)) == .counted(added.wallet))
    #expect(FinishRule.outcome(.success(again)) == .counted(again.wallet))
    #expect(FinishRule.finishReasons == ["bundle", "environment", "product", "quantity", "format"])
}

// MARK: - The coordinator

/// A FakeServer account, the stand-in App Store, and a coordinator between them.
@MainActor private final class Shop {
    let clock = TestDayClock(day: "2026-12-10")
    let tokens = MemoryTokenStore()
    let log = RequestLog()
    let server: FakeServer
    let store: FakePurchases
    let coordinator: PurchaseCoordinator
    var wallets: [WalletDTO] = []
    var wallClock = Date(timeIntervalSince1970: 1_796_900_000)

    init(script: [WalkAnswer.Buy] = [], faults: [WalkFault] = [], clock stage: StageClock? = nil) async throws {
        server = FakeServer(FakeServerConfig(ai: false), day: clock, clock: stage, tokens: tokens, faults: faults, log: log,
                            oracle: .standIn)
        store = FakePurchases(script: script, offers: nil, canPay: true)
        let box = WalletBox()
        coordinator = PurchaseCoordinator(api: server, purchases: store, onWallet: { box.wallets.append($0) })
        self.box = box
        coordinator.now = { [unowned self] in wallClock }
        _ = try await server.join(invite: FakeServer.inviteCode)
    }

    private let box: WalletBox
    var counted: [WalletDTO] { box.wallets }

    var account: String { get async throws { try #require(try await server.me()?.appAccountToken) } }

    var verifies: Int { log.entries.filter { $0.path == "/api/iap/verify" }.count }
}

@MainActor private final class WalletBox { var wallets: [WalletDTO] = [] }

@Test func aCountedPurchaseIsFinishedAndTheWalletPassedOn() async throws {
    let shop = try await Shop()
    let p = shop.store.make(.three, account: try await shop.account)
    shop.store.leaveUnfinished(p)
    let outcome = await shop.coordinator.verify(p)
    guard case .counted(let w) = outcome else { Issue.record("\(outcome)"); return }
    #expect(w.bought == 3 && w.balance == 4)
    #expect(shop.store.finished == [p.transactionID])
    #expect(await shop.store.unfinished().isEmpty)
    #expect(shop.counted == [w])
}

@Test func anotherAccountsPurchaseStaysUnfinishedAndIsTriedAtMostDaily() async throws {
    let shop = try await Shop()
    let p = shop.store.make(.one, account: UUID().uuidString.lowercased())
    shop.store.leaveUnfinished(p)
    await shop.coordinator.resendUnfinished()
    #expect(shop.coordinator.outcomes.map(\.outcome) == [.keep("account")])
    #expect(shop.store.finished.isEmpty && shop.verifies == 1)
    shop.wallClock = shop.wallClock.addingTimeInterval(23 * 3600)
    await shop.coordinator.resendUnfinished()
    #expect(shop.verifies == 1)
    shop.wallClock = shop.wallClock.addingTimeInterval(3601)
    await shop.coordinator.resendUnfinished()
    #expect(shop.verifies == 2)
    #expect(await shop.store.unfinished() == [p])
}

/// Merge review 11: the daily limit holds across cold launches. The refusal is kept beside outbox.json, and is
/// forgotten once the transaction is finished. Each launch also starts the updates listener, which StoreKit hands every
/// unfinished transaction once; it keeps the same limit (the review of 2026-12-10).
@Test func anotherAccountsPurchaseIsTriedAtMostDailyAcrossLaunches() async throws {
    let dir = scratchFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    let shop = try await Shop()
    shop.store.replaysUnfinished = true
    let p = shop.store.make(.one, account: UUID().uuidString.lowercased())
    shop.store.leaveUnfinished(p)
    shop.coordinator.refusals = FileOutboxStore(directory: dir)
    await shop.coordinator.resendUnfinished()
    #expect(shop.verifies == 1)
    #expect(FileOutboxStore(directory: dir).loadRefusals() == [p.transactionID: shop.wallClock])
    var heard = 0
    var sends: [Task<Void, Never>] = []
    // A cold launch, as FlowHost makes it: the listener first (start), then the launch's resend; it ends when every
    // verify the listener started has its answer.
    func launch() async {
        let c = PurchaseCoordinator(api: shop.server, purchases: shop.store, onWallet: { _ in })
        c.now = { shop.wallClock }
        c.refusals = FileOutboxStore(directory: dir)
        c.spawn = { body in
            heard += 1
            sends.append(Task { await body() })
        }
        c.start()
        for _ in 0..<200 { await Task.yield() }
        await c.resendUnfinished()
        c.stop()
        for t in sends { await t.value }
    }
    // iOS ended the app; it cold-launches an hour later, then again a day after the refusal.
    shop.wallClock = shop.wallClock.addingTimeInterval(3600)
    await launch()
    #expect(shop.verifies == 1, "not sent again at every cold launch, by the listener or the resend")
    #expect(heard == 0)
    shop.wallClock = shop.wallClock.addingTimeInterval(23 * 3600)
    await launch()
    #expect(shop.verifies == 2, "the listener sends it; the resend then leaves it")
    #expect(heard == 1)
    // Finished elsewhere (a refund): the next launch forgets the refusal.
    await shop.store.finish(p.transactionID)
    await launch()
    #expect(shop.verifies == 2 && heard == 1)
    #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("refused.json").path))
}

@Test func anOwnedPurchaseIsFinishedUncounted() async throws {
    let shop = try await Shop()
    let first = try await shop.account
    let p = shop.store.make(.one, account: first)
    _ = await shop.coordinator.verify(p)
    // A second account on the same server, the same transaction signed for it.
    shop.tokens.clear()
    _ = try await shop.server.join(invite: FakeServer.inviteCode)
    let second = try await shop.account
    let again = SignedPurchase(jws: FakeStore.sign(FakeStore.Transaction(id: p.transactionID, product: p.product.rawValue,
                                                                        account: second)),
                               transactionID: p.transactionID, product: p.product)
    shop.store.leaveUnfinished(again)
    #expect(await shop.coordinator.verify(again) == .finishedUncounted("owned"))
    #expect(shop.store.finished == [p.transactionID, p.transactionID])
    #expect(shop.counted.count == 1)
}

@Test func offlineAndRejoinKeepThePurchaseForTheNextResend() async throws {
    let shop = try await Shop(faults: [WalkFault(call: "verify", offline: true)])
    let p = shop.store.make(.one, account: try await shop.account)
    shop.store.leaveUnfinished(p)
    await shop.coordinator.resendUnfinished()
    #expect(shop.coordinator.outcomes.last?.outcome == .keep("offline -1009"))
    let token = shop.tokens.load()
    shop.tokens.clear()
    await shop.coordinator.resendUnfinished()
    #expect(shop.coordinator.outcomes.last?.outcome == .rejoin)
    #expect(shop.store.finished.isEmpty)
    try shop.tokens.save(try #require(token))
    await shop.coordinator.resendUnfinished()
    guard case .counted = shop.coordinator.outcomes.last?.outcome else { Issue.record("not counted"); return }
    #expect(shop.store.finished == [p.transactionID])
}

@Test func anAskToBuyApprovalIsVerifiedByTheListener() async throws {
    let shop = try await Shop(script: [WalkAnswer.Buy(product: .one, outcome: .pending)])
    var spawned = 0
    shop.coordinator.spawn = { body in
        spawned += 1
        Task { await body() }
    }
    shop.coordinator.start()
    shop.coordinator.start()
    let account = try #require(UUID(uuidString: try await shop.account))
    #expect(try await shop.store.buy(.one, account: account) == .pending)
    #expect(await shop.store.unfinished().isEmpty)
    shop.store.approvePending()
    for _ in 0..<200 where shop.store.finished.isEmpty { await Task.yield() }
    #expect(spawned == 1)
    #expect(shop.store.finished.count == 1)
    #expect(shop.counted.first?.bought == 1)
    shop.coordinator.stop()
}

@Test func theSameTransactionIsNeverVerifiedTwiceAtOnce() async throws {
    // The launch's resend and the updates listener may meet the same transaction while the first verify is in flight.
    let stage = VirtualClock()
    let shop = try await Shop(faults: [WalkFault(call: "verify", delayMs: 50)], clock: stage)
    let p = shop.store.make(.one, account: try await shop.account)
    let first = Task { await shop.coordinator.verify(p) }
    for _ in 0..<200 where stage.pending == 0 { await Task.yield() }
    #expect(stage.pending == 1)
    #expect(await shop.coordinator.verify(p) == .keep("being verified"))
    #expect(stage.advance())
    guard case .counted = await first.value else { Issue.record("the first verify was not counted"); return }
    #expect(shop.verifies == 1 && shop.store.finished == [p.transactionID])
}

// MARK: - The stand-in App Store

@Test func fakePurchasesFollowTheWalksScript() async throws {
    let script: [WalkAnswer.Buy] = [.init(product: .three, outcome: .purchased), .init(outcome: .cancelled), .init(outcome: .failed)]
    let store = FakePurchases(script: script, offers: nil, canPay: true)
    let offers = try await store.offers()
    #expect(offers.map(\.product) == [.one, .three] && offers.allSatisfy { $0.displayPrice != nil })
    let account = UUID()
    guard case .purchased(let p) = try await store.buy(.three, account: account) else { Issue.record("not purchased"); return }
    #expect(p.product == .three)
    guard case .success(let payload) = FakeStore.read(p.jws) else { Issue.record("unreadable"); return }
    #expect(payload["appAccountToken"] as? String == account.uuidString.lowercased())
    #expect(payload["productId"] as? String == "stillburn.lamp.three" && payload["bundleId"] as? String == FakeStore.bundleID)
    #expect(await store.unfinished() == [p])
    #expect(try await store.buy(.one, account: account) == .cancelled)
    guard case .failed = try await store.buy(.one, account: account) else { Issue.record("not failed"); return }
    guard case .failed = try await store.buy(.one, account: account) else { Issue.record("script left"); return }
    await store.finish(p.transactionID)
    #expect(await store.unfinished().isEmpty && store.finished == [p.transactionID])
    #expect(store.asked == [.three, .one, .one, .one])
}

@Test func fakePurchasesWithoutPaymentsOrOffers() async throws {
    let off = FakePurchases(script: [.init(outcome: .purchased)], offers: "fail", canPay: false)
    #expect(!off.canMakePayments)
    await #expect(throws: APIFailure.self) { _ = try await off.offers() }
    guard case .failed = try await off.buy(.one, account: UUID()) else { Issue.record("bought"); return }
    let empty = FakePurchases(script: [], offers: "empty", canPay: true)
    #expect(try await empty.offers().isEmpty)
}

@Test func theStandInSignatureIsReadBackOrRefusedForTheServersReasons() {
    let t = FakeStore.Transaction(id: 7, product: "stillburn.lamp.one", account: "a")
    guard case .success = FakeStore.read(FakeStore.sign(t)) else { Issue.record("good one refused"); return }
    func reason(_ s: String) -> String? { if case .failure(let r) = FakeStore.read(s) { return r.reason } else { return nil } }
    #expect(reason(FakeStore.sign(t, alg: "HS256")) == "alg")
    #expect(reason(FakeStore.sign(t, chain: ["fake-leaf"])) == "chain")
    #expect(reason(FakeStore.sign(t, chain: ["fake-leaf", "fake-intermediate", "x"])) == "root")
    #expect(reason(FakeStore.sign(t, badSignature: true)) == "signature")
    #expect(reason("a.b") == "format")
    #expect(reason(String(repeating: "a", count: 60_001)) == "format")
}
