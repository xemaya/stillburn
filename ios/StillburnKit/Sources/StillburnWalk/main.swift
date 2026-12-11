// `swift run StillburnWalk <id> [--diff] [--structure]` (B; architecture.md 8.2): the Swift transcript of a walk,
// or its diff with the golden. A walk runs in its WalkWorld (TestSupport): a web walk on its tape, an ios walk on
// FakeServer, as the Desk replays it. The diff reads a web walk through the deviations it shows (GoldenRules), as
// WalkTests does, and names those it applied. `--live` and `--all-live` go to Live.swift (C) before a walk id is read
// (S0 review C4).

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

let runner = WalkWorld.runner(for: walk)
let result = await runner.run()
let structure = args.contains("--structure")
let mine = structure ? result.transcript.structure() : result.transcript.render()

if args.contains("--diff") {
    let golden: String
    do { golden = try walk.golden() } catch { fail("StillburnWalk: no golden for \(id): \(error)") }
    let read = GoldenRules.read(golden: golden, mine: result.transcript.render(), oracle: walk.oracle)
    let shown = { (lines: [String]) in structure ? GoldenRules.lines(Transcript.masked(lines.joined(separator: "\n"))) : lines }
    let a = shown(read.golden)
    let b = shown(read.mine)
    let rules = read.applied.isEmpty ? "" : "; read through " + read.applied.joined(separator: ", ")
    if let i = (0..<max(a.count, b.count)).first(where: { $0 >= a.count || $0 >= b.count || a[$0] != b[$0] }) {
        var out = "--- golden\n+++ swift\(rules)\n@@ line \(i + 1) @@\n"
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
    FileHandle.standardError.write(Data("StillburnWalk: \(id) matches its golden (\(result.outcome)\(rules))\n".utf8))
} else {
    FileHandle.standardOutput.write(Data(mine.utf8))
    FileHandle.standardError.write(Data("StillburnWalk: \(id) \(result.outcome)\n".utf8))
}
switch result.outcome {
case .finished, .parked: exit(0)
case .failed, .stuck: exit(1)
}
