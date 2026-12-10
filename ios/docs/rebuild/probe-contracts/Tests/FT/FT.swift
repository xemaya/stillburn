import Testing
import Foundation
@testable import F
import TS
@Test func hostRestarts() async { let h = FlowHost(api: TapeAPI(), clock: VirtualClock()); h.start(); await h.restart(); h.scene(.inactive); #expect(h.covered) }
@Test func commitSurvivesCancel() async throws {
    let f = Flow(stage: Stage(clock: VirtualClock()), api: TapeAPI2())
    let t = Task { try await f.commit("x") { try await Task.sleep(nanoseconds: 20_000_000); return 7 } }
    t.cancel()
    let v = try await t.value
    #expect(v == 7)
}
@Test func nodeRunsFromATest() throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = ["node", "-e", "console.log(JSON.stringify({ok: true, tz: Intl.DateTimeFormat().resolvedOptions().timeZone}))"]
    var env = ProcessInfo.processInfo.environment; env["TZ"] = "America/New_York"; p.environment = env
    let out = Pipe(); p.standardOutput = out
    try p.run(); p.waitUntilExit()
    let s = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    #expect(p.terminationStatus == 0)
    #expect(s.contains("\"ok\":true"))
    #expect(s.contains("America/New_York"))
}
