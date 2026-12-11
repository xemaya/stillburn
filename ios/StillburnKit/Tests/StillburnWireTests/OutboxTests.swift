// The outbox (architecture.md 3.11, 5.4): ordering, backoff and drop rules, the id a queued tend learns from its
// lightLamp, the flush after a successful call, its file, and the wipe of Erase everything (R6).

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// A phone lamp sealed on `sealed`, as the scripts store it (its words are not needed here).
func storedLamp(sealed: DayKey, id: String? = nil, night: Int = 1, lot: Int = 46, door: Door = .work,
                shadow: ShadowKey = .above) -> StoredLamp {
    let l = ReadingLot(number: lot, upper: 0, lower: 0, moving: 0, lines: [], grade: .tight, name: "", poem: [], gradeName: "",
                       clause: "")
    let c = ComposedReading(sealedDay: sealed, dateLabel: "", line: "Her line.", lot: l, block: .hiddenHand, blockName: "",
                            verdict: [], special: nil, still: false, loosen: Loosen(night: 5, kind: .origin), loosenText: "",
                            when: nil, between: nil, remedy: .seal, foretold: nil, guardianLine: "", bija: "", byChart: "",
                            door: door, shadow: shadow, source: "local")
    return StoredLamp(id: id, night: night, lastDay: sealed, lastAt: 0, vow: nil, reading: StoredReading(c, plan: .plain, matter: nil, mark: nil))
}

/// A FakeServer account, the phone, and the outbox between them.
@MainActor final class Desk {
    let clock: TestDayClock
    let tokens = MemoryTokenStore()
    let log = RequestLog()
    let server: FakeServer
    let phone = MemoryPhoneStore()
    let store = MemoryOutboxStore()
    let outbox: Outbox

    init(faults: [WalkFault] = [], day: String = "2026-12-10", seed: String? = nil) async throws {
        clock = TestDayClock(day: day)
        server = FakeServer(FakeServerConfig(ai: false, seed: seed), day: clock, tokens: tokens, faults: faults, log: log,
                            oracle: .standIn)
        outbox = Outbox(store: store, api: server, day: clock)
        outbox.attach(phone: phone)
        if seed == nil { _ = try await server.join(invite: FakeServer.inviteCode) }
    }

    var today: DayKey { clock.today }

    func lampRequest(_ day: DayKey, lot: Int = 46) -> LampRequest {
        LampRequest(sealedDay: day, door: .work, shadow: .above, block: .hiddenHand, remedy: .seal, lot: lot, grade: .tight,
                    loosenNight: 5, matter: nil)
    }

    /// The calls that reached the server, as "METHOD path status", after `from`.
    func calls(from: Int = 0) -> [String] {
        log.entries.dropFirst(from).map { "\($0.method) \($0.path) \($0.status)" }
    }

    var kinds: [OutboxRecord.Kind] { outbox.records.map(\.kind) }
}

// MARK: - Ordering

@Test func aLightLampGoesBeforeItsLampsTendsAndACloseBehindThem() async throws {
    let d = try await Desk()
    let a = UUID(), b = UUID()
    let now = d.clock.now()
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: a, at: now))
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 3, guardian: .acala), at: now))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(2)), lamp: a, at: now))
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: a, at: now))
    #expect(d.kinds == [.lightLamp, .tend, .profile, .tend])
    // A second lightLamp of the same lamp is the same call: not queued twice.
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: a, at: now))
    #expect(d.kinds.filter { $0 == .lightLamp }.count == 1)
    // Another lamp's records are left alone; a newer profile replaces the old one.
    d.outbox.enqueue(.tend(TendRequest(id: "b1", day: d.today), lamp: b, at: now))
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 4, guardian: .acala), at: now))
    #expect(d.kinds == [.lightLamp, .tend, .tend, .tend, .profile])
    // A close goes behind the lamp's tends (merge review 6), a newer close of the lamp replaces it, and nothing of
    // that lamp is queued after it but its lightLamp.
    d.outbox.enqueue(.close(CloseRequest(id: "", outcome: .tied, day: d.today.plus(6)), lamp: a, at: now))
    #expect(d.kinds == [.lightLamp, .tend, .tend, .tend, .profile, .close])
    d.outbox.enqueue(.close(CloseRequest(id: "", outcome: .returned, day: d.today.plus(7)), lamp: a, at: now))
    #expect(d.kinds == [.lightLamp, .tend, .tend, .tend, .profile, .close])
    #expect(d.outbox.records.last?.body == WireCodec.encode(CloseRequest(id: "", outcome: .returned, day: d.today.plus(7))))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(7)), lamp: a, at: now))
    #expect(d.kinds == [.lightLamp, .tend, .tend, .tend, .profile, .close])
    #expect(d.outbox.records.map(\.lamp) == [a, a, a, b, nil, a])
}

