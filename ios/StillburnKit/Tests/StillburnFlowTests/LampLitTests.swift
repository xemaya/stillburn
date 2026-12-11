// 409 lit for another lamp (the review of 2026-12-10, deviation lamp-lit-elsewhere). A lamp she let go burns on the
// server until its close lands, and the server takes no lamp while another burns: it measures the old lamp's idle days
// to the new lamp's sealed day, so the same lightLamp sent again is refused again. (a) When the old lamp's close can
// still land, it goes first and the new lamp is lit behind it, by the script or by the outbox. (b) Otherwise the new
// lamp stays on the phone without an id, as lamp.js keeps it, and nothing more is sent for it.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// A FakeServer account planted with `seed` and two free lamps (the seed's, and the next), the phone, the outbox, and a
/// Flow whose API is wrapped as FlowHost wraps it (FlushingAPI), on the harness's virtual time: 10 December 2026, 22:50
/// UTC.
@MainActor final class LitDesk {
    let h = Harness()
    let day: WalkDayClock
    let tokens = MemoryTokenStore(), log = RequestLog(), phone = MemoryPhoneStore(), store = MemoryOutboxStore()
    let server: FakeServer
    let outbox: Outbox
    let flow: Flow

    init(seed: String, faults: [WalkFault] = []) {
        day = WalkDayClock(start: Date(timeIntervalSince1970: 1_796_938_200), zone: TimeZone(identifier: "UTC")!, clock: h.clock)
        server = FakeServer(FakeServerConfig(ai: false, freeLamps: 2, seed: seed), day: day, clock: h.clock, tokens: tokens,
                            faults: faults, log: log, oracle: .standIn)
        outbox = Outbox(store: store, api: server, day: day)
        outbox.attach(phone: phone)
        let stage = h.stage
        let api = FlushingAPI(server, outbox: outbox, spawn: { body in _ = stage.spawn { await body() } })
        let services = Services(api: api, tokens: tokens, phone: phone, outbox: outbox, day: day, purchases: NoPurchases(),
                                haptics: SilentHaptics(), links: RecordingLinks(), storefront: FixedStorefront("USA"),
                                languages: ["en-US"], session: .invite)
        flow = Flow(stage: stage, services: services, flags: FlowFlags())
    }

    var today: DayKey { Civil.night(of: day.now(), in: day.zone) }

    /// Her next reading, sealed tonight; lot 46, not the seed lamp's.
    var reading: StoredReading {
        let lot = ReadingLot(number: 46, upper: 0, lower: 0, moving: 0, lines: [], grade: .tight, name: "", poem: [], gradeName: "",
                             clause: "")
        let c = ComposedReading(sealedDay: today, dateLabel: "", line: "Her line.", lot: lot, block: .hiddenHand, blockName: "",
                                verdict: [], special: nil, still: false, loosen: Loosen(night: 5, kind: .origin), loosenText: "",
                                when: nil, between: nil, remedy: .seal, foretold: nil, guardianLine: "", bija: "", byChart: "",
                                door: .work, shadow: .above, source: "local")
        return StoredReading(c, plan: .plain, matter: nil, mark: nil)
    }

    /// The script's light, run to its end.
    func light() async throws -> Bool {
        let flow = self.flow, reading = self.reading
        let result = try #require(await h.run { try await flow.light(reading) })
        return try result.get()
    }

    /// The calls that reached the server since `from`, as "METHOD path status".
    func calls(from: Int) -> [String] {
        log.entries.dropFirst(from).map { "\($0.method) \($0.path) \($0.status)" }
    }

    /// Lets `ms` of virtual time go by.
    func pass(_ ms: StageMS) async {
        let until = h.clock.now + ms
        h.clock.schedule(at: until) {}
        await h.settle(until: { self.h.clock.now >= until })
    }
}

