// /api/me against the phone (contract A.3; architecture.md 3.11): each row as a plan, then applied, then flushed,
// after which the phone and the server agree on the lamp's id, night and status.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

@MainActor private func me(_ d: Desk) async throws -> MeResponse { try #require(try await d.server.me()) }

@MainActor private func reconcile(_ d: Desk) async throws -> [ReconcileAction] {
    let plan = Reconcile.plan(phone: d.phone.get(), me: try await me(d), today: d.today)
    Reconcile.apply(plan, phone: d.phone, outbox: d.outbox, day: d.clock)
    return plan
}

// Row 1: the server shows a lit lamp the phone doesn't have (a reinstall, lost phone data).
@Test func aLitLampThePhoneLacksIsAdoptedWithoutHerWords() async throws {
    let d = try await Desk(seed: "lit")
    let plan = try await reconcile(d)
    guard case .adopt(let dto) = plan.first, plan.count == 1 else { Issue.record("\(plan)"); return }
    #expect(dto.id == FakeServer.seedLampID)
    let lamp = try #require(d.phone.get().lamp)
    #expect(lamp.id == FakeServer.seedLampID && lamp.night == dto.night && lamp.lastDay == dto.lastDay && lamp.vow == nil)
    let r = lamp.reading
    #expect(r.sealedDay == dto.sealedDay && r.door == dto.door && r.shadow == dto.shadow && r.block == dto.block)
    #expect(r.remedy == dto.remedy && r.lot.number == dto.lot && r.lot.grade == dto.grade && r.loosen.night == dto.loosenNight)
    // Her words and the matter's line are gone (Q7 default a), as lamp.js tolerates.
    #expect(r.line.isEmpty && r.matter == nil && r.mark == nil && r.when == nil && r.between == nil && r.special == nil)
    #expect(r.plan == .plain)
    // lastAt is an evening of the last tended night, so lamp.js counts the evenings since from it.
    #expect(Reconcile.noon(of: dto.lastDay, day: d.clock) == lamp.lastAt)
    // Nothing more to do: the next plan is empty, and she can tend it tonight.
    #expect(try await reconcile(d).isEmpty)
    #expect(try await d.server.tend(TendRequest(id: dto.id, day: d.today)) == .tended(night: 2, missed: false))
}

// Row 1 is a lamp the phone lost, not one it let go: the vow returned, the lamp archived, its close failed and waits in
// the outbox. The lit lamp the server still shows is not adopted back (merge review 8), and its close is not queued
// twice.
@Test func aLampThePhoneLetGoWhileItsCloseWaitsIsNotAdopted() async throws {
    let d = try await Desk(seed: "seventh")
    let lit = try #require(try await me(d).litLamp)
    d.phone.set { $0.past = [PastLamp(day: lit.sealedDay, outcome: .returned)] }
    d.outbox.enqueue(.close(CloseRequest(id: lit.id, outcome: .returned, day: d.today), lamp: UUID(), at: d.clock.now()))
    #expect(try await reconcile(d) == [.closeAgain(lit, .returned, day: d.today)])
    #expect(d.phone.get().lamp == nil)
    #expect(d.phone.get().past == [PastLamp(day: lit.sealedDay, outcome: .returned)])
    #expect(d.kinds == [.close])

    // The waiting close alone also keeps it from being adopted, with nothing in past.
    let g = try await Desk(seed: "lit")
    let waits = try #require(try await me(g).litLamp)
    g.outbox.enqueue(.close(CloseRequest(id: waits.id, outcome: .returned, day: g.today), lamp: UUID(), at: g.clock.now()))
    #expect(try await reconcile(g) == [.adopt(waits)])
    #expect(g.phone.get().lamp == nil)

    // Also a close without a server id yet, when its lamp's queued lightLamp is the server's lit lamp (a lost 201).
    let e = try await Desk(seed: "lit")
    let theirs = try #require(try await me(e).litLamp)
    let mine = UUID()
    e.outbox.enqueue(.lightLamp(LampRequest(sealedDay: theirs.sealedDay, door: theirs.door, shadow: theirs.shadow,
                                            block: theirs.block, remedy: theirs.remedy, lot: theirs.lot, grade: theirs.grade,
                                            loosenNight: theirs.loosenNight, matter: nil), lamp: mine, at: e.clock.now()))
    e.outbox.enqueue(.close(CloseRequest(id: "", outcome: .returned, day: e.today), lamp: mine, at: e.clock.now()))
    _ = try await reconcile(e)
    #expect(e.phone.get().lamp == nil)

    // Another lamp's close, or another lamp in past, does not keep this one from being adopted.
    let f = try await Desk(seed: "lit")
    f.phone.set { $0.past = [PastLamp(day: f.today.plus(-30), outcome: .tied)] }
    f.outbox.enqueue(.close(CloseRequest(id: "another", outcome: .tied, day: f.today), lamp: UUID(), at: f.clock.now()))
    _ = try await reconcile(f)
    #expect(f.phone.get().lamp?.id == FakeServer.seedLampID)
}

// The review of 2026-12-10: the close of a lamp she returned (or let go after "Not yet") was lost with the app, killed
// while the call was in flight, so nothing waits in the outbox. The server still shows the lamp lit at its seventh
// night. The phone let it go: it is not adopted back (she would be asked "Has it given?" again, without her words), and
// its close is sent again, as never tried.
@Test(arguments: [PastOutcome.returned, .tied])
func aLampThePhoneLetGoIsNotAdoptedBackAndItsLostCloseIsSentAgain(_ gone: PastOutcome) async throws {
    let d = try await Desk(seed: "seventh")
    let lit = try #require(try await me(d).litLamp)
    let past = [PastLamp(day: d.today.plus(-30), outcome: .tied), PastLamp(day: lit.sealedDay, outcome: gone)]
    d.phone.set { $0.past = past }
    let outcome: CloseOutcome = gone == .returned ? .returned : .tied
    #expect(try await reconcile(d) == [.closeAgain(lit, outcome, day: d.today)])
    #expect(d.phone.get().lamp == nil, "not adopted back")
    #expect(d.kinds == [.close])
    #expect(d.outbox.hasDue, "never tried: the flush after the plan sends it")
    #expect(await d.outbox.flush(force: true) == [.close: 1])
    let server = try await me(d)
    #expect(server.litLamp == nil && server.lamps.first?.status.rawValue == gone.rawValue)
    // Nothing more to do: the next return finds nothing lit, and past lists the lamp once.
    #expect(try await reconcile(d).isEmpty)
    #expect(d.phone.get().past == past && d.outbox.isEmpty)
}

// A close the server would refuse is not queued at each return, only to be dropped (`notYet`, `input`); the lamp is
// still not adopted back, and stays lit there until it lapses.
@Test func aLampThePhoneLetGoIsLeftAloneWhenItsCloseWouldBeRefused() async throws {
    // Below its seventh night on the server: her tends never reached it while the phone counted on.
    let d = try await Desk(seed: "lit")
    let lit = try #require(try await me(d).litLamp)
    d.phone.set { $0.past = [PastLamp(day: lit.sealedDay, outcome: .tied)] }
    #expect(try await reconcile(d).isEmpty, "409 not yet")
    #expect(d.phone.get().lamp == nil && d.outbox.isEmpty)

    // The days after its last tend the server takes: from the next (returned) or the same (tied), however late (server
    // 1eb0923).
    let e = try await Desk(seed: "seventh")
    let seventh = try #require(try await me(e).litLamp)
    let last = seventh.lastDay
    func plan(_ gone: PastOutcome, on today: DayKey) async throws -> [ReconcileAction] {
        e.phone.set { $0.past = [PastLamp(day: seventh.sealedDay, outcome: gone)] }
        return Reconcile.plan(phone: e.phone.get(), me: try await me(e), today: today)
    }
    #expect(try await plan(.returned, on: last.plus(30)) == [.closeAgain(seventh, .returned, day: last.plus(30))])
    #expect(try await plan(.returned, on: last.plus(31)) == [.closeAgain(seventh, .returned, day: last.plus(31))], "no latest day")
    #expect(try await plan(.returned, on: last).isEmpty, "400 input: a vow is returned on a night after the seventh")
    #expect(try await plan(.tied, on: last) == [.closeAgain(seventh, .tied, day: last)])
    #expect(try await plan(.tied, on: last.plus(31)) == [.closeAgain(seventh, .tied, day: last.plus(31))])
    // Archived as lapsed, or with an outcome this build does not know: nothing to send, and not adopted.
    #expect(try await plan(.lapsed, on: e.today).isEmpty)
    #expect(try await plan(.unknown, on: e.today).isEmpty)
}

// Row 2: the phone's lamp shows lapsed, tied or returned on the server.
@Test(arguments: ["lapsed", "tied", "returned"])
func aLampClosedOnTheServerIsClosedOnThePhoneAndNeverTended(_ status: String) async throws {
    let d = try await Desk(seed: status)
    let local = UUID()
    var lamp = storedLamp(sealed: d.today.plus(-9), id: FakeServer.seedLampID, night: 6)
    lamp.local = local
    d.phone.set { $0.lamp = lamp; $0.past = [PastLamp(day: d.today.plus(-30), outcome: .tied)] }
    d.outbox.enqueue(.tend(TendRequest(id: FakeServer.seedLampID, day: d.today), lamp: local, at: d.clock.now()))
    let plan = try await reconcile(d)
    #expect(plan == [.closeLocal(LampStatus(rawValue: status)!)])
    #expect(d.phone.get().lamp == nil)
    let past = try #require(d.phone.get().past)
    #expect(past.count == 2 && past.last?.day == lamp.reading.sealedDay && past.last?.outcome.rawValue == status)
    #expect(d.outbox.isEmpty, "its queued tend is dropped: never tend a closed lamp")
}

// Row 3: the phone kept a lamp without a server id (lit while offline).
@Test func aPhoneLampWithoutAnIdIsRegisteredWhileTheServerCanStillTakeIt() async throws {
    let d = try await Desk()
    let local = UUID()
    var lamp = storedLamp(sealed: d.today.plus(-2))
    lamp.local = local
    d.phone.set { $0.lamp = lamp }
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today), lamp: local, at: d.clock.now()))
    let plan = try await reconcile(d)
    #expect(plan == [.register(local)])
    #expect(d.outbox.records.map(\.kind) == [.lightLamp, .tend])
    #expect(d.outbox.hasDue, "a registration was never tried: the next flush sends it")
    #expect(await d.outbox.flush(force: true) == [.lightLamp: 1, .tend: 1])
    // Phone and server agree on the lamp's id, night and status.
    let server = try await me(d)
    let mine = try #require(d.phone.get().lamp)
    #expect(server.litLamp?.id == mine.id && mine.id != nil)
    #expect(server.litLamp?.night == 2 && server.litLamp?.status == .lit)
    #expect(try await reconcile(d).isEmpty)
}