/// Merge review 6: night 7 with no network. Its tend fails, then the seventh answer's close ("Not yet", tied); both
/// wait in the outbox. The close goes behind the tend, as the server closes a lamp only after its seventh tend, so
/// when the network returns both land.
@Test func aQueuedCloseLandsBehindItsLampsQueuedTend() async throws {
    let d = try await Desk()
    let id = try await d.server.lightLamp(d.lampRequest(d.today)).id
    for n in 1...5 { _ = try await d.server.tend(TendRequest(id: id, day: d.today.plus(n))) }
    #expect(try await d.server.me()?.litLamp?.night == 6)
    let local = UUID(), seventh = d.today.plus(6)
    d.outbox.enqueue(.tend(TendRequest(id: id, day: seventh), lamp: local, at: d.clock.now()))
    d.outbox.enqueue(.close(CloseRequest(id: id, outcome: .tied, day: seventh), lamp: local, at: d.clock.now()))
    #expect(d.kinds == [.tend, .close])
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [.tend: 1, .close: 1])
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 200", "POST /api/lamp/close 200"])
    #expect(d.server.status(ofLamp: id) == .tied)
    #expect(d.outbox.isEmpty)
    #expect(d.outbox.dropped.isEmpty)
}

/// While the lamp's tend is kept (a 503), its close is not sent: sent now it would get 409 not yet and be dropped.
@Test func aCloseWaitsWhileItsLampsTendIsKept() async throws {
    let d = try await Desk(faults: [WalkFault(call: "tend", status: 503)])
    let id = try await d.server.lightLamp(d.lampRequest(d.today)).id
    let local = UUID()
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today.plus(1)), lamp: local, at: d.clock.now()))
    d.outbox.enqueue(.close(CloseRequest(id: id, outcome: .tied, day: d.today.plus(1)), lamp: local, at: d.clock.now()))
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [:])
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 503"], "the close waited")
    #expect(d.kinds == [.tend, .close])
    #expect(d.outbox.dropped.isEmpty)
}

/// A lamp's tends go in order: while the first is kept, the next waits, since the server refuses a tend dated before
/// the last tended day (400 input), and the night tended offline would be lost (merge review 10).
@Test func aTendWaitsWhileAnEarlierTendOfItsLampIsKept() async throws {
    let d = try await Desk(faults: [WalkFault(call: "tend", status: 503)])
    let id = try await d.server.lightLamp(d.lampRequest(d.today)).id
    let local = UUID()
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today.plus(1)), lamp: local, at: d.clock.now()))
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today.plus(2)), lamp: local, at: d.clock.now()))
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [:])
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 503"])
    // The script's try and this flush's were its first two: the next is two minutes on.
    d.clock.advance(120)
    #expect(await d.outbox.flush() == [.tend: 2])
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 503", "POST /api/lamp/tend 200", "POST /api/lamp/tend 200"])
    #expect(try await d.server.me()?.litLamp?.night == 3)
    #expect(d.outbox.dropped.isEmpty)
}

@Test func aFlushSendsInOrderAndTheLampsIdReachesItsTends() async throws {
    let d = try await Desk()
    let local = UUID()
    var lamp = storedLamp(sealed: d.today)
    lamp.local = local
    d.phone.set { $0.lamp = lamp }
    let now = d.clock.now()
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: local, at: now))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: local, at: now))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(2)), lamp: local, at: now))
    let before = d.log.entries.count
    let settled = await d.outbox.flush(force: true)
    #expect(settled == [.lightLamp: 1, .tend: 2])
    #expect(d.outbox.isEmpty)
    #expect(d.calls(from: before) == ["POST /api/lamp 201", "POST /api/lamp/tend 200", "POST /api/lamp/tend 200"])
    let id = try #require(d.phone.get().lamp?.id)
    #expect(d.server.status(ofLamp: id) == .lit)
    #expect(try await d.server.me()?.litLamp?.night == 3)
    #expect(d.log.entries.filter { $0.path == "/api/lamp/tend" }.allSatisfy { $0.body?.contains(id) == true })
}

