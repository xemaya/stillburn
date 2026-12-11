// What the HTTP client puts on the wire (architecture.md 9.4: "Headers are right: no Origin, Content-Type on every
// POST, the Bearer token"), first as built, then as a URLSession sends it to a stub.

import Foundation
import Testing
@testable import StillburnWire
import StillburnRules

private let base = URL(string: "http://127.0.0.1:9/")!

@Test(arguments: APICall.all)
func eachCallIsBuiltAsTheContractSays(_ call: APICall) throws {
    for token in [nil, "t0k"] as [String?] {
        let api = HTTPStillburnAPI(base: base, tokens: MemoryTokenStore(token), client: ClientInfo(build: "ios/1"))
        let r = api.request(call, body: nil)
        #expect(r.url?.absoluteString == "http://127.0.0.1:9" + call.path)
        #expect(r.httpMethod == call.method)
        #expect(r.value(forHTTPHeaderField: "Origin") == nil)
        #expect(r.value(forHTTPHeaderField: "Cookie") == nil)
        #expect(r.value(forHTTPHeaderField: "X-Stillburn-Client") == nil)
        #expect(r.httpShouldHandleCookies == false)
        #expect(r.value(forHTTPHeaderField: "Authorization") == token.map { "Bearer " + $0 })
        if call.isPost {
            #expect(r.value(forHTTPHeaderField: "Content-Type") == "application/json")
            #expect(r.httpBody == Data("{}".utf8))
        } else {
            #expect(r.value(forHTTPHeaderField: "Content-Type") == nil)
            #expect(r.httpBody == nil)
        }
        #expect(r.timeoutInterval == (call == .restate || call == .reading ? 20 : 15))
    }
}

@Test func theClientHeaderIsSentOnlyWhenAsked() {
    let api = HTTPStillburnAPI(base: base, tokens: MemoryTokenStore(), client: ClientInfo(build: "ios/7", sendsClientHeader: true))
    #expect(api.request(.me, body: nil).value(forHTTPHeaderField: "X-Stillburn-Client") == "ios/7")
}

@Test func theTableNamesEveryRouteOnce() {
    #expect(Set(APICall.all.map(\.description)).count == APICall.all.count)
    #expect(APICall.all.filter { !$0.isPost }.map(\.path) == ["/api/health", "/api/me"])
    #expect(APICall.lamp.answers(to: "lightLamp") && APICall.lamp.answers(to: "POST /api/lamp") && APICall.lamp.answers(to: "*"))
    #expect(!APICall.tend.answers(to: "lamp"))
}

