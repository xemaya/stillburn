// Live walks (C; architecture.md 5.8): `StillburnWalk <id> --live <info.json>` runs one walk with the real HTTP client
// against the server ios/tools/serve-local.mjs started on 127.0.0.1, and `StillburnWalk --all-live --live <info.json>`
// (test.sh --live) runs the live set. Also the API an ios walk runs on (FakeServer, C). S0 stub (S0 review C4):
// main.swift (B) dispatches here before it reads a walk id, so C writes this file alone and B keeps main.swift.

import Foundation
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
        FileHandle.standardError.write(Data("StillburnWalk: live walks are not built yet (stream C, architecture.md 5.8)\n".utf8))
        return 2
    }

    /// The API a walk that is not live runs on, built from the runner's clocks (FakeServer needs the day clock for its
    /// windows and lapse, the stage clock for its delays and the 20 s timeout). S0: NullAPI for every walk. C returns
    /// FakeServer for ios walks; B's main.swift gives web walks TapeAPI instead of calling this.
    static func walkAPI(for walk: Walk, day: WalkDayClock, clock: VirtualClock, log: RequestLog?) -> StillburnAPI {
        NullAPI()
    }
}
