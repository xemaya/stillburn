// The tapes the web oracle wrote, replayed through TapeAPI and the contract (B's day-1 gate, architecture.md 5.3):
// every tape reads, and its bodies are canonical as Swift writes them; every answer decodes into its route's type;
// F02's requests, made as the scripts will make them, are the web's byte for byte and get the server's ids back; and a
// request the tape does not hold fails.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

// MARK: Every tape

@Test func everyTapeReadsAndItsBodiesAreCanonical() throws {
    let ids = try Tape.all()
    #expect(ids.contains("F02"))
    for id in ids {
        let tape = try Tape.load(id)
        #expect(tape.id == id)
        #expect(!tape.calls.isEmpty, "\(id)")
        #expect(tape.sources.count == 64, "\(id): the sources hash")
        for c in tape.calls {
            #expect(c.path.hasPrefix("/api/"), "\(id): \(c.describe)")
            if let b = c.body { #expect(try JSONValue.parse(b).canonical == b, "\(id): \(c.describe)") }
        }
    }
}

/// The type each route answers with, decoded from a tape's answer; nil when it decodes.
private func problem(decoding c: Tape.Call) -> String? {
    guard let response = c.response else { return (200..<300).contains(c.status) ? "a 2xx with no body" : nil }
    let data = Data(response.canonical.utf8)
    let d = JSONDecoder()
    do {
        guard (200..<300).contains(c.status) else {
            _ = try d.decode(ErrorBody.self, from: data)
            return nil
        }
        switch c.path.split(separator: "?").first.map(String.init) ?? c.path {
        case "/api/health": _ = try d.decode(HealthResponse.self, from: data)
        case "/api/session": _ = try d.decode(SessionResponse.self, from: data)
        case "/api/me": _ = try d.decode(MeResponse.self, from: data)
        case "/api/consent": _ = try d.decode(ConsentResponse.self, from: data)
        case "/api/profile", "/api/event", "/api/account/delete", "/api/logout": _ = try d.decode(OKResponse.self, from: data)
        case "/api/restate": _ = try d.decode(RestateResult.self, from: data)
        case "/api/reading": _ = try d.decode(ReadingResult.self, from: data)
        case "/api/lamp": _ = try d.decode(LampLitResponse.self, from: data)
        case "/api/lamp/tend": _ = try d.decode(TendResult.self, from: data)
        case "/api/lamp/close": _ = try d.decode(CloseResponse.self, from: data)
        case "/api/lamp/gift": _ = try d.decode(GiftResponse.self, from: data)
        case "/api/iap/verify": _ = try d.decode(VerifyResponse.self, from: data)
        default: return "no contract type for \(c.path)"
        }
        return nil
    } catch {
        return String(describing: error)
    }
}

@Test func everyAnswerDecodesIntoTheContract() throws {
    for id in try Tape.all() {
        for c in try Tape.load(id).calls where c.offline != true {
            let p = problem(decoding: c)
            #expect(p == nil, "\(id): \(c.describe) -> \(c.status): \(p ?? "")")
        }
    }
}

// MARK: F02, as the scripts will ask it

/// The `api` lines a request log makes, ids numbered as the transcript numbers them.
func apiLines(_ log: RequestLog) -> [String] {
    var ids: [String: Int] = [:]
    var jws: [String: Int] = [:]
    return log.entries.map { e in
        Transcript.normalise("api \(e.method) \(e.path)" + (e.body.map { " " + $0 } ?? "") + " -> \(e.status)", ids: &ids, jws: &jws)
    }
}

/// The golden's `api` lines, without their times.
func goldenAPILines(_ id: String) throws -> [String] {
    try Walk.load(id).golden().split(separator: "\n").map { String($0.dropFirst(9)) }.filter { $0.hasPrefix("api ") }
}

@Test func f02ReplaysAsTheScriptsWillAskIt() async throws {
    let log = RequestLog()
    let api = TapeAPI(tape: try Tape.load("F02"), log: log)
    let told = "SENTINEL-TOLD the matter in her words"
    let today = try #require(DayKey("2026-12-10"))

    // main.js boot: no session yet, so the invite, then the account.
    #expect(try await api.me() == nil)
    let session = try await api.join(invite: "<invite>")
    #expect(session.user.id == TapeAPI.uuid(1))
    var me = try #require(try await api.me())
    #expect(me.ai.on && me.ai.provider == "Example Model Co" && me.noticeDue && !me.aiAllowed)
    #expect(me.accountToken == UUID(uuidString: TapeAPI.account))
    #expect(me.wallet.balance == 1 && me.wallet.free == 1)
    #expect(me.lamps.isEmpty && me.litLamp == nil)

    // opening.js: arrive, breathe, take, the birth date, the guardian appearing, the plate sealed; then her star and
    // guardian (only the mansion and guardian leave the phone).
    await api.record(.arrive(hour: 21))
    await api.record(.breath(bucket: "even"))
    await api.record(.take(object: .lamp, switched: false))
    await api.record(.birth)
    await api.record(.appear)
    await api.record(.seal)
    try await api.setProfile(ProfileRequest(mansion: 15, guardian: .amitabha))
    // home.js: the main screen, no lamp yet; main.js: something on her mind, so the account is read again.
    await api.record(.home(dust: 0, lamp: .none))
    await api.record(.ask)
    me = try #require(try await api.me())
    #expect(me.user.guardian == .amitabha && me.user.mansion == 15)

    // asking.js: the door, the shadow, the notice agreed, her words, the line she recognises.
    await api.record(.door(.love, hit: false))
    await api.record(.shadow(.love, .left))
    let consent = try await api.answerNotice(ConsentRequest(version: me.ai.version, ai: true, health: true))
    #expect(consent.consent.granted && consent.consent.current)
    await api.record(.tell(words: 6))
    let restated = try await api.restate(RestateRequest(door: .love, shadow: .left, text: told, rejected: [], today: today))
    guard case .line(let line, let source, let plan, let matter, _) = restated else {
        Issue.record("restate: \(restated)")
        return
    }
    #expect(source == .model)
    #expect(plan == Plan(route: .knot, act: nil, occasion: false, occasionInDays: nil))
    #expect(matter == TapeAPI.uuid(2))
    await api.record(.restate(source: "model", attempt: 1))
    await api.record(.confirm(attempt: 1, edited: false))
    me = try #require(try await api.me())
    #expect(me.aiAllowed && !me.noticeDue)
    await api.record(.plan(route: .knot, act: nil, occasion: false))

    // reading.js and clearing.js: the reading for the matter, the turn, the send-off; lamp.js: the first lamp.
    let read = try await api.reading(ReadingRequest(door: .love, shadow: .left, grade: .hand, line: line, text: told,
                                                    object: .lamp, still: false, matter: matter))
    guard case .slots(let slots) = read else {
        Issue.record("reading: \(read)")
        return
    }
    #expect(slots.block == .hollow && slots.remedy == .sendoff && slots.emotion == .anger && slots.source == .model)
    #expect(slots.focus == "on your project" && slots.matter == matter && !slots.foretold)
    await api.record(.turn)
    await api.record(.reading(source: "model", grade: .hand, lot: 54))
    await api.record(.clear(slots.remedy))
    let lit = try await api.lightLamp(LampRequest(sealedDay: today, door: .love, shadow: .left, block: slots.block,
                                                  remedy: slots.remedy, lot: 54, grade: .hand, loosenNight: 5, matter: matter))
    #expect(lit.night == 1 && lit.id == TapeAPI.uuid(3))
    await api.record(.lamp)
    // home.js: back on the main screen, the lamp lit.
    await api.record(.home(dust: 0, lamp: .lit))

    #expect(api.failures.isEmpty, "\(api.failures.joined(separator: "; "))")
    #expect(api.unmatched.isEmpty, "\(api.unmatched.map(\.describe))")
    // Each request is the web's, byte for byte, and in the web's order.
    let mine = apiLines(log)
    let golden = try goldenAPILines("F02")
    #expect(mine == golden, "\(firstDifference(golden.joined(separator: "\n"), mine.joined(separator: "\n")))")
    #expect(mine.count == 29)
}

// MARK: Matching

@Test func aRequestTheTapeDoesNotHoldFails() async throws {
    let log = RequestLog()
    let api = TapeAPI(tape: try Tape.load("F02"), log: log)
    // The web asked for the account first.
    await #expect(throws: APIFailure.offline(.cannotConnectToHost)) { try await api.join(invite: "<invite>") }
    #expect(try await api.me() == nil)
    // Another invite is another body.
    await #expect(throws: APIFailure.offline(.cannotConnectToHost)) { try await api.join(invite: "someone else's") }
    _ = try await api.join(invite: "<invite>")
    // An event the web never sent: swallowed, as every event is, but a failure of the replay.
    await api.record(.door(.work, hit: true))
    #expect(api.failures.count == 3)
    #expect(api.failures[0] == "request 1, POST /api/session {\"invite\":\"<invite>\"}: the tape's next request is GET /api/me")
    #expect(api.failures[1].hasPrefix("request 3, POST /api/session {\"invite\":\"someone else's\"}: the tape's next request is"))
    #expect(api.failures[2] == "request 5, POST /api/event {\"name\":\"door\",\"props\":{\"door\":\"work\",\"hit\":true}}: the tape holds no such event")
    // Nothing is logged for a request that got no answer.
    #expect(log.entries.map(\.status) == [401, 201])
}

/// An event may arrive after a request the web made later (Flow.event sends it from a background task); every other
/// request keeps the tape's order.
@Test func eventsMayComeLateButRequestsKeepTheirOrder() async throws {
    let api = TapeAPI(tape: try Tape.load("F02"), log: RequestLog())
    _ = try await api.me()
    _ = try await api.join(invite: "<invite>")
    _ = try await api.me()
    await api.record(.breath(bucket: "even"))
    try await api.setProfile(ProfileRequest(mansion: 15, guardian: .amitabha))
    await api.record(.arrive(hour: 21))
    await api.record(.birth)
    await api.record(.take(object: .lamp, switched: false))
    #expect(api.failures.isEmpty, "\(api.failures.joined(separator: "; "))")
    // The next request of the tape is the account again; the notice is not.
    await #expect(throws: APIFailure.offline(.cannotConnectToHost)) {
        try await api.answerNotice(ConsentRequest(version: "ai-2026-12-09", ai: true, health: true))
    }
    #expect(api.failures.count == 1)
}

