// Live walks (C; architecture.md 5.8): `StillburnWalk <id> --live <info.json | dir>` runs one walk with the real HTTP
// client against a server ios/tools/serve-local.mjs started on 127.0.0.1, and `StillburnWalk --all-live --live <dir>`
// (test.sh --live) runs the live set; a walk of the set runs once it writes its golden offline (WalkWorld). Each walk
// runs on a server with the configuration its `server` asks for (LiveServerConfig): `--live-servers <file> [ids...]`
// lists them for test.sh, which starts one serve-local per configuration with its info file in <dir>; given one info
// file instead, every walk runs on that server, and one that asks for another configuration fails. main.swift (B)
// dispatches here before it reads a walk id (S0 review C4), so C writes this file alone.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow
import StillburnTestSupport

enum LiveWalks {
    /// The live set (5.8): F02, F07, F14 (with a minted transaction), N02 (within the two-day windows), P01.
    static let set = ["F02", "F07", "F14", "N02", "P01"]

    /// The walks `--all-live` runs, and `--live-servers` starts servers for: the live set, or the walks
    /// STILLBURN_LIVE_WALKS names (ids, space-separated), to try others live through test.sh
    /// (`STILLBURN_LIVE_WALKS="F16 N02" sh ios/test.sh --live`).
    static var all: [String] {
        let named = (ProcessInfo.processInfo.environment["STILLBURN_LIVE_WALKS"] ?? "").split(separator: " ").map(String.init)
        return named.isEmpty ? set : named
    }

    /// Runs the live walks when `args` asks for them (`--live <info.json | dir>`, with a walk id or `--all-live`), or
    /// lists their servers (`--live-servers <file> [ids...]`), and returns the exit code; nil when `args` asks for
    /// neither.
    static func main(_ args: [String]) async -> Int32? {
        if let k = args.firstIndex(of: "--live-servers") { return servers(args, at: k) }
        guard args.contains("--live") || args.contains("--all-live") else { return nil }
        guard let i = args.firstIndex(of: "--live"), i + 1 < args.count else {
            say("usage: StillburnWalk <id> --live <info.json | dir> | StillburnWalk --all-live --live <info.json | dir>")
            return 2
        }
        let place = LivePlace(URL(fileURLWithPath: args[i + 1]))
        if case .file(let file) = place {
            do { _ = try LiveInfo.read(file) } catch {
                say("StillburnWalk: cannot read the live server's info: \(error)")
                return 2
            }
        }
        let ids: [String]
        if args.contains("--all-live") {
            ids = all
        } else if let id = args.enumerated().first(where: { !$0.element.hasPrefix("--") && $0.offset != i + 1 })?.element {
            ids = [id]
        } else {
            say("usage: StillburnWalk <id> --live <info.json>")
            return 2
        }
        var failed = 0, ran = 0
        for id in ids {
            let walk: Walk
            do { walk = try Walk.load(id) } catch {
                // Before stream B lands its walks, the live set has nothing to run: said, not failed.
                say("StillburnWalk: \(id) skipped live: no walk file yet")
                continue
            }
            let config: LiveServerConfig
            switch LiveServerConfig.of(walk) {
            case .success(let c): config = c
            case .failure(let why):
                say("StillburnWalk: \(id) skipped live: serve-local serves no server with \(why)")
                continue
            }
            // Its server first: one missing, or serving another configuration, is the setup's fault, said even for a
            // walk that would be skipped.
            let info: LiveInfo
            do { info = try place.info(for: config) } catch {
                say("StillburnWalk: \(id) live: \(error)")
                ran += 1
                failed += 1
                continue
            }
            // Until the scripts a walk needs are ported, a live run has nothing to compare, and the walk tests already
            // say what is missing (lead, at the merge of B's oracle ahead of B's scripts).
            guard await WalkWorld.matchesGolden(walk) else {
                say("StillburnWalk: \(id) skipped live on \(config.name): does not write its golden offline yet (StillburnWalk \(id) --diff)")
                continue
            }
            ran += 1
            say("StillburnWalk: \(id) live on \(config.name)")
            let ok = await runLive(walk, info: info)
            if !ok { failed += 1 }
        }
        say("StillburnWalk: live walks: \(ran) run, \(failed) failed, \(ids.count - ran) skipped")
        return failed == 0 ? 0 : 1
    }