@Test func aPhoneLampTooOldOrBesideAnotherLitLampIsNotRegistered() async throws {
    let d = try await Desk()
    d.phone.set { $0.lamp = storedLamp(sealed: d.today.plus(-3)) }
    #expect(try await reconcile(d).isEmpty, "past the two-day window: POST /api/lamp would be 400")
    _ = try await d.server.lightLamp(d.lampRequest(d.today, lot: 12))
    d.phone.set { $0.lamp = storedLamp(sealed: d.today, lot: 46) }
    #expect(try await reconcile(d).isEmpty, "another lamp burns there: it would be 409 lit")
    #expect(d.outbox.isEmpty)
}

// Row 4: POST /api/lamp lost its 201; the server's lit lamp is the phone's own.
@Test func aPhoneLampWhoseLightLampWasLostTakesTheServersIdAndKeepsHerWords() async throws {
    let d = try await Desk(faults: [WalkFault(call: "lamp", error: "lost")])
    let local = UUID()
    var lamp = storedLamp(sealed: d.today)
    lamp.local = local
    d.phone.set { $0.lamp = lamp }
    let req = d.lampRequest(d.today)
    #expect(await failure { _ = try await d.server.lightLamp(req) } == .offline(.networkConnectionLost))
    d.outbox.enqueue(.lightLamp(req, lamp: local, at: d.clock.now()))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: local, at: d.clock.now()))
    let plan = try await reconcile(d)
    guard case .adopt(let dto) = plan.first, plan.count == 1 else { Issue.record("\(plan)"); return }
    let mine = try #require(d.phone.get().lamp)
    #expect(mine.id == dto.id && mine.local == local && mine.reading.line == "Her line.")
    #expect(d.outbox.records.map(\.kind) == [.tend], "the lightLamp is dropped; the tend has learned the id")
    #expect(await d.outbox.flush(force: true) == [.tend: 1])
    #expect(try await me(d).litLamp?.night == 2)
}