private func day(_ s: String) throws -> DayKey {
    guard let d = DayKey(s) else { throw WalkError.bad("day \(s)") }
    return d
}

private func call(_ method: String, _ path: String, _ body: String?, _ status: Int, _ response: String?,
                  offline: Bool? = nil) throws -> Tape.Call {
    Tape.Call(method: method, path: path, body: body, status: status, response: try response.map(JSONValue.parse), offline: offline)
}

@Test func theServersErrorsAreTheContractsErrors() async throws {
    let reading = #"{"door":"love","grade":"hand","line":"l","matter":"<id:1>","object":"lamp","shadow":"left","still":false,"text":"t"}"#
    let tape = Tape(id: "T", server: FakeServerConfig(ai: true), calls: [
        try call("GET", "/api/me", nil, 401, #"{"error":"auth"}"#),
        try call("POST", "/api/reading", reading, 429, #"{"error":"limit"}"#),
        try call("POST", "/api/lamp/tend", #"{"day":"2026-12-11","id":"<id:2>"}"#, 0, nil, offline: true),
        try call("POST", "/api/account/delete", #"{"confirm":"delete"}"#, 401, #"{"error":"auth"}"#),
    ])
    let log = RequestLog()
    let api = TapeAPI(tape: tape, log: log)
    #expect(try await api.me() == nil)
    let r = ReadingRequest(door: .love, shadow: .left, grade: .hand, line: "l", text: "t", object: .lamp, still: false,
                           matter: TapeAPI.uuid(1))
    await #expect(throws: APIFailure.server(.limit)) { try await api.reading(r) }
    let day = try #require(DayKey("2026-12-11"))
    await #expect(throws: APIFailure.offline(.notConnectedToInternet)) { try await api.tend(TendRequest(id: TapeAPI.uuid(2), day: day)) }
    try await api.deleteAccount()
    #expect(api.failures.isEmpty, "\(api.failures.joined(separator: "; "))")
    #expect(api.unmatched.isEmpty)
    #expect(log.entries.map(\.status) == [401, 429, 401])
    // The tape is spent: anything more fails.
    await #expect(throws: APIFailure.offline(.cannotConnectToHost)) { try await api.me() }
    #expect(api.failures == ["request 5, GET /api/me: the tape holds no more requests"])
}

/// A call the walk's fault held back (`delayMs`, tape.mjs) answers that much later in stage time, and its `api` line
/// comes with the answer, as on the web (review 1210-B 2). Without a clock the same tape answers at once.
@MainActor @Test func aLateAnswerWaitsOnTheStageClock() async throws {
    let tape = Tape(id: "T", server: FakeServerConfig(ai: false), calls: [
        Tape.Call(method: "GET", path: "/api/me", body: nil, status: 401, response: try JSONValue.parse(#"{"error":"auth"}"#),
                  delayMs: 5000),
    ])
    let clock = VirtualClock()
    let log = RequestLog()
    let api = TapeAPI(tape: tape, log: log, clock: clock)
    let asked = Task { @MainActor in try await api.me() }
    for _ in 0..<1000 where clock.pending == 0 { await Task.yield() }
    try #require(clock.pending == 1, "the late answer is not waiting on the clock")
    #expect(log.entries.isEmpty, "logged before it was answered")
    #expect(clock.advance())
    #expect(clock.now == 5000)
    #expect(try await asked.value == nil)
    #expect(log.entries.map(\.status) == [401])
    #expect(api.failures.isEmpty && api.unmatched.isEmpty)

    let atOnce = TapeAPI(tape: tape, log: RequestLog())
    #expect(try await atOnce.me() == nil)
}

/// The server's ids go out as fixed UUIDs and come back as the tape's numbers; an id the phone made itself takes the
/// next number, as tape.mjs gives it.
@Test func idsGoOutAndComeBackAsTheTapesNumbers() async throws {
    let tape = Tape(id: "T", server: FakeServerConfig(ai: false), calls: [
        try call("POST", "/api/lamp", #"{"block":"hollow","door":"love","grade":"hand","loosenNight":5,"lot":54,"remedy":"sendoff","sealedDay":"2026-12-10","shadow":"left"}"#,
                 201, #"{"id":"<id:1>","night":1}"#),
        try call("POST", "/api/lamp/tend", #"{"day":"2026-12-11","id":"<id:1>"}"#, 200, #"{"night":2}"#),
        try call("POST", "/api/lamp/close", #"{"day":"2026-12-17","id":"<id:2>","outcome":"returned"}"#, 200, #"{"status":"returned"}"#),
    ])
    let api = TapeAPI(tape: tape, log: RequestLog())
    let lit = try await api.lightLamp(LampRequest(sealedDay: try day("2026-12-10"), door: .love, shadow: .left, block: .hollow,
                                                  remedy: .sendoff, lot: 54, grade: .hand, loosenNight: 5, matter: nil))
    #expect(lit.id == TapeAPI.uuid(1))
    #expect(try await api.tend(TendRequest(id: lit.id, day: try day("2026-12-11"))) == .tended(night: 2, missed: false))
    let mine = "1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed"
    let closed = try await api.close(CloseRequest(id: mine, outcome: .returned, day: try day("2026-12-17")))
    #expect(closed.status == .returned)
    #expect(api.failures.isEmpty, "\(api.failures.joined(separator: "; "))")
}

// MARK: Canonical JSON (tape.mjs canonicalJSON)

@Test func canonicalJSONIsTheWebs() throws {
    let v = try JSONValue.parse(#"{"b":1,"a":[null,{"d":null,"c":"x\n\u0001/"}],"e":1.5,"f":1e21,"g":-0,"h":0.000001,"i":1e-7,"j":123456789012}"#)
    #expect(v.canonical == #"{"a":[null,{"c":"x\n\u0001/"}],"b":1,"e":1.5,"f":1e+21,"g":0,"h":0.000001,"i":1e-7,"j":123456789012}"#)
    // Keys sort by UTF-16 code unit, as Array.prototype.sort does: upper case, then the underscore, then lower case.
    #expect(try JSONValue.parse(#"{"a":1,"_":2,"B":3,"é":4,"aa":5}"#).canonical == #"{"B":3,"_":2,"a":1,"aa":5,"é":4}"#)
    #expect(try JSONValue.parse(#"[true,false,"\"\\",[],{}]"#).canonical == #"[true,false,"\"\\",[],{}]"#)
    #expect(JSONValue.number(54) == "54" && JSONValue.number(0.1 + 0.2) == "0.30000000000000004")
    #expect(JSONValue.number(1e20) == "100000000000000000000" && JSONValue.number(2.5e-7) == "2.5e-7")
}