/// A stubbed server: a 201 session with its cookie, then whatever `then` answers.
private func stubbed(_ then: @escaping @Sendable (SeenRequest) -> (Int, String)) -> (URL, Int) {
    StubProtocol.base { r in
        if r.path == "/api/session" {
            return (201, ["Set-Cookie": "sb_session=fresh_T0k-1; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000"],
                    Data(#"{"user":{"id":"u1","since":1,"guardian":null,"mansion":null}}"#.utf8))
        }
        let (status, body) = then(r)
        return (status, [:], Data(body.utf8))
    }
}

@Test func onTheWireThereIsNoOriginNoCookieAndTheTokenComesBackAsBearer() async throws {
    let (url, port) = stubbed { r in
        r.path == "/api/me" ? (200, String(decoding: (try? Fixtures.data("me-fresh")) ?? Data(), as: UTF8.self)) : (200, #"{"ok":true}"#)
    }
    let tokens = MemoryTokenStore()
    let log = RequestLog()
    let api = HTTPStillburnAPI(base: url, tokens: tokens, client: ClientInfo(build: "ios/1"), log: log, protocols: [StubProtocol.self])
    _ = try await api.join(invite: "WALK-GATE")
    #expect(tokens.load() == "fresh_T0k-1")
    let me = try await api.me()
    #expect(me != nil)
    try await api.setProfile(ProfileRequest(mansion: 3, guardian: .acala))
    let seen = StubProtocol.requests(port)
    #expect(seen.map(\.path) == ["/api/session", "/api/me", "/api/profile"])
    for r in seen {
        #expect(r.header("Origin") == nil, "\(r.path)")
        #expect(r.header("Cookie") == nil, "\(r.path)")
    }
    #expect(seen[0].header("Authorization") == nil)
    #expect(seen[0].header("Content-Type") == "application/json")
    #expect(seen[0].body == Data(#"{"invite":"WALK-GATE"}"#.utf8))
    #expect(seen[1].header("Authorization") == "Bearer fresh_T0k-1")
    #expect(seen[1].header("Content-Type") == nil)
    #expect(seen[2].header("Authorization") == "Bearer fresh_T0k-1")
    #expect(seen[2].header("Content-Type") == "application/json")
    #expect(seen[2].body == Data(#"{"guardian":"acala","mansion":3}"#.utf8))
    // The log keeps header names, lowercased and sorted, never their values; the canonical body of a POST.
    #expect(log.entries.map(\.headerNames) == [["content-type"], ["authorization"], ["authorization", "content-type"]])
    #expect(log.entries.map(\.status) == [201, 200, 200])
    #expect(log.entries[2].body == #"{"guardian":"acala","mansion":3}"#)
    #expect(log.entries[1].body == nil)
}

@Test func failuresComeBackAsTheContractsCases() async throws {
    let (url, _) = stubbed { r in
        switch r.path {
        case "/api/me": return (401, #"{"error":"auth"}"#)
        case "/api/lamp": return (409, #"{"error":"lit"}"#)
        case "/api/account/delete": return (401, #"{"error":"auth"}"#)
        case "/api/event": return (0, "")
        default: return (0, "")
        }
    }
    let api = HTTPStillburnAPI(base: url, tokens: MemoryTokenStore("x"), client: ClientInfo(build: "ios/1"), log: nil,
                               protocols: [StubProtocol.self])
    // /api/me: nil on a 401, as api.js (3915f62).
    #expect(try await api.me() == nil)
    let req = LampRequest(sealedDay: DayKey("2026-12-10")!, door: .work, shadow: .above, block: .hiddenHand, remedy: .seal,
                          lot: 46, grade: .tight, loosenNight: 5, matter: nil)
    await #expect(throws: APIFailure.server(.lit)) { _ = try await api.lightLamp(req) }
    // Delete: 401 counts as done.
    try await api.deleteAccount()
    // Offline is offline; an event never throws.
    await #expect(throws: APIFailure.offline(.notConnectedToInternet)) { _ = try await api.tend(TendRequest(id: "a", day: DayKey("2026-12-11")!)) }
    await api.record(.lamp)
}

/// api.js me() (3915f62): only a 401 says there is no account. A server restarting or answering otherwise throws, so
/// the boot asks again instead of sending her back to the invitation.
@Test func meIsNilOnlyWhenTheServerSaysThereIsNoAccount() async throws {
    for (status, body) in [(500, #"{"error":"server"}"#), (503, #"{"error":"purchases off"}"#), (502, "<html>bad gateway</html>")] {
        let (url, _) = stubbed { _ in (status, body) }
        let api = HTTPStillburnAPI(base: url, tokens: MemoryTokenStore("x"), client: ClientInfo(build: "ios/1"), log: nil,
                                   protocols: [StubProtocol.self])
        await #expect(throws: APIFailure.self, "\(status)") { _ = try await api.me() }
    }
}

@Test func aSecondSessionAnswerKeepsTheToken() async throws {
    let (url, _) = StubProtocol.base { _ in
        (200, ["Set-Cookie": "sb_session=other; Path=/"], Data(#"{"user":{"id":"u1","since":1}}"#.utf8))
    }
    let tokens = MemoryTokenStore("mine")
    let api = HTTPStillburnAPI(base: url, tokens: tokens, client: ClientInfo(build: "ios/1"), log: nil, protocols: [StubProtocol.self])
    _ = try await api.join(invite: nil)
    #expect(tokens.load() == "mine")
}