@Test func theSameLampIsTheSameSealedDayDoorShadowAndLot() {
    let d = DayKey("2026-12-10")!
    let mine = storedLamp(sealed: d)
    func dto(_ json: String) -> LampDTO {
        try! JSONDecoder().decode(LampDTO.self, from: Data(json.utf8))
    }
    let base = #"{"id":"x","sealedDay":"2026-12-10","door":"work","shadow":"above","block":"drinker","remedy":"burn","lot":46,"grade":"even","loosenNight":3,"status":"lit","night":1,"lastDay":"2026-12-10"}"#
    #expect(Reconcile.same(mine, dto(base)), "block, remedy, grade and loosen night do not decide")
    #expect(!Reconcile.same(mine, dto(base.replacingOccurrences(of: #""lot":46"#, with: #""lot":45"#))))
    #expect(!Reconcile.same(mine, dto(base.replacingOccurrences(of: "2026-12-10\",\"door", with: "2026-12-09\",\"door"))))
    #expect(!Reconcile.same(mine, dto(base.replacingOccurrences(of: #""shadow":"above""#, with: #""shadow":"left""#))))
}

// Row 5: user.mansion is null but the phone has a chart.
@Test func aChartTheServerLostIsSentAgain() async throws {
    let d = try await Desk(seed: "mansionNull")
    let chart = try JSONDecoder().decode(Chart.self, from: Data(#"{"birth":"1994-03-02","natal":11,"guardian":"acala"}"#.utf8))
    d.phone.set { $0.chart = chart }
    let plan = try await reconcile(d)
    #expect(plan == [.resendProfile])
    #expect(d.outbox.records.map(\.kind) == [.profile])
    #expect(await d.outbox.flush(force: true) == [.profile: 1])
    #expect(try await me(d).user.mansion == 11)
    #expect(try await reconcile(d).isEmpty)
}

@Test func withoutAChartNothingIsSent() async throws {
    let d = try await Desk(seed: "mansionNull")
    #expect(try await reconcile(d).isEmpty)
}

@Test func aClosedLampAndANewLitOneAreBothSeenInOnePass() async throws {
    // Her phone's lamp lapsed on the server and she lit another on a second phone: close the first, adopt the second.
    let d = try await Desk(seed: "lapsed")
    d.phone.set { $0.lamp = storedLamp(sealed: d.today.plus(-20), id: FakeServer.seedLampID, night: 2) }
    _ = try await d.server.verifyPurchase(FakeStore.sign(FakeStore.Transaction(id: 9, product: "stillburn.lamp.one",
                                                                               account: try await me(d).appAccountToken)))
    let lit = try await d.server.lightLamp(d.lampRequest(d.today))
    let plan = try await reconcile(d)
    #expect(plan.count == 2)
    #expect(plan.first == .closeLocal(.lapsed))
    #expect(d.phone.get().lamp?.id == lit.id)
    #expect(d.phone.get().past?.last?.outcome == .lapsed)
}