@Test func tendsWaitWhileTheirLightLampCannotBeSent() async throws {
    let d = try await Desk(faults: [WalkFault(call: "lamp", status: 503), WalkFault(call: "lamp", status: 503)])
    let local = UUID()
    let now = d.clock.now()
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: local, at: now))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: local, at: now))
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 5, guardian: .acala), at: now))
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [.profile: 1])
    #expect(d.calls(from: before) == ["POST /api/lamp 503", "POST /api/profile 200"], "the tend waited")
    #expect(d.kinds == [.lightLamp, .tend])
}

/// Merge review 10: a script's tend goes behind its lamp's queued tend. While that one cannot be sent, the script's
/// call is not sent either: it fails as offline, and the script queues it behind. Sent first, it would land, and the
/// earlier night would then be refused (400 input) and lost.
@Test func aScriptsTendGoesBehindItsLampsQueuedTend() async throws {
    let d = try await Desk(faults: [WalkFault(call: "tend", status: 503)])
    let sealed = d.today
    let id = try await d.server.lightLamp(d.lampRequest(sealed)).id
    var lamp = storedLamp(sealed: sealed, id: id)
    lamp.local = UUID()
    d.phone.set { [lamp] in $0.lamp = lamp }
    let api = FlushingAPI(d.server, outbox: d.outbox, spawn: { body in Task { await body() } })
    // Night 2 was tended with no network: its tend waits.
    d.outbox.enqueue(.tend(TendRequest(id: id, day: sealed.plus(1)), lamp: lamp.local, at: d.clock.now()))
    let before = d.log.entries.count
    // Night 3: the queued tend goes first and is kept (a 503); tonight's is not sent, and the script queues it.
    let tonight = TendRequest(id: id, day: sealed.plus(2))
    #expect(await failure { _ = try await api.tend(tonight) } == .offline(.notConnectedToInternet))
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 503"])
    d.outbox.enqueue(.tend(tonight, lamp: lamp.local, at: d.clock.now()))
    // Night 4: both queued nights land first, in order, then tonight's.
    d.clock.advance(86_400)
    #expect(try await api.tend(TendRequest(id: id, day: sealed.plus(3))) == .tended(night: 4, missed: false))
    #expect(d.calls(from: before) == ["POST /api/lamp/tend 503", "POST /api/lamp/tend 200", "POST /api/lamp/tend 200",
                                      "POST /api/lamp/tend 200"])
    #expect(d.outbox.isEmpty && d.outbox.dropped.isEmpty)
    // A lamp with nothing queued is sent at once.
    #expect(try await api.tend(TendRequest(id: id, day: sealed.plus(4))) == .tended(night: 5, missed: false))
}

/// 409 lit (the review of 2026-12-10): the server takes no lamp while another burns, so a close of a lamp it holds goes
/// before another lamp's lightLamp, queued before or after it, and while that close is left queued (here kept, a 503),
/// the lightLamp waits behind it with its lamp's records. An id-less close waiting for its own lightLamp stays behind it.
@Test func aCloseGoesBeforeAnotherLampsLightLampWhichWaitsBehindIt() async throws {
    let d = try await Desk(faults: [WalkFault(call: "close", status: 503)])
    let old = UUID(), new = UUID(), other = UUID()
    let now = d.clock.now()
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: new, at: now), tried: false)
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: new, at: now), tried: false)
    d.outbox.enqueue(.close(CloseRequest(id: "old", outcome: .tied, day: d.today), lamp: old, at: now), tried: false)
    #expect(d.kinds == [.close, .lightLamp, .tend])
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today, lot: 12), lamp: other, at: now), tried: false)
    d.outbox.enqueue(.close(CloseRequest(id: "", outcome: .tied, day: d.today), lamp: other, at: now), tried: false)
    #expect(d.kinds == [.close, .lightLamp, .tend, .lightLamp, .close], "the id-less close stays behind its lightLamp")
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [:])
    #expect(d.calls(from: before) == ["POST /api/lamp/close 503"], "the lightLamps waited behind the close")
    #expect(d.kinds == [.close, .lightLamp, .tend, .lightLamp, .close])
}

// MARK: - Backoff

