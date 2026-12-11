// The script map (B; architecture.md 4.4, 9.3): `ios/tools/script-map.mjs --check` run through Process when Node is on
// the PATH, skipped otherwise. B's six modules are ported in full, every marker of theirs fresh.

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

/// B's modules: every top-level function marked, every mark fresh.
@Test(.enabled(if: nodePath != nil, "Node is not on the PATH"))
func theFrontIsPortedInFull() throws {
    let r = try runScriptMap(["--json"])
    #expect(r.status == 0)
    let rows = try #require(try JSONSerialization.jsonObject(with: Data(r.out.utf8)) as? [[String: Any]])
    let front: Set<String> = ["main.js", "opening.js", "asking.js", "consent.js", "paywall.js", "help.js"]
    let mine = rows.filter { front.contains($0["js"] as? String ?? "") }
    #expect(Set(mine.compactMap { $0["js"] as? String }) == front)
    for row in mine {
        let state = row["state"] as? String ?? ""
        #expect(state == "fresh" || state == "allowed", "\(row["js"] ?? "")#\(row["name"] ?? ""): \(state)")
    }
    #expect(!rows.contains { ["stale", "orphan", "missing"].contains($0["state"] as? String ?? "") })
}