    /// `--live-servers <file> [ids...]`: the servers the live set (or the walks named) asks for, written to <file> a
    /// line each, its name and then serve-local's arguments for it
    /// (`fake-1-20261211T023000Z --model fake --free-lamps 1 --at 2026-12-11T02:30:00Z`). The standard
    /// one comes first whether or not a walk asks for it: the Live tests run on it (test.sh). A walk without a file
    /// yet, or one serve-local cannot serve, asks for none.
    static func servers(_ args: [String], at k: Int) -> Int32 {
        guard k + 1 < args.count, !args[k + 1].hasPrefix("--") else {
            say("usage: StillburnWalk --live-servers <file> [ids...]")
            return 2
        }
        let named = args.indices.filter { !args[$0].hasPrefix("--") && $0 != k + 1 }.map { args[$0] }
        var configs = [LiveServerConfig.standard]
        var askedBy: [LiveServerConfig: [String]] = [:]
        for id in named.isEmpty ? all : named {
            guard let walk = try? Walk.load(id), case .success(let c) = LiveServerConfig.of(walk) else { continue }
            if !configs.contains(c) { configs.append(c) }
            askedBy[c, default: []].append(id)
        }
        let lines = configs.map { ([$0.name] + $0.arguments).joined(separator: " ") + "\n" }.joined()
        do { try Data(lines.utf8).write(to: URL(fileURLWithPath: args[k + 1]), options: .atomic) } catch {
            say("StillburnWalk: cannot write the live servers: \(error)")
            return 2
        }
        say("StillburnWalk: live servers: " + configs.map { c in
            let by = (c == .standard ? ["the Live tests"] : []) + (askedBy[c] ?? [])
            return "\(c.name) (\(by.joined(separator: ", ")))"
        }.joined(separator: "; "))
        return 0
    }

    // MARK: Live

    /// One walk on the real server: the HTTP client, the minting App Store, a fresh phone. The transcript is compared
    /// with the golden, leaving out `api` bodies the model changes (5.8).
    private static func runLive(_ walk: Walk, info: LiveInfo) async -> Bool {
        let tokens = MemoryTokenStore()
        let log = RequestLog()
        let api = HTTPStillburnAPI(base: info.base, tokens: tokens, client: ClientInfo(build: "ios/live"), log: log)
        let purchases = MintedPurchases(script: walk.buys, mint: info.mint)
        // The live server has its own invitation: the walk's gate answer is given it instead of FakeServer's code.
        var live = walk
        live.server.session = "invite"
        live.launches = walk.launches.map { l in
            var l = l
            l.answers = l.answers.map { a in
                if case .text(let t) = a, let t, FakeServer.normalizeInvite(t) == FakeServer.inviteCode { return .text(info.invite) }
                return a
            }
            return l
        }
        // The app is launched with the live server's invitation too (the web's `?i=<code>`).
        let runner = WalkRunner(walk: live, api: api, phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                                purchases: purchases, tokens: tokens, requestLog: log, invite: info.invite)
        let result = await runner.run()
        let golden: String
        do { golden = try walk.golden() } catch {
            say("StillburnWalk: \(walk.id) live: no golden: \(error)")
            return false
        }
        // What the model and the server choose is set aside on both sides (LiveTranscript), then the two are read through
        // the deviations the walk shows, as offline (GoldenRules: pending-lamp, storekit-shop).
        let read = GoldenRules.read(golden: LiveTranscript.comparable(golden, invite: info.invite),
                                    mine: LiveTranscript.comparable(result.transcript.render(), invite: info.invite),
                                    oracle: walk.oracle)
        let rules = read.applied.isEmpty ? "" : "; read through " + read.applied.joined(separator: ", ")
        if read.matches {
            say("StillburnWalk: \(walk.id) live matches its golden (\(result.outcome)\(rules))")
            return true
        }
        let a = read.golden, b = read.mine
        let k = (0..<max(a.count, b.count)).first { $0 >= a.count || $0 >= b.count || a[$0] != b[$0] } ?? 0
        say("StillburnWalk: \(walk.id) live differs at line \(k + 1):\n- \(k < a.count ? String(a[k]) : "")\n+ \(k < b.count ? String(b[k]) : "")")
        return false
    }

    static func say(_ s: String) {
        FileHandle.standardError.write(Data((s + "\n").utf8))
    }
}

/// What a walk asks of serve-local.mjs: the model, the stand-in or none (on when `ai` is, FakeServer's rule), what
/// every account starts with (`freeLamps`), and the walk's start, where the server's clock starts (`at`). The phone
/// keeps the walk's time, so a server on today's would refuse its days once today is more than two days past them
/// (a lamp's sealedDay). Walks that ask for the same share a server. The rest of the walk's server must be what every
/// serve-local serves: purchases checked, the stand-in provider, today's notice, no seeded state, and an App Store that
/// offers both packs and can pay (MintedPurchases).
struct LiveServerConfig: Hashable {
    let model: String
    let freeLamps: Int
    /// The UTC instant the server's clock starts at (`2026-12-11T02:30:00Z`); nil: the real clock.
    var at: String? = nil