@Test func withinALaunchARecordIsTriedAtOnceThenAfter30sTwoMinutesTenMinutesThenOncePerLaunch() async throws {
    let faults = (0..<12).map { _ in WalkFault(call: "tend", status: 503) }
    let d = try await Desk(faults: faults)
    let lampID = try await d.server.lightLamp(d.lampRequest(d.today)).id
    // A script's tend failed just now: that was the first try.
    d.outbox.enqueue(.tend(TendRequest(id: lampID, day: d.today.plus(1)), lamp: UUID(), at: d.clock.now()))
    func tries() -> Int { d.log.entries.filter { $0.path == "/api/lamp/tend" }.count }
    await d.outbox.flush()
    #expect(tries() == 0, "not before 30 s")
    d.clock.advance(30)
    #expect(d.outbox.hasDue)
    await d.outbox.flush()
    #expect(tries() == 1)
    d.clock.advance(119)
    await d.outbox.flush()
    #expect(tries() == 1, "not before two minutes")
    d.clock.advance(1)
    await d.outbox.flush()
    #expect(tries() == 2)
    d.clock.advance(599)
    await d.outbox.flush()
    #expect(tries() == 2, "not before ten minutes")
    d.clock.advance(1)
    await d.outbox.flush()
    #expect(tries() == 3)
    d.clock.advance(3600)
    #expect(!d.outbox.hasDue)
    await d.outbox.flush()
    #expect(tries() == 3, "then only once per launch")
    d.outbox.launched()
    await d.outbox.flush()
    #expect(tries() == 4)
    await d.outbox.flush()
    #expect(tries() == 4)
    #expect(d.outbox.records.first?.tries == 5)
}

@Test func offlineStopsTheFlushAndAForcedFlushTriesAgainAtOnce() async throws {
    let d = try await Desk(faults: [WalkFault(call: "profile", offline: true)])
    let now = d.clock.now()
    d.outbox.launched()
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 6, guardian: .acala), at: now), tried: false)
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today), lamp: UUID(), at: now), tried: false)
    #expect(await d.outbox.flush() == [:])
    #expect(d.kinds == [.profile, .lightLamp], "nothing after the offline try was sent")
    // Unforced, the profile waits out its backoff; the lightLamp, never tried in this launch, goes.
    #expect(await d.outbox.flush() == [.lightLamp: 1])
    #expect(d.kinds == [.profile])
    #expect(await d.outbox.flush(force: true) == [.profile: 1])
    #expect(d.server.profile(of: try #require(d.server.currentAccount))?.mansion == 6)
}

@Test func a401StopsTheFlushAndKeepsEverything() async throws {
    let d = try await Desk()
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 7, guardian: .acala), at: d.clock.now()), tried: false)
    d.server.expireSessions()
    #expect(await d.outbox.flush(force: true) == [:])
    #expect(d.kinds == [.profile])
}

// MARK: - Drop rules

@Test func definitiveAnswersDropTheRecord() async throws {
    let d = try await Desk()
    let id = try await d.server.lightLamp(d.lampRequest(d.today)).id
    let now = d.clock.now()
    let lamp = UUID()
    // `already` (the same day) is a 200: settled.
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today), lamp: lamp, at: now), tried: false)
    // lampNotFound, input (before the sealed day), notYet: dropped, and said why.
    d.outbox.enqueue(.tend(TendRequest(id: "gone", day: d.today.plus(1)), lamp: UUID(), at: now), tried: false)
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today.plus(-1)), lamp: UUID(), at: now), tried: false)
    d.outbox.enqueue(.close(CloseRequest(id: id, outcome: .tied, day: d.today), lamp: UUID(), at: now), tried: false)
    let settled = await d.outbox.flush(force: true)
    #expect(settled == [.tend: 3, .close: 1])
    #expect(d.outbox.isEmpty)
    #expect(d.outbox.dropped.map(\.why) == ["lampNotFound", "input", "notYet"])
}

/// A tend for a lamp the server has closed is refused for good (409 with the lamp's status, server 1eb0923): dropped.
@Test func aTendForALampTheServerHasClosedIsDropped() async throws {
    let d = try await Desk()
    let id = try await d.server.lightLamp(d.lampRequest(d.today)).id
    for n in 1...6 { _ = try await d.server.tend(TendRequest(id: id, day: d.today.plus(n))) }
    _ = try await d.server.close(CloseRequest(id: id, outcome: .returned, day: d.today.plus(7)))
    d.outbox.enqueue(.tend(TendRequest(id: id, day: d.today.plus(8)), lamp: UUID(), at: d.clock.now()), tried: false)
    let settled = await d.outbox.flush(force: true)
    #expect(settled == [.tend: 1])
    #expect(d.outbox.isEmpty && d.outbox.dropped.map(\.why) == ["closed"])
}

