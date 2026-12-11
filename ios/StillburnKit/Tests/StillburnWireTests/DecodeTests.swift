// Every contract fixture decodes with the wire types, through the same decoder the HTTP client and FakeServer use
// (architecture.md 9.4, first gate: "All 54 contract fixtures decode").

import Foundation
import Testing
import StillburnRules
import StillburnWire

/// What each fixture is the answer of: the type it decodes to.
private func decodeFixture(_ name: String, status: Int) throws -> String {
    let data = try Fixtures.data(name)
    func value<T: Decodable>(_ t: T.Type) throws -> T { try WireCodec.decode(T.self, status: status, data: data) }
    switch name {
    case "health": return "\(try value(HealthResponse.self).ok)"
    case let n where n.hasPrefix("session-"): return try value(SessionResponse.self).user.id
    case let n where n.hasPrefix("me-"): return "\(try value(MeResponse.self).lamps.count)"
    case "consent-200": return "\(try value(ConsentResponse.self).consent.current)"
    case "profile-200", "event-200", "account-delete-200": return "\(try value(OKResponse.self).ok)"
    case let n where n.hasPrefix("restate-"): return "\(try value(RestateResult.self))"
    case let n where n.hasPrefix("reading-"): return "\(try value(ReadingResult.self))"
    case "lamp-201": return try value(LampLitResponse.self).id
    case let n where n.hasPrefix("tend-"): return "\(try value(TendResult.self))"
    case let n where n.hasPrefix("close-"): return "\(try value(CloseResponse.self).status)"
    case let n where n.hasPrefix("iap-verify-"): return "\(try value(VerifyResponse.self).added)"
    case let n where n.hasPrefix("gift-"): return "\(try value(GiftResponse.self).given)"
    case let n where n.hasPrefix("error-"):
        do {
            _ = try value(OKResponse.self)
            return "no failure"
        } catch let f as APIFailure {
            guard case .server(let e) = f else { return "not a server error: \(f)" }
            return "\(e)"
        }
    default: throw Fixtures.Missing(name: name)
    }
}

@Test func theIndexListsFiftyFourFixturesAndEachIsThere() throws {
    let index = try Fixtures.index
    #expect(index.count == 54)
    #expect(Set(index.map(\.name)).count == 54)
    let files = try FileManager.default.contentsOfDirectory(atPath: Fixtures.folder.path)
        .filter { $0.hasSuffix(".json") && $0 != "INDEX.json" }
    #expect(Set(files.map { String($0.dropLast(5)) }) == Set(index.map(\.name)))
}

@Test(arguments: try Fixtures.index)
func everyFixtureDecodes(_ e: Fixtures.Entry) throws {
    let shown = try decodeFixture(e.name, status: e.status)
    if e.status >= 400 {
        #expect(!shown.hasPrefix("unexpected") && shown != "no failure", "\(e.name): \(shown)")
    } else {
        #expect(!shown.isEmpty, "\(e.name)")
    }
}

@Test func meFixturesReadAsTheContractSays() throws {
    let fresh = try WireCodec.decode(MeResponse.self, status: 200, data: Fixtures.data("me-fresh"))
    #expect(fresh.lamps.isEmpty && fresh.litLamp == nil)
    #expect(fresh.wallet.balance == fresh.wallet.free + fresh.wallet.bought - fresh.wallet.refunded + fresh.wallet.given - fresh.wallet.used)
    #expect(fresh.accountToken != nil)
    #expect(fresh.appAccountToken == fresh.appAccountToken?.lowercased())

    let lit = try WireCodec.decode(MeResponse.self, status: 200, data: Fixtures.data("me-lamp-lit"))
    let lamp = try #require(lit.litLamp)
    #expect(lamp.sealedDay == DayKey("2026-12-10") && lamp.door == .work && lamp.shadow == .above)
    #expect(lamp.block == .hiddenHand && lamp.remedy == .seal && lamp.lot == 46 && lamp.grade == .tight)
    #expect(lamp.loosenNight == 5 && lamp.night == 1 && lamp.lastDay == DayKey("2026-12-10"))
    #expect(lit.wallet.used == 1 && lit.wallet.balance == 0)
    #expect(lit.aiAllowed && !lit.noticeDue)

    let bought = try WireCodec.decode(MeResponse.self, status: 200, data: Fixtures.data("me-after-purchase"))
    #expect(bought.wallet.bought > 0)
    #expect(bought.wallet.products == ["stillburn.lamp.one", "stillburn.lamp.three"])
}

