// Decode every captured server response with the contract types, and print what each became.
import Foundation

@main
struct DecodeFixtures {
    static func main() throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1])
        let dec = JSONDecoder()
        var failures = 0
        func load(_ name: String) throws -> Data { try Data(contentsOf: dir.appendingPathComponent("\(name).json")) }
        func check<T: Decodable>(_ name: String, _ type: T.Type, _ show: (T) -> String = { "\($0)" }) {
            do { let v = try dec.decode(T.self, from: try load(name)); print("ok  ", name.padding(toLength: 34, withPad: " ", startingAt: 0), show(v)) }
            catch { failures += 1; print("FAIL", name, error) }
        }
        check("health", HealthResponse.self)
        check("session-201", SessionResponse.self) { "user \($0.user.id.prefix(8)) since \($0.user.since)" }
        check("session-200-already", SessionResponse.self) { "user \($0.user.id.prefix(8))" }
        for n in ["me-fresh", "me-lamp-lit", "me-after-purchase"] {
            check(n, MeResponse.self) { "lamps \($0.lamps.map { "\($0.status)/\($0.night)" }) lit \($0.litLamp?.id.prefix(8) ?? "none") balance \($0.wallet.balance) noticeDue \($0.noticeDue) aiAllowed \($0.aiAllowed) token \($0.accountToken != nil)" }
        }
        check("consent-200", ConsentResponse.self) { "granted \($0.consent.granted) current \($0.consent.current)" }
        check("profile-200", OKResponse.self)
        for n in ["restate-template-no-consent", "restate-model-probe", "restate-model-line-when", "restate-model-line-failed-check",
                  "restate-template-model-down", "restate-model-decline", "restate-model-crisis", "restate-server-crisis", "restate-server-decline"] {
            check(n, RestateResult.self) { r in
                switch r {
                case .crisis(let m): return "crisis matter? \(m != nil)"
                case .declined(let k, _): return "declined \(k)"
                case .ask(let q, let p, _): return "ask \"\(q.question)\" \(q.options.count) options plan \(p.map { "\($0.route)" } ?? "keep")"
                case .line(let l, let s, let p, _, let why): return "line(\(s)) plan \(p.map { "\($0.route)/\($0.act?.rawValue ?? "-")/\($0.occasionInDays.map(String.init) ?? "-")" } ?? "keep") reason \(why ?? "-") \"\(l.prefix(30))...\""
                }
            }
        }
        for n in ["reading-model", "reading-template-matter-used", "reading-template-model-down", "reading-server-crisis", "reading-server-decline", "reading-model-crisis"] {
            check(n, ReadingResult.self) { r in
                switch r {
                case .crisis(let m): return "crisis matter? \(m != nil)"
                case .declined(let k, _): return "declined \(k)"
                case .slots(let s): return "\(s.block) focus \(s.focus ?? "nil") line? \(s.line != nil) remedy \(s.remedy) foretold \(s.foretold) \(s.source) reason \(s.reason ?? "-")"
                }
            }
        }
        check("lamp-201", LampLitResponse.self)
        for n in ["tend-200", "tend-200-already", "tend-200-missed", "tend-200-done"] { check(n, TendResult.self) }
        for n in ["close-200", "close-200-already"] { check(n, CloseResponse.self) { "\($0.status) already \($0.already ?? false)" } }
        for n in ["iap-verify-200-added", "iap-verify-200-again"] { check(n, VerifyResponse.self) { "added \($0.added) lamps \($0.lamps) balance \($0.wallet.balance)" } }
        for n in ["gift-200-not-given", "gift-200-given-or-not"] { check(n, GiftResponse.self) { "given \($0.given) balance \($0.wallet.balance)" } }
        check("event-200", OKResponse.self)
        check("account-delete-200", OKResponse.self)
        let errors: [(String, Int)] = [("error-401-auth", 401), ("error-403-invite", 403), ("error-415-json-only", 415), ("error-413-too-large", 413),
            ("error-400-bad-json", 400), ("error-404-not-found", 404), ("error-400-input", 400), ("error-409-version", 409),
            ("error-409-lit", 409), ("error-402-lamp", 402), ("error-404-lamp", 404), ("error-409-not-yet", 409), ("error-400-purchase", 400),
            ("error-403-account", 403), ("error-409-owned", 409), ("error-503-purchases-off", 503), ("error-429-limit", 429), ("error-429-busy", 429)]
        for (n, status) in errors {
            do { let b = try dec.decode(ErrorBody.self, from: try load(n)); print("ok  ", n.padding(toLength: 34, withPad: " ", startingAt: 0), ServerError(status: status, body: b)) }
            catch { failures += 1; print("FAIL", n, error) }
        }
        // Requests: what the encoder sends.
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        let r = RestateRequest(door: .work, shadow: .above, text: "The one above me", today: DayKey("2026-12-10"))
        print("send restate", String(data: try enc.encode(r), encoding: .utf8)!)
        let rd = ReadingRequest(door: .work, shadow: .above, grade: .tight, line: "x y z", text: "x y z", object: nil, still: false, matter: nil)
        print("send reading", String(data: try enc.encode(rd), encoding: .utf8)!)
        print("send event  ", String(data: try enc.encode(FunnelEvent.plan(route: .knot, act: nil, occasion: false).request), encoding: .utf8)!)
        print("send event  ", String(data: try enc.encode(FunnelEvent.birth.request), encoding: .utf8)!)
        print("send delete ", String(data: try enc.encode(DeleteRequest()), encoding: .utf8)!)
        print("kept? stillburn.lamp.one:", EventValue.word("stillburn.lamp.one").isKept, " one:", EventValue.word("one").isKept)
        print("parse cookie:", SessionToken.parse(setCookie: "sb_session=abc_DEF-123; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000") ?? "nil",
              "| clearing:", SessionToken.parse(setCookie: "sb_session=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0") ?? "nil")
        print("daysBetween 2026-12-30 -> 2027-01-02:", DayKey.daysBetween(DayKey("2026-12-30")!, DayKey("2027-01-02")!), "| bad key 2026-02-30:", DayKey("2026-02-30") == nil)
        print(failures == 0 ? "ALL DECODED" : "\(failures) FAILURES")
        if failures > 0 { exit(1) }
    }
}
