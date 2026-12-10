// A native-style client against the running server: ephemeral session, no cookie store, Bearer token
// taken from Set-Cookie once. Exercises the routes in the order the app would.
import Foundation

@main
struct LiveClient {
    static func main() async throws {
        let info = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
        let base = URL(string: "http://localhost:\(info["port"] as! Int)")!
        let invite = info["invite"] as! String
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: config)
        var token: String?
        let enc = JSONEncoder(), dec = JSONDecoder()

        func send<Body: Encodable>(_ method: String, _ path: String, _ body: Body?, contentType: Bool = true) async throws -> (Int, Data, HTTPURLResponse) {
            var req = URLRequest(url: base.appendingPathComponent(path))
            req.httpMethod = method
            if let body { req.httpBody = try enc.encode(body); if contentType { req.setValue("application/json", forHTTPHeaderField: "Content-Type") } }
            if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            let (data, resp) = try await session.data(for: req)
            let http = resp as! HTTPURLResponse
            return (http.statusCode, data, http)
        }
        struct Empty: Encodable {}
        func line(_ label: String, _ status: Int, _ data: Data) { print(label.padding(toLength: 30, withPad: " ", startingAt: 0), status, String(data: data, encoding: .utf8)!.prefix(140)) }

        var (st, data, http) = try await send("POST", "api/session", SessionRequest(invite: invite.lowercased()))
        line("session", st, data)
        print("Set-Cookie seen by URLSession (cookies off):", http.value(forHTTPHeaderField: "Set-Cookie")?.replacingOccurrences(of: #"sb_session=[^;]+"#, with: "sb_session=<token>", options: .regularExpression) ?? "nil")
        token = SessionToken.from(http)
        print("token parsed:", token != nil, "length", token?.count ?? 0)
        (st, data, _) = try await send("GET", "api/me", Optional<Empty>.none)
        let me = try dec.decode(MeResponse.self, from: data)
        print("me:", st, "balance", me.wallet.balance, "noticeDue", me.noticeDue, "aiAllowed", me.aiAllowed, "token uuid", me.accountToken != nil)
        (st, data, _) = try await send("POST", "api/profile", ProfileRequest(mansion: 17, guardian: .acala), contentType: false)
        line("profile without content-type", st, data)
        (st, data, _) = try await send("POST", "api/profile", ProfileRequest(mansion: 17, guardian: .acala))
        line("profile", st, data)
        // The model is off on this server: the phone would not send her words. Sent here only to see the shape.
        let today = DayKey("\(ISO8601DateFormatter.string(from: Date().addingTimeInterval(-4 * 3600), timeZone: .current, formatOptions: [.withFullDate]))")!
        (st, data, _) = try await send("POST", "api/restate", RestateRequest(door: .work, shadow: .above, text: "The one above me takes my work.", today: today))
        let r = try dec.decode(RestateResult.self, from: data)
        print("restate:", st, r)
        guard case .line(let confirmed, _, _, let matter, _) = r else { return }
        (st, data, _) = try await send("POST", "api/reading", ReadingRequest(door: .work, shadow: .above, grade: .tight, line: confirmed, text: "The one above me takes my work.", object: .key, still: false, matter: matter))
        print("reading:", st, try dec.decode(ReadingResult.self, from: data))
        (st, data, _) = try await send("POST", "api/lamp", LampRequest(sealedDay: today, door: .work, shadow: .above, block: .hiddenHand, remedy: .seal, lot: 46, grade: .tight, loosenNight: 5, matter: matter))
        let lamp = try dec.decode(LampLitResponse.self, from: data)
        print("lamp:", st, lamp)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        func plus(_ n: Int) -> DayKey { let d = cal.date(byAdding: .day, value: n, to: cal.date(from: DateComponents(year: today.y, month: today.m, day: today.d))!)!; let c = cal.dateComponents([.year, .month, .day], from: d); return DayKey(y: c.year!, m: c.month!, d: c.day!)! }
        (st, data, _) = try await send("POST", "api/lamp/tend", TendRequest(id: lamp.id, day: plus(1)))
        print("tend +1:", st, try dec.decode(TendResult.self, from: data))
        (st, data, _) = try await send("POST", "api/lamp/close", CloseRequest(id: lamp.id, outcome: .tied, day: plus(1)))
        print("close early:", st, ServerError(status: st, body: try? dec.decode(ErrorBody.self, from: data)))
        (st, data, _) = try await send("POST", "api/lamp/gift", Empty())
        print("gift:", st, try dec.decode(GiftResponse.self, from: data).given)
        (st, data, _) = try await send("POST", "api/event", FunnelEvent.door(.work, hit: true).request)
        line("event", st, data)
        (st, data, http) = try await send("POST", "api/account/delete", DeleteRequest())
        line("delete", st, data)
        print("delete Set-Cookie:", http.value(forHTTPHeaderField: "Set-Cookie") ?? "nil", "-> token from it:", SessionToken.from(http) ?? "nil")
        (st, data, _) = try await send("GET", "api/me", Optional<Empty>.none)
        print("me after delete:", st, ServerError(status: st, body: try? dec.decode(ErrorBody.self, from: data)))
    }
}
