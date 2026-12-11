// The script map (B; architecture.md 4.4, 9.3): `ios/tools/script-map.mjs --check` run through Process when Node is on
// the PATH, skipped otherwise. Every flow module but ui.js (the Stage) is ported in full, B's front and C's back alike,
// every marker fresh.

import Foundation
import Testing
import StillburnTestSupport

/// Node, if the PATH has it.
nonisolated let nodePath: String? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
    .split(separator: ":").map { $0 + "/node" }.first { FileManager.default.isExecutableFile(atPath: $0) }

/// `ios/tools/script-map.mjs`, beside the kit.
@MainActor func scriptMap() -> URL {
    Walk.directory.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("tools/script-map.mjs")
}

/// Runs the script map with `args`: its exit status and what it printed.
@MainActor func runScriptMap(_ args: [String]) throws -> (status: Int32, out: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: try #require(nodePath))
    p.arguments = [scriptMap().path] + args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    try p.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

@Test(.enabled(if: nodePath != nil, "Node is not on the PATH"))
func theScriptMapIsClean() throws {
    let r = try runScriptMap(["--check"])
    #expect(r.status == 0, "\(r.out)")
}

/// The front (B) and the back (C): every top-level function marked, every mark fresh, nothing pending.
@Test(.enabled(if: nodePath != nil, "Node is not on the PATH"))
func everyFlowModuleIsPortedInFull() throws {
    let r = try runScriptMap(["--json"])
    #expect(r.status == 0)
    let rows = try #require(try JSONSerialization.jsonObject(with: Data(r.out.utf8)) as? [[String: Any]])
    let ported: Set<String> = ["main.js", "opening.js", "asking.js", "consent.js", "paywall.js", "help.js",
                               "reading.js", "clearing.js", "mark.js", "lamp.js", "keeping.js"]
    let mine = rows.filter { ported.contains($0["js"] as? String ?? "") }
    #expect(Set(mine.compactMap { $0["js"] as? String }) == ported)
    for row in mine {
        let state = row["state"] as? String ?? ""
        #expect(state == "fresh" || state == "allowed", "\(row["js"] ?? "")#\(row["name"] ?? ""): \(state)")
    }
    #expect(!rows.contains { ["stale", "orphan", "missing", "pending"].contains($0["state"] as? String ?? "") })
}
