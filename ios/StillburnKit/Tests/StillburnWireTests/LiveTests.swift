// The real server through the real client (architecture.md 5.8; stream C's first gate). `ios/test.sh --live` starts
// ios/tools/serve-local.mjs, one per server configuration the live walks ask for, and runs `swift test --filter Live`
// with STILLBURN_LIVE naming the standard one's info file: one evening from the session to the erased account, every
// ConformanceCase, and each server started answering as its info file says. Without STILLBURN_LIVE the suite is
// skipped; with it, a missing or non-loopback info file fails. Only 127.0.0.1 is ever called.

import Foundation
import Testing
import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// serve-local.mjs's info file: `{base, invite, mint, model, freeLamps}`.
nonisolated struct LiveServer: Decodable {
    let base: URL
    let invite: String
    let mint: URL
    /// What it serves: the model, "fake" or "off", and the lamps every account starts with (nil in an older file).
    let model: String?
    let freeLamps: Int?

    /// STILLBURN_LIVE is set: the live suite runs.
    static var asked: Bool { !(ProcessInfo.processInfo.environment["STILLBURN_LIVE"] ?? "").isEmpty }

    /// The server STILLBURN_LIVE names, if its info file reads and both addresses are on the loopback.
    static var named: LiveServer? { ProcessInfo.processInfo.environment["STILLBURN_LIVE"].flatMap(read) }

    /// Every server test.sh started, by name: the lines of servers.txt beside STILLBURN_LIVE's info file (StillburnWalk
    /// --live-servers writes it), each with its `<name>.json` there, nil where that does not read. Without servers.txt,
    /// STILLBURN_LIVE's server alone.
    static var started: [(name: String, server: LiveServer?)] {
        guard let path = ProcessInfo.processInfo.environment["STILLBURN_LIVE"], !path.isEmpty else { return [] }
        let file = URL(fileURLWithPath: path)
        let folder = file.deletingLastPathComponent()
        guard let list = try? String(contentsOf: folder.appendingPathComponent("servers.txt"), encoding: .utf8) else {
            return [(file.deletingPathExtension().lastPathComponent, read(path))]
        }
        return list.split(separator: "\n").compactMap { $0.split(separator: " ").first.map(String.init) }
            .map { ($0, read(folder.appendingPathComponent($0 + ".json").path)) }
    }

    /// The info file at `path`, if it reads and both addresses are on the loopback.
    static func read(_ path: String) -> LiveServer? {
        guard let data = FileManager.default.contents(atPath: path),
              let s = try? JSONDecoder().decode(LiveServer.self, from: data),
              s.base.host == "127.0.0.1", s.mint.host == "127.0.0.1" else { return nil }
        return s
    }
}

/// serve-local.mjs through HTTPStillburnAPI, buying with transactions its mint port signs.
final class LiveBackend: Backend {
    let name = "live"
    let server: LiveServer
    let tokens: TokenStore = MemoryTokenStore()
    let log = RequestLog()
    let api: StillburnAPI

    /// On `given`, or else the server STILLBURN_LIVE names.
    init(_ given: LiveServer? = nil) throws {
        server = try #require(given ?? LiveServer.named, "STILLBURN_LIVE does not name serve-local.mjs's info file on 127.0.0.1")
        api = HTTPStillburnAPI(base: server.base, tokens: tokens, client: ClientInfo(build: "ios/live"), log: log)
    }

    /// serve-local.mjs keeps the server's day in UTC.
    var today: DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let c = cal.dateComponents([.year, .month, .day], from: Date())
        return DayKey(y: c.year ?? 1970, m: c.month ?? 1, d: c.day ?? 1)!
    }

    func newAccount() async throws {
        tokens.clear()
        _ = try await api.join(invite: server.invite)
    }

    func mint(_ product: ProductID, account: String?, id: UInt64?, bend: MintBend?) async throws -> String {
        var body = ["productId": product.rawValue]
        if let account { body["appAccountToken"] = account }
        if let id { body["transactionId"] = String(id) }
        if let bend { body["bend"] = bend.rawValue }
        var r = URLRequest(url: server.mint)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: r)
        try #require((response as? HTTPURLResponse)?.statusCode == 200, "the mint port refused: \(String(decoding: data, as: UTF8.self))")
        struct Minted: Decodable { let signedTransaction: String }
        return try JSONDecoder().decode(Minted.self, from: data).signedTransaction
    }

    /// A live server's clock is the real one.
    func travel(days: Int) -> Bool { false }
}

