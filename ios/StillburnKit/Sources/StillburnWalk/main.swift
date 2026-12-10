// `swift run StillburnWalk <id> [--diff] [--structure]` (B; architecture.md 8.2): the Swift transcript of a walk,
// or its diff with the golden. S0 wrote this first version: walks run on LiveWalks.walkAPI (NullAPI until C adds
// FakeServer for ios walks); B adds TapeAPI for web walks. `--live` and `--all-live` go to Live.swift (C) before a
// walk id is read (S0 review C4).

import Foundation
import StillburnWire
import StillburnFlow
import StillburnTestSupport

func fail(_ message: String, code: Int32 = 2) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

let args = Array(CommandLine.arguments.dropFirst())
if let code = await LiveWalks.main(args) { exit(code) }
guard let id = args.first(where: { !$0.hasPrefix("--") }) else {
    fail("usage: StillburnWalk <id> [--diff] [--structure]")
}
let walk: Walk
do { walk = try Walk.load(id) } catch { fail("StillburnWalk: cannot read walk \(id): \(error)") }

let log = RequestLog()
let runner = WalkRunner(walk: walk, makeAPI: { day, clock in LiveWalks.walkAPI(for: walk, day: day, clock: clock, log: log) },
                        phone: MemoryPhoneStore(walk.initialPhone), outbox: MemoryOutboxStore(), purchases: NoPurchases(),
                        tokens: MemoryTokenStore(), requestLog: log)
let result = await runner.run()
let structure = args.contains("--structure")
let mine = structure ? result.transcript.structure() : result.transcript.render()

if args.contains("--diff") {
    let golden: String
    do { golden = try walk.golden() } catch { fail("StillburnWalk: no golden for \(id): \(error)") }
    let theirs = structure ? Transcript.masked(golden) : golden
    let a = theirs.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let b = mine.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    if let i = (0..<max(a.count, b.count)).first(where: { $0 >= a.count || $0 >= b.count || a[$0] != b[$0] }) {
        var out = "--- golden\n+++ swift\n@@ line \(i + 1) @@\n"
        for k in max(0, i - 3)..<min(max(a.count, b.count), i + 17) {
            let x = k < a.count ? a[k] : nil
            let y = k < b.count ? b[k] : nil
            if x == y { out += " " + (x ?? "") + "\n" } else {
                if let x { out += "-" + x + "\n" }
                if let y { out += "+" + y + "\n" }
            }
        }
        FileHandle.standardOutput.write(Data(out.utf8))
        exit(1)
    }
    FileHandle.standardError.write(Data("StillburnWalk: \(id) matches its golden (\(result.outcome))\n".utf8))
} else {
    FileHandle.standardOutput.write(Data(mine.utf8))
    FileHandle.standardError.write(Data("StillburnWalk: \(id) \(result.outcome)\n".utf8))
}
switch result.outcome {
case .finished, .parked: exit(0)
case .failed, .stuck: exit(1)
}