@Test func restateFixturesBecomeTheirCases() throws {
    func r(_ n: String) throws -> RestateResult { try WireCodec.decode(RestateResult.self, status: 200, data: Fixtures.data(n)) }
    guard case .ask(let q, _, let matter) = try r("restate-model-probe") else { Issue.record("probe"); return }
    #expect(q.question == "Tired from what?" && q.options.count == 3 && !matter.isEmpty)
    guard case .line(_, let source, let plan, _, _) = try r("restate-model-line-when") else { Issue.record("when"); return }
    #expect(source == .model && plan?.route == .when)
    guard case .line(_, _, _, _, let reason) = try r("restate-model-line-failed-check") else { Issue.record("check"); return }
    #expect(reason?.hasPrefix("checked") == true)
    guard case .line(_, let s2, _, _, let why) = try r("restate-template-model-down") else { Issue.record("down"); return }
    #expect(s2 == .template && why == "timeout")
    guard case .line(_, let s3, _, _, _) = try r("restate-template-no-consent") else { Issue.record("consent"); return }
    #expect(s3 == .template)
    guard case .declined = try r("restate-model-decline") else { Issue.record("model decline"); return }
    guard case .declined = try r("restate-server-decline") else { Issue.record("server decline"); return }
    guard case .crisis(let m1) = try r("restate-model-crisis") else { Issue.record("model crisis"); return }
    #expect(m1 != nil)
    guard case .crisis = try r("restate-server-crisis") else { Issue.record("server crisis"); return }
}

@Test func readingAndLampFixturesBecomeTheirCases() throws {
    func r(_ n: String) throws -> ReadingResult { try WireCodec.decode(ReadingResult.self, status: 200, data: Fixtures.data(n)) }
    guard case .slots(let s) = try r("reading-model") else { Issue.record("model"); return }
    #expect(s.block == .hiddenHand && s.focus == "on your project" && s.remedy == .seal && s.foretold && s.source == .model)
    guard case .slots(let t) = try r("reading-template-model-down") else { Issue.record("down"); return }
    #expect(t.source == .template && t.line == nil)
    guard case .crisis(let none) = try r("reading-server-crisis") else { Issue.record("server crisis"); return }
    #expect(none == nil)
    guard case .declined = try r("reading-server-decline") else { Issue.record("decline"); return }

    func tend(_ n: String) throws -> TendResult { try WireCodec.decode(TendResult.self, status: 200, data: Fixtures.data(n)) }
    #expect(try tend("tend-200") == .tended(night: 2, missed: false))
    #expect(try tend("tend-200-missed") == .tended(night: 3, missed: true))
    #expect(try tend("tend-200-done") == .done)
    guard case .already = try tend("tend-200-already") else { Issue.record("already"); return }

    let closed = try WireCodec.decode(CloseResponse.self, status: 200, data: Fixtures.data("close-200-already"))
    #expect(closed.already == true)
    let again = try WireCodec.decode(VerifyResponse.self, status: 200, data: Fixtures.data("iap-verify-200-again"))
    let added = try WireCodec.decode(VerifyResponse.self, status: 200, data: Fixtures.data("iap-verify-200-added"))
    #expect(added.added && !again.added && added.lamps == again.lamps)
}

@Test func aWrongShapeIsADecodingFailureThatNamesWhereNotWhat() throws {
    let data = Data(#"{"user":{"id":"u","since":"secret words"}}"#.utf8)
    do {
        _ = try WireCodec.decode(SessionResponse.self, status: 201, data: data)
        Issue.record("decoded")
    } catch let f as APIFailure {
        guard case .decoding(let where_) = f else { Issue.record("\(f)"); return }
        #expect(where_.contains("SessionResponse") && where_.contains("user.since"))
        #expect(!where_.contains("secret"))
    }
}

@Test func unknownLampStatusesAndBrokenLampsDoNotSinkMe() throws {
    var me = try JSONSerialization.jsonObject(with: Fixtures.data("me-lamp-lit")) as! [String: Any]
    var lamps = me["lamps"] as! [[String: Any]]
    var odd = lamps[0]
    odd["status"] = "someday"
    var broken = lamps[0]
    broken["door"] = 7
    lamps += [odd, broken]
    me["lamps"] = lamps
    let decoded = try WireCodec.decode(MeResponse.self, status: 200, data: JSONSerialization.data(withJSONObject: me))
    #expect(decoded.lamps.count >= 1)
    #expect(decoded.litLamp != nil)
}

@Test func requestsAreSentWithSortedKeysAndNoEscapedSlashes() {
    let r = RestateRequest(door: .work, shadow: .above, text: "a/b", today: DayKey("2026-12-10"))
    let s = String(decoding: WireCodec.encode(r), as: UTF8.self)
    #expect(s.contains(#""text":"a/b""#))
    #expect(s.hasPrefix(#"{"door":"work""#))
    #expect(String(decoding: WireCodec.encode(DeleteRequest()), as: UTF8.self) == #"{"confirm":"delete"}"#)
}
