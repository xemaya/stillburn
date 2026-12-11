// Live walks (C; architecture.md 5.8): `StillburnWalk <id> --live <info.json>` runs one walk with the real HTTP client
// against the server ios/tools/serve-local.mjs started on 127.0.0.1, and `StillburnWalk --all-live --live <info.json>`
// (test.sh --live) runs the live set; a walk of the set runs once it writes its golden offline (WalkWorld). main.swift
// (B) dispatches here before it reads a walk id (S0 review C4), so C writes this file alone.

import Foundation
import StillburnRules
import StillburnWire
import StillburnFlow
import StillburnTestSupport

enum LiveWalks {
    /// The walks `--all-live` runs (5.8): F02, F07, F14 (with a minted transaction), N02 (within the two-day windows),
    /// P01.
    static let all = ["F02", "F07", "F14", "N02", "P01"]

    /// Runs the live walks when `args` asks for them (`--live <info.json>`, with a walk id or `--all-live`) and returns
    /// the exit code; nil when `args` asks for no live walk.
    static func main(_ args: [String]) async -> Int32? {
        guard args.contains("--live") || args.contains("--all-live") else { return nil }
        guard let i = args.firstIndex(of: "--live"), i + 1 < args.count else {
            say("usage: StillburnWalk <id> --live <info.json> | StillburnWalk --all-live --live <info.json>")
            return 2
        }
        let info: LiveInfo
        do { info = try LiveInfo.read(URL(fileURLWithPath: args[i + 1])) } catch {
            say("StillburnWalk: cannot read the live server's info: \(error)")
            return 2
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
            // Until the scripts a walk needs are ported, a live run has nothing to compare, and the walk tests already
            // say what is missing (lead, at the merge of B's oracle ahead of B's scripts).
            guard await WalkWorld.matchesGolden(walk) else {
                say("StillburnWalk: \(id) skipped live: does not write its golden offline yet (StillburnWalk \(id) --diff)")
                continue
            }
            ran += 1
            let ok = await runLive(walk, info: info)
            if !ok { failed += 1 }
        }
        say("StillburnWalk: live walks: \(ran) run, \(failed) failed, \(ids.count - ran) skipped")
        return failed == 0 ? 0 : 1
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
        let mine = LiveTranscript.comparable(result.transcript.render(), invite: info.invite)
        let golden: String
        do { golden = LiveTranscript.comparable(try walk.golden(), invite: info.invite) } catch {
            say("StillburnWalk: \(walk.id) live: no golden: \(error)")
            return false
        }
        if mine == golden {
            say("StillburnWalk: \(walk.id) live matches its golden (\(result.outcome))")
            return true
        }
        let a = golden.split(separator: "\n", omittingEmptySubsequences: false)
        let b = mine.split(separator: "\n", omittingEmptySubsequences: false)
        let k = (0..<max(a.count, b.count)).first { $0 >= a.count || $0 >= b.count || a[$0] != b[$0] } ?? 0
        say("StillburnWalk: \(walk.id) live differs at line \(k + 1):\n- \(k < a.count ? String(a[k]) : "")\n+ \(k < b.count ? String(b[k]) : "")")
        return false
    }

    static func say(_ s: String) {
        FileHandle.standardError.write(Data((s + "\n").utf8))
    }
}

/// serve-local.mjs's info.json: `{base, invite, mint}`, local values only.
struct LiveInfo: Decodable {
    let base: URL
    let invite: String
    let mint: URL

    static func read(_ url: URL) throws -> LiveInfo {
        let info = try JSONDecoder().decode(LiveInfo.self, from: Data(contentsOf: url))
        guard info.base.host == "127.0.0.1", info.mint.host == "127.0.0.1" else { throw NotLoopback() }
        return info
    }

    struct NotLoopback: Error, CustomStringConvertible { var description: String { "the live server must be on 127.0.0.1" } }
}

/// What a live transcript is compared on (5.8): the lines as they are, except the bodies of `api` lines whose answer
/// the model writes (restate, reading), the invitation the live server made, and ids the server chose.
enum LiveTranscript {
    static func comparable(_ transcript: String, invite: String) -> String {
        transcript.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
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
        }.joined(separator: "\n")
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