    /// serve-local.mjs's defaults: the stand-in model, the server's own one free lamp, and the real clock. The Live
    /// tests run on it.
    static let standard = LiveServerConfig(model: "fake", freeLamps: 1)

    /// Its name, and its info file's in test.sh's folder: `<model>-<free lamps>`, then the start without separators
    /// when it has one, as `fake-1` or `fake-1-20261211T023000Z`.
    var name: String {
        let base = "\(model)-\(freeLamps)"
        guard let at else { return base }
        return base + "-" + at.filter { $0 != "-" && $0 != ":" }
    }

    /// serve-local.mjs's arguments for it.
    var arguments: [String] { ["--model", model, "--free-lamps", String(freeLamps)] + (at.map { ["--at", $0] } ?? []) }

    /// A walk's server, on the walk's clock.
    static func of(_ walk: Walk) -> Result<LiveServerConfig, Unservable> {
        guard let start = try? walk.startDate else { return .failure(Unservable("the start \(walk.start)")) }
        let f = ISO8601DateFormatter()
        f.timeZone = TimeZone(identifier: "UTC")
        f.formatOptions = [.withInternetDateTime]
        return of(walk.server).map { c in
            var c = c
            c.at = f.string(from: start)
            return c
        }
    }

    static func of(_ s: FakeServerConfig) -> Result<LiveServerConfig, Unservable> {
        if !s.purchases { return .failure(Unservable("purchases off")) }
        if let p = s.provider, p != "Example Model Co" { return .failure(Unservable("the provider \(p)")) }
        if let v = s.noticeVersion { return .failure(Unservable("the notice \(v)")) }
        if let seed = s.seed { return .failure(Unservable("the seeded state \(seed)")) }
        if let o = s.offers, o != "ok" { return .failure(Unservable("offers \(o)")) }
        if s.canPay == false { return .failure(Unservable("a phone that cannot pay")) }
        guard (0...99).contains(s.freeLamps) else { return .failure(Unservable("\(s.freeLamps) free lamps")) }
        return .success(LiveServerConfig(model: s.ai ? "fake" : "off", freeLamps: s.freeLamps))
    }

    struct Unservable: Error, CustomStringConvertible {
        let description: String
        init(_ d: String) { description = d }
    }
}

/// Where a live walk finds its server: one info file for every walk (`--live <info.json>`), or test.sh's folder with
/// one per configuration, `<name>.json` (`--live <dir>`).
enum LivePlace {
    case file(URL)
    case folder(URL)

    init(_ url: URL) {
        var folder: ObjCBool = false
        self = FileManager.default.fileExists(atPath: url.path, isDirectory: &folder) && folder.boolValue ? .folder(url) : .file(url)
    }

    /// The server for a walk that asks for `c`.
    func info(for c: LiveServerConfig) throws -> LiveInfo {
        switch self {
        case .file(let f): return try LiveInfo.read(f, serving: c)
        case .folder(let d):
            let f = d.appendingPathComponent(c.name + ".json")
            guard FileManager.default.fileExists(atPath: f.path) else { throw LiveInfo.Wrong("no server \(c.name) is up in \(d.path)") }
            return try LiveInfo.read(f, serving: c)
        }
    }
}

/// serve-local.mjs's info.json: `{base, invite, mint, model, freeLamps, at}`, local values only.
struct LiveInfo: Decodable {
    let base: URL
    let invite: String
    let mint: URL
    /// What it serves (written since serve-local.mjs took --free-lamps; nil in an older info file).
    let model: String?
    let freeLamps: Int?
    /// Where its clock started (written since serve-local.mjs took --at; nil: the real clock, or an older info file).
    let at: String?

    static func read(_ url: URL) throws -> LiveInfo {
        let info = try JSONDecoder().decode(LiveInfo.self, from: Data(contentsOf: url))
        guard info.base.host == "127.0.0.1", info.mint.host == "127.0.0.1" else { throw NotLoopback() }
        return info
    }

    /// The info file, if the server it names serves `c`, as far as the file says.
    static func read(_ url: URL, serving c: LiveServerConfig) throws -> LiveInfo {
        let info = try read(url)
        if let m = info.model, let n = info.freeLamps, LiveServerConfig(model: m, freeLamps: n, at: info.at) != c {
            throw Wrong("the walk asks for serve-local \(c.arguments.joined(separator: " ")); \(url.lastPathComponent) serves "
                        + LiveServerConfig(model: m, freeLamps: n, at: info.at).arguments.joined(separator: " "))
        }
        return info
    }

    struct NotLoopback: Error, CustomStringConvertible { var description: String { "the live server must be on 127.0.0.1" } }

