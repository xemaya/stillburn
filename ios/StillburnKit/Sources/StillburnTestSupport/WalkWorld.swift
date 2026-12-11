// The world a walk runs in offline (lead; D's lead request 7): its API, its App Store and the invitation it is launched
// with. `StillburnWalk <id>` (B's main.swift), the live walks' check (C's Live.swift) and the Desk (D) all build their
// runner here, so a walk replays the same way everywhere:
//   - a web walk on its tape (TapeAPI, B), with the tape's `<invite>`;
//   - an ios walk on FakeServer (C) with the walk's server config and faults, and FakeServer's own invitation;
//   - any other walk on NullAPI.
// The App Store is FakePurchases with the walk's `buy` answers. Lead-owned.

import Foundation
import StillburnWire
import StillburnFlow

public enum WalkWorld {
    /// The API a walk runs on, built from the runner's clocks: FakeServer needs the day clock for its windows and
    /// lapse, and the stage clock for its delays and the 20 s timeout.
    /// `tokens`: the runner's own store, so FakeServer reads the token the app keeps, as HTTPStillburnAPI does.
    /// Erase everything's `tokens.clear()` and the `.open` bootstrap then see the same token (C's handover).
    /// A web walk with no tape yet runs on NullAPI, and the requests it misses show in its diff.
    public static func api(for walk: Walk, day: WalkDayClock, clock: VirtualClock, tokens: TokenStore,
                           log: RequestLog?) -> StillburnAPI {
        switch walk.oracle {
        case "ios":
            return FakeServer(walk.server, day: day, clock: clock, tokens: tokens, faults: walk.faults ?? [], log: log)
        case "web":
            guard let tape = try? Tape.load(walk.id) else { return NullAPI() }
            return TapeAPI(tape: tape, log: log ?? RequestLog(), clock: clock)
        default:
            return NullAPI()
        }
    }

    /// The App Store a walk buys from: its `buy` answers in order, and its server's offers and canPay (walks P06, P07).
    public static func purchases(for walk: Walk) -> Purchases {
        FakePurchases(script: walk.buys, offers: walk.server.offers, canPay: walk.server.canPay ?? true)
    }

    /// The invitation an invite walk is launched with (FlowFlags.invite, the web's `?i=<code>`).
    /// FakeServer seats only its own code; nil leaves WalkRunner's default, the tape's `<invite>`, which TapeAPI
    /// matches. A live walk passes the live server's invitation to WalkRunner itself.
    public static func invite(for walk: Walk) -> String? {
        walk.oracle == "ios" && walk.server.session == "invite" ? FakeServer.inviteCode : nil
    }

    /// A runner for the walk in its world, on a fresh phone and one token store shared by the app and the API.
    /// `log`: the request log whose entries become the transcript's `api` lines.
    public static func runner(for walk: Walk, log: RequestLog = RequestLog()) -> WalkRunner {
        let tokens = MemoryTokenStore()
        return WalkRunner(walk: walk,
                          makeAPI: { day, clock in api(for: walk, day: day, clock: clock, tokens: tokens, log: log) },
                          phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(),
                          purchases: purchases(for: walk), tokens: tokens, requestLog: log, invite: invite(for: walk))
    }

    /// Whether the walk, run here, writes its golden as WalkTests read it: through the deviations it shows (GoldenRules),
    /// so `StillburnWalk <id> --diff` finds no difference. The live walks run only the walks that do: until the scripts a
    /// walk needs are ported, a live run has nothing to compare, and the walk tests already say what is missing.
    public static func matchesGolden(_ walk: Walk) async -> Bool {
        guard let golden = try? walk.golden() else { return false }
        let mine = await runner(for: walk).run().transcript.render()
        return GoldenRules.read(golden: golden, mine: mine, oracle: walk.oracle).matches
    }
}