@Test func aRecordFourteenDaysOldIsDropped() async throws {
    let d = try await Desk(faults: [WalkFault(call: "profile", status: 503)])
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 8, guardian: .acala), at: d.clock.now()))
    d.clock.advance(days: 14)
    d.outbox.launched()
    await d.outbox.flush(force: true)
    #expect(d.kinds == [.profile], "still kept at exactly 14 days (the 503 was taken)")
    d.clock.advance(1)
    d.outbox.launched()
    let before = d.log.entries.count
    #expect(await d.outbox.flush(force: true) == [:])
    #expect(d.outbox.isEmpty && d.outbox.dropped.last?.why == "old")
    #expect(d.calls(from: before).isEmpty)
}

@Test func aLostLightLampIsAdoptedFromMeWhenTheResendIs409Lit() async throws {
    // R04: the 201 was lost; the resend is 409 lit; the lamp with the same sealed day, door, shadow and lot is hers.
    let d = try await Desk(faults: [WalkFault(call: "lamp", error: "lost")])
    let local = UUID()
    var lamp = storedLamp(sealed: d.today)
    lamp.local = local
    d.phone.set { $0.lamp = lamp }
    let req = d.lampRequest(d.today)
    #expect(await failure { _ = try await d.server.lightLamp(req) } == .offline(.networkConnectionLost))
    d.outbox.enqueue(.lightLamp(req, lamp: local, at: d.clock.now()))
    d.outbox.enqueue(.tend(TendRequest(id: "", day: d.today.plus(1)), lamp: local, at: d.clock.now()))
    #expect(await d.outbox.flush(force: true) == [.lightLamp: 1, .tend: 1])
    let id = try #require(d.phone.get().lamp?.id)
    #expect(try await d.server.me()?.litLamp?.id == id)
    #expect(try await d.server.me()?.litLamp?.night == 2)
}

/// 409 lit for another lamp the phone never let go (deviation lamp-lit-elsewhere): no close of it can be sent, and the
/// same lightLamp sent again would be refused again, so it is dropped ("lit"); the lamp stays on the phone without an
/// id. A lamp she let go is closed first (LampLitTests).
@Test func a409LitForAnotherLampIsDroppedWhenNoCloseCanLand() async throws {
    let d = try await Desk()
    _ = try await d.server.lightLamp(d.lampRequest(d.today, lot: 12))
    d.outbox.enqueue(.lightLamp(d.lampRequest(d.today, lot: 46), lamp: UUID(), at: d.clock.now()), tried: false)
    #expect(await d.outbox.flush(force: true) == [.lightLamp: 1])
    #expect(d.kinds.isEmpty && d.outbox.dropped.map(\.why) == ["lit"])
}

// MARK: - The flush after a successful call

@Test func anySuccessfulCallFlushesTheOutbox() async throws {
    let d = try await Desk(faults: [WalkFault(call: "profile", offline: true)])
    var spawned: [() async -> Void] = []
    let api = FlushingAPI(d.server, outbox: d.outbox, spawn: { spawned.append($0) })
    await #expect(throws: APIFailure.self) { try await api.setProfile(ProfileRequest(mansion: 9, guardian: .acala)) }
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 9, guardian: .acala), at: d.clock.now()))
    #expect(spawned.isEmpty)
    await api.record(.lamp)
    #expect(spawned.isEmpty, "an event says nothing about the network")
    _ = try await api.health()
    #expect(spawned.count == 1)
    for s in spawned { await s() }
    #expect(d.outbox.isEmpty)
    _ = try await api.me()
    #expect(spawned.count == 1, "nothing queued: no flush")
}

// MARK: - The file

@Test func theOutboxFileKeepsTheRecordsAndGoesWhenEmpty() throws {
    let dir = scratchFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = FileOutboxStore(directory: dir)
    #expect(store.load().isEmpty)
    let now = Date(timeIntervalSince1970: 1_796_900_000)
    let records: [OutboxRecord] = [.profile(ProfileRequest(mansion: 1, guardian: .acala), at: now),
                                   .tend(TendRequest(id: "x", day: DayKey("2026-12-11")!), lamp: UUID(), at: now)]
    store.save(records)
    #expect(FileOutboxStore(directory: dir).load() == records)
    let file = dir.appendingPathComponent("outbox.json")
    #expect(ProtectedFile.isExcludedFromBackup(file))
    try Data("not json".utf8).write(to: file)
    #expect(store.load().isEmpty)
    store.save(records)
    store.save([])
    #expect(!FileManager.default.fileExists(atPath: file.path))
}