    struct Wrong: Error, CustomStringConvertible {
        let description: String
        init(_ d: String) { description = d }
    }
}

/// What a live transcript is compared on (5.8): the lines as they are, except the bodies of `api` lines whose answer
/// the model writes (restate, reading), the invitation the live server made, ids the server chose, and the order of
/// the answers to events sent at one moment.
enum LiveTranscript {
    static func comparable(_ transcript: String, invite: String) -> String {
        let lines = transcript.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            var s = String(line).replacingOccurrences(of: invite, with: "<invite>")
                .replacingOccurrences(of: FakeServer.inviteCode, with: "<invite>")
            if s.contains("api POST /api/restate") || s.contains("api POST /api/reading") {
                if let arrow = s.range(of: " -> ", options: .backwards), let start = s.range(of: "/api/") {
                    let path = s[start.lowerBound...].prefix { $0 != " " }
                    s = String(s[..<start.lowerBound]) + path + " <body>" + s[arrow.lowerBound...]
                }
            }
            return s.replacingOccurrences(of: #"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"#, with: "<id>",
                                          options: .regularExpression)
        }
        return eventsInAnyOrder(lines).joined(separator: "\n")
    }

    /// Each run of adjacent `api` lines written at one time, with its events moved after its other calls and sorted.
    /// Every event is sent in a task of its own (Flow.event) and never says whether it arrived, so a real server may
    /// answer it before or after anything else sent at that moment: F07's tell and crisis, or the main screen's `ask`
    /// and the asking's own read of /api/me (lampsLeft). The other calls are awaited one after another, so their order
    /// holds. The oracle sends one request at a time and FakeServer answers in the order asked; the time stands still
    /// while they are in flight, so their lines share it.
    static func eventsInAnyOrder(_ lines: [String]) -> [String] {
        var out: [String] = [], calls: [String] = [], events: [String] = []
        var at: Substring = ""
        func flush() {
            out += calls + events.sorted()
            calls = []
            events = []
        }
        for line in lines {
            let time = line.drop { $0 == " " }.prefix { $0 != " " }
            let api = line.contains("  api ")
            if !api || time != at { flush() }
            if api {
                if line.contains("  api POST /api/event ") { events.append(line) } else { calls.append(line) }
                at = time
            } else {
                out.append(line)
                at = ""
            }
        }
        flush()
        return out
    }
}

/// The App Store of a live walk: each scripted purchase is signed by serve-local's stand-in App Store (POST /mint), for
/// the account the flow buys for, so the real server can count it.
final class MintedPurchases: Purchases {
    private var script: [WalkAnswer.Buy]
    private let mintURL: URL
    private var open: [SignedPurchase] = []
    private var listeners: [AsyncStream<SignedPurchase>.Continuation] = []
    private var waiting: [SignedPurchase] = []

    init(script: [WalkAnswer.Buy], mint: URL) {
        self.script = script
        mintURL = mint
    }

    var canMakePayments: Bool { true }

    func offers() async throws -> [PackOffer] {
        [PackOffer(product: .one, title: "One lamp", line: "One matter, seven nights", displayPrice: "$2.99"),
         PackOffer(product: .three, title: "Three lamps", line: "The next three matters", displayPrice: "$6.99")]
    }

    func buy(_ id: ProductID, account: UUID) async throws -> BuyOutcome {
        guard !script.isEmpty else { return .failed("no buy left in the walk's script") }
        let step = script.removeFirst()
        switch step.outcome {
        case .purchased, .pending:
            let p = try await mint(id, account: account.uuidString.lowercased())
            if step.outcome == .pending {
                waiting.append(p)
                return .pending
            }
            open.append(p)
            return .purchased(p)
        case .cancelled: return .cancelled
        case .failed: return .failed("the App Store refused")
        }
    }

    func unfinished() async -> [SignedPurchase] { open }

    func updates() -> AsyncStream<SignedPurchase> {
        let (stream, c) = AsyncStream<SignedPurchase>.makeStream()
        listeners.append(c)
        return stream
    }

    func finish(_ transactionID: UInt64) async {
        open.removeAll { $0.transactionID == transactionID }
    }

    private struct Minted: Decodable { let signedTransaction: String; let transactionId: String }

    private func mint(_ product: ProductID, account: String) async throws -> SignedPurchase {
        var r = URLRequest(url: mintURL)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = WireCodec.encode(["productId": product.rawValue, "appAccountToken": account])
        let (data, _) = try await URLSession(configuration: .ephemeral).data(for: r)
        let m = try JSONDecoder().decode(Minted.self, from: data)
        return SignedPurchase(jws: m.signedTransaction, transactionID: UInt64(m.transactionId) ?? 0, product: product)
    }
}
