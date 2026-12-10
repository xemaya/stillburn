// Live walks (C; architecture.md 5.8): `StillburnWalk <id> --live <info.json>` runs one walk with the real HTTP client
// against the server ios/tools/serve-local.mjs started on 127.0.0.1, and `StillburnWalk --all-live --live <info.json>`
// (test.sh --live) runs the live set. Also the API and the App Store an ios walk runs on (FakeServer and FakePurchases,
// C). main.swift (B) dispatches here before it reads a walk id (S0 review C4), so C writes this file alone.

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
            ran += 1
            let ok = await runLive(walk, info: info)
            if !ok { failed += 1 }
        }
        say("StillburnWalk: live walks: \(ran) run, \(failed) failed, \(ids.count - ran) skipped")
        return failed == 0 ? 0 : 1
    }

    /// The API a walk that is not live runs on, built from the runner's clocks (FakeServer needs the day clock for its
    /// windows and lapse, the stage clock for its delays and the 20 s timeout). An ios walk gets FakeServer with the
    /// walk's server config and faults; any other walk NullAPI (B's main.swift gives web walks TapeAPI instead).
    /// FakeServer reads the session token from its own store here; pass the runner's with the overload below.
    static func walkAPI(for walk: Walk, day: WalkDayClock, clock: VirtualClock, log: RequestLog?) -> StillburnAPI {
        walkAPI(for: walk, day: day, clock: clock, tokens: MemoryTokenStore(), log: log)
    }

    /// The same, with the token store the runner's Services hold, so FakeServer reads the token the app keeps (as
    /// HTTPStillburnAPI does): Erase everything's `tokens.clear()` and the `.open` bootstrap then see the same token.
    static func walkAPI(for walk: Walk, day: WalkDayClock, clock: VirtualClock, tokens: TokenStore, log: RequestLog?) -> StillburnAPI {
        guard walk.oracle == "ios" else { return NullAPI() }
        return FakeServer(walk.server, day: day, clock: clock, tokens: tokens, faults: walk.faults ?? [], log: log)
    }

    /// The App Store an ios walk buys from: its `buy` answers in order, its server's offers and canPay (walks P06, P07).
    static func walkPurchases(for walk: Walk) -> Purchases {
        FakePurchases(script: walk.buys, offers: walk.server.offers, canPay: walk.server.canPay ?? true)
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
        let runner = WalkRunner(walk: live, api: api, phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                                purchases: purchases, tokens: tokens, requestLog: log)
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