@Test func aRecordNeverHoldsFreeText() throws {
    let r = OutboxRecord.lightLamp(LampRequest(sealedDay: DayKey("2026-12-10")!, door: .work, shadow: .above, block: .hiddenHand,
                                               remedy: .seal, lot: 46, grade: .tight, loosenNight: 5, matter: "m-1"),
                                   lamp: UUID(), at: Date())
    let keys = try #require(try JSONSerialization.jsonObject(with: r.body) as? [String: Any]).keys
    #expect(Set(keys) == ["sealedDay", "door", "shadow", "block", "remedy", "lot", "grade", "loosenNight", "matter"])
}

// MARK: - Erase everything (R6)

@Test func clearEmptiesTheOutboxAndItsTries() async throws {
    let d = try await Desk(faults: [WalkFault(call: "profile", status: 503)])
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 2, guardian: .acala), at: d.clock.now()))
    await d.outbox.flush(force: true)
    d.outbox.clear()
    #expect(d.outbox.isEmpty && d.store.load().isEmpty)
    d.outbox.enqueue(.profile(ProfileRequest(mansion: 3, guardian: .acala), at: d.clock.now()), tried: false)
    #expect(d.outbox.hasDue, "a cleared outbox forgets what it tried")
}

@Test func theEraseWipeSendsNothingQueuedAndNoStaleTokenToTheNextAccount() async throws {
    // keeping.js forgetView, natively: deleteAccount, then phone, outbox and token are cleared before the restart.
    let dir = scratchFolder()
    defer { try? FileManager.default.removeItem(at: dir) }
    let clock = TestDayClock(day: "2026-12-10")
    let tokens = FileTokenStore(directory: dir)
    let log = RequestLog()
    let server = FakeServer(FakeServerConfig(ai: false), day: clock, tokens: tokens, log: log, oracle: .standIn)
    // Two builds once failed to read phone.json: both files were moved aside, and they hold her birth date (review 7).
    let unreadable = Data(#"{"v":1,"chart":{"birth":"1994-03-02"},"lamp":"not a lamp"}"#.utf8)
    for _ in 0..<2 {
        try unreadable.write(to: dir.appendingPathComponent("phone.json"))
        #expect(FilePhoneStore(directory: dir).get() == PhoneState())
    }
    let aside = ["phone.unreadable.json", "phone.unreadable.2.json"]
    #expect(aside.allSatisfy { FileManager.default.fileExists(atPath: dir.appendingPathComponent($0).path) })
    // Nothing else in the folder is the phone's to erase.
    try Data("{}".utf8).write(to: dir.appendingPathComponent("phone.unreadable.notes.json"))
    // A purchase refused as another account's, kept beside the outbox (review 11).
    FileOutboxStore(directory: dir).saveRefusals([7: clock.now()])
    #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("refused.json").path))
    let phone = FilePhoneStore(directory: dir)
    let outbox = Outbox(store: FileOutboxStore(directory: dir), api: server, day: clock)
    outbox.attach(phone: phone)
    _ = try await server.join(invite: FakeServer.inviteCode)
    let first = try #require(server.currentAccount)
    let id = try await server.lightLamp(LampRequest(sealedDay: clock.today, door: .work, shadow: .above, block: .hiddenHand,
                                                     remedy: .seal, lot: 46, grade: .tight, loosenNight: 5, matter: nil)).id
    var lamp = storedLamp(sealed: clock.today, id: id)
    lamp.local = UUID()
    phone.set { $0.lamp = lamp }
    outbox.enqueue(.tend(TendRequest(id: id, day: clock.today.plus(1)), lamp: lamp.local, at: clock.now()))
    outbox.enqueue(.profile(ProfileRequest(mansion: 4, guardian: .acala), at: clock.now()))

    try await server.deleteAccount()
    phone.clear()
    outbox.clear()
    tokens.clear()

    for name in ["phone.json", "outbox.json", "session", "refused.json"] + aside {
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path), "\(name)")
    }
    #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("phone.unreadable.notes.json").path))
    let before = log.entries.count
    _ = try await server.join(invite: FakeServer.inviteCode)
    let second = try #require(server.currentAccount)
    #expect(second != first)
    outbox.launched()
    #expect(await outbox.flush(force: true) == [:])
    #expect(log.entries.dropFirst(before).map(\.path) == ["/api/session"])
    #expect(log.entries.dropFirst(before).first?.headerNames == ["content-type"], "no stale token on the new session")
    #expect(FilePhoneStore(directory: dir).get() == PhoneState())
}