/// (a) The phone returned the "seventh" seed's lamp a night ago and its close never landed (the server would take it:
/// seven nights, the last two days ago). She lights her next lamp: the 409 sends the old lamp's close first, then the
/// lamp is lit, the phone keeps its id and the wallet spends one. `queued`: the lightLamp found no network and waited in
/// the outbox, whose flush meets the 409: the close is queued before the lightLamp, which goes once it has landed.
@Test(arguments: [false, true])
func aLampLetGoIsClosedFirstAndTheNextLampIsLit(queued: Bool) async throws {
    let d = LitDesk(seed: "seventh", faults: queued ? [WalkFault(call: "lamp", offline: true)] : [])
    let old = try #require(try await d.server.me()?.litLamp)
    d.phone.set { $0.past = [PastLamp(day: old.sealedDay, outcome: .returned)] }
    let from = d.log.entries.count
    #expect(try await d.light())
    if queued {
        #expect(d.phone.get().lamp?.id == nil && d.outbox.records.map(\.kind) == [.lightLamp])
        await d.outbox.flush(force: true)
        #expect(d.outbox.records.map(\.kind) == [.close, .lightLamp])
        await d.outbox.flush(force: true)
        #expect(d.outbox.records.map(\.kind) == [.lightLamp], "the close goes; the lightLamp's retry is two minutes on")
        await d.pass(150_000)
        await d.outbox.flush()
    }
    let id = try #require(d.phone.get().lamp?.id)
    #expect(d.server.status(ofLamp: old.id) == .returned && d.server.status(ofLamp: id) == .lit)
    #expect(d.outbox.records.isEmpty)
    #expect(d.calls(from: from) == ["POST /api/lamp 409", "GET /api/me 200", "POST /api/lamp/close 200", "POST /api/lamp 201"])
    let wallet = try #require(try await d.server.me()?.wallet)
    #expect(wallet.used == 2 && wallet.balance == 0)
}

/// (a) She returned the lamp tonight and its close found no network: it waits in the outbox when she lights the next
/// lamp. The lightLamp waits behind it (FlushingAPI): the close goes first, and the server never refuses the lamp.
@Test func aLightLampWaitsBehindAQueuedClose() async throws {
    let d = LitDesk(seed: "seventh")
    let old = try #require(try await d.server.me()?.litLamp)
    d.phone.set { $0.past = [PastLamp(day: old.sealedDay, outcome: .returned)] }
    d.outbox.enqueue(.close(CloseRequest(id: old.id, outcome: .returned, day: d.today), lamp: UUID(), at: d.day.now()))
    let from = d.log.entries.count
    #expect(try await d.light())
    #expect(d.calls(from: from) == ["POST /api/lamp/close 200", "POST /api/lamp 201"])
    let id = try #require(d.phone.get().lamp?.id)
    #expect(d.server.status(ofLamp: old.id) == .returned && d.server.status(ofLamp: id) == .lit)
    #expect(d.outbox.records.isEmpty)
}

/// (b) The phone let the "lit" seed's lamp go, but the server counts one night (its tends were lost): its close would
/// be refused (409 not yet), so the lamp burns there until it lapses. Her next lamp found no network and waits in the
/// outbox; its one 409 drops it ("lit"). The lamp stays on the phone without an id, the wallet is not charged, and
/// nothing more is sent for it: not on a later flush, nor at the next launch, nor after Reconcile.
@Test func aLampWhoseCloseCannotLandLeavesTheNextLampOnThePhone() async throws {
    let d = LitDesk(seed: "lit", faults: [WalkFault(call: "lamp", offline: true)])
    let old = try #require(try await d.server.me()?.litLamp)
    d.phone.set { $0.past = [PastLamp(day: old.sealedDay, outcome: .tied)] }
    let from = d.log.entries.count
    #expect(try await d.light())
    #expect(d.outbox.records.map(\.kind) == [.lightLamp])
    await d.outbox.flush(force: true)
    #expect(d.outbox.records.isEmpty && d.outbox.dropped.map(\.why) == ["lit"])
    #expect(d.phone.get().lamp != nil && d.phone.get().lamp?.id == nil)
    await d.pass(15 * 60_000)
    await d.outbox.flush()
    d.outbox.launched()
    let me = try #require(try await d.server.me())
    Reconcile.apply(Reconcile.plan(phone: d.phone.get(), me: me, today: d.today), phone: d.phone, outbox: d.outbox, day: d.day)
    await d.outbox.flush(force: true)
    #expect(d.calls(from: from).filter { $0.hasPrefix("POST ") } == ["POST /api/lamp 409"])
    #expect(me.wallet.used == 1 && me.wallet.balance == 1)
    #expect(d.server.status(ofLamp: old.id) == .lit && d.phone.get().lamp?.id == nil)
}