@Suite(.enabled(if: LiveServer.asked), .serialized)
struct LiveTests {
    /// One evening on the real server: session, me, consent, profile, restate, reading, lamp, tend, a close before the
    /// seventh night (409 `not yet`), a minted purchase, delete, and then /api/me answers 401.
    @Test func anEveningFromTheSessionToTheErasedAccount() async throws {
        let b = try LiveBackend()
        let joined = try await b.api.join(invite: b.server.invite)
        let token = try #require(b.tokens.load(), "the session's token is kept from its Set-Cookie")
        let me = try #require(try await b.api.me())
        #expect(me.user.id == joined.user.id && me.wallet.balance == 1 && me.consent == nil)
        // serve-local.mjs --model fake (test.sh) or off: the stand-in model's lines, or the prewritten ones.
        let model = me.model
        #expect(me.ai.on == model && me.ai.provider == "Example Model Co")

        let consent = try await b.api.answerNotice(ConsentRequest(version: me.ai.version, ai: true, health: true))
        #expect(consent.consent.granted && consent.consent.current)

        try await b.api.setProfile(ProfileRequest(mansion: 11, guardian: .acala))
        #expect(try await b.api.me()?.user.mansion == 11)

        let text = "The one above me takes my work into meetings as his."
        let restated = try await b.api.restate(RestateRequest(door: .work, shadow: .above, text: text, today: b.today))
        guard case .line(let line, let source, _, _, _) = restated else { Issue.record("restate: \(restated)"); return }
        if model {
            #expect(source == .model && line == FakeServer.modelRestateLine, "after consent, the stand-in model's line")
        } else {
            #expect(source == .template && !line.isEmpty)
        }

        let read = try await b.api.reading(ReadingRequest(door: .work, shadow: .above, grade: .tight, line: line, text: text,
                                                          object: nil, still: false, matter: nil))
        guard case .slots(let slots) = read else { Issue.record("reading: \(read)"); return }
        if model {
            #expect(slots.source == .model && slots.line == FakeServer.modelReadingLine && slots.focus == FakeServer.modelFocus)
        } else {
            #expect(slots.source == .template && slots.line == nil)
        }

        let lit = try await b.api.lightLamp(b.lamp(b.today))
        #expect(lit.night == 1)
        #expect(try await b.api.tend(TendRequest(id: lit.id, day: b.today.plus(1))) == .tended(night: 2, missed: false))
        let early = await failure { _ = try await b.api.close(CloseRequest(id: lit.id, outcome: .tied, day: b.today.plus(1))) }
        #expect(early == .server(.notYet))

        let bought = try await b.api.verifyPurchase(b.mint(.three, account: b.account()))
        #expect(bought.added && bought.lamps == 3 && bought.wallet.balance == 3)

        try await b.api.deleteAccount()
        #expect(try await b.api.me() == nil)
        #expect(b.log.entries.last.map { "\($0.method) \($0.path) \($0.status)" } == "GET /api/me 401")
        #expect(!b.log.entries.contains { ($0.body ?? "").contains(token) }, "the token never reaches the request log")
        #expect(b.log.entries.allSatisfy { !$0.headerNames.contains("origin") && !$0.headerNames.contains("cookie") })
    }

    /// test.sh --live starts a serve-local for each server configuration the live walks ask for, and each says in its
    /// info file what it serves. Each answers so: the stand-in model or none, and the lamps a new account starts with;
    /// with none (F14's server), the first lamp is refused (402) until one is bought.
    @Test func everyServerStartedAnswersAsItsInfoFileSays() async throws {
        let started = LiveServer.started
        #expect(!started.isEmpty)
        for (name, server) in started {
            let s = try #require(server, "\(name): its info file does not read, or is not on 127.0.0.1")
            let model = try #require(s.model, "\(name): its info file does not say what it serves")
            let free = try #require(s.freeLamps, "\(name): its info file does not say what it serves")
            let b = try LiveBackend(s)
            _ = try await b.api.join(invite: s.invite)
            let me = try #require(try await b.api.me())
            #expect(me.model == (model == "fake") && me.ai.on == me.model, "\(name): the model")
            #expect(me.wallet.free == free && me.wallet.balance == free, "\(name): the lamps an account starts with")
            try await b.api.setProfile(ProfileRequest(mansion: 11, guardian: .acala))
            if free == 0 {
                let refused = await failure { _ = try await b.api.lightLamp(b.lamp(b.today)) }
                #expect(refused == .server(.needsLamp), "\(name): no lamp to light")
                let bought = try await b.api.verifyPurchase(b.mint(.one, account: b.account()))
                #expect(bought.added && bought.wallet.balance == 1, "\(name): one bought")
            }
            #expect(try await b.api.lightLamp(b.lamp(b.today)).night == 1, "\(name)")
            #expect(try await b.api.me()?.wallet.balance == max(free, 1) - 1, "\(name): one lit")
            try await b.api.deleteAccount()
        }
    }

    @Test(arguments: ConformanceCase.allCases)
    func conformanceLive(_ c: ConformanceCase) async throws {
        try await c.run(try LiveBackend())
    }
}
