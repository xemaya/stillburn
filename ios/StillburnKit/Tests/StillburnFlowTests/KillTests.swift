// Kill and resume (architecture.md 5.6, Swift only): every prompt of every single-launch runnable walk, front and back.
// The run is killed at prompt k and relaunched on the same phone store, outbox store, token store, server state, clocks
// and day.
// Every walk runs on FakeServer here, a web walk too: a tape cannot answer a relaunch's requests, and the server's
// state must outlive the kill. The relaunch starts where the resume table of design-script 3.8 says for the phone the
// kill left, with the walk's answers from that point on, and must take the same path to the same end.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

/// A rendered transcript without its times, a hint's `@<time>` written `@t`: the run's shape, wherever it starts.
func shape<S: StringProtocol>(_ lines: [S]) -> [String] {
    lines.map { line in
        var text = Substring(line).drop { $0 == " " }.drop { $0.isNumber }
        if text.hasPrefix("  ") { text = text.dropFirst(2) }
        var s = String(text)
        if s.hasPrefix("hint "), let at = s.range(of: " @", options: .backwards) { s = String(s[..<at.lowerBound]) + " @t" }
        return s
    }
}

/// The runnable walks, which KillTests works through prompt by prompt (those of one launch).
nonisolated let killableWalks: [String] = runnableWalks.sorted()

/// The same phone, but for what a relaunch that lights the lamp again makes anew: the lamp's local id (the app names
/// each lamp it keeps, deviation pending-lamp), the moment it was lit, and the server's ids for the lamp and the matter
/// (the server that outlives the kill counts on). Whether each id is there still counts.
func samePhone(_ a: PhoneState, _ b: PhoneState) -> Bool {
    func plain(_ p: PhoneState) -> NSDictionary? {
        guard let data = try? JSONEncoder().encode(p),
              var o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if var lamp = o["lamp"] as? [String: Any] {
            for key in ["local", "lastAt", "id"] where lamp[key] != nil { lamp[key] = "made" }
            if var rd = lamp["reading"] as? [String: Any], rd["matter"] != nil {
                rd["matter"] = "made"
                lamp["reading"] = rd
            }
            o["lamp"] = lamp
        }
        return o as NSDictionary
    }
    guard let x = plain(a) else { return false }
    return x == plain(b)
}

/// The walk on FakeServer with the walk's server config and faults, whatever its oracle.
func onFakeServer(_ walk: Walk) -> WalkRunner {
    var w = walk
    w.oracle = "ios"
    return WalkWorld.runner(for: w)
}

/// design-script 3.8: where a relaunch starts for the phone a kill left, as the index of the first answer the
/// relaunch takes, read off the prompts of the whole run. Nil where the table sends it to the back half (a lamp:
/// nightly, C's), which this table does not cover yet.
func resumeAnswer(for phone: PhoneState, prompts kinds: [String]) -> Int? {
    if phone.lamp != nil { return nil }
    // Empty, or warm without a chart: arrival (again).
    guard phone.chart != nil else { return 0 }
    // A chart, not yet invited: inviting the guardian again, from its appearing (the first prompt after the birth's).
    guard phone.invited == true else { return kinds.firstIndex(of: "dates").map { $0 + 1 } }
    // Invited, no lamp: the main screen (the first prompt after the seal's hold, or the first of all for a walk that
    // starts from an invited phone).
    return kinds.firstIndex(of: "hold").map { $0 + 1 } ?? 0
}

/// The walk's `until` for a launch that starts at answer `from` and skips `skipped` of the prompts after it: a prompt
/// count is counted from there.
func until(_ until: String, from: Int, skipped: Int = 0) -> String {
    guard until.hasPrefix("prompt:"), let n = Int(until.dropFirst("prompt:".count)) else { return until }
    return "prompt:\(n - from - skipped)"
}

/// The prompts a relaunch does not ask again because the killed run answered them: the notice, once she has agreed or
/// declined (doc 04 §6: it is asked the first time her words would go to the model). As indexes into the whole run's
/// prompts, at or after `from`, answered before prompt `k` was posted.
func answeredOnce(_ kinds: [String], from: Int, killedAt k: Int) -> [Int] {
    kinds.indices.filter { $0 >= from && $0 < k - 1 && kinds[$0] == "notice" }
}

@Test(arguments: killableWalks)
func killedAtEveryPromptTheRelaunchResumes(_ id: String) async throws {
    let walk = try Walk.load(id)
    // A walk of several launches (F16) is its own resume: its later launches are the relaunches. A walk with faults
    // is not killed: each fault is used once by the server that outlives the kill, so a relaunch meets another server
    // than the whole run did (F07b, F15, F24, F24b).
    guard walk.launches.count == 1, (walk.faults ?? []).isEmpty else { return }
    let answers = walk.launches[0].answers
    let full = onFakeServer(walk)
    let whole = await full.run()
    let kinds = full.posted.map(\.ask.kind)
    #expect(!kinds.isEmpty, "\(id): no prompt")
    let wholeLines = shape(whole.transcript.render().split(separator: "\n"))
    let sentinels = [walk.sentinels?.told, walk.sentinels?.gift].compactMap { $0 }

    for k in 1...max(kinds.count, 1) {
        let runner = onFakeServer(walk)
        let killed = await runner.run(toPrompt: k)
        #expect(killed.outcome == .finished, "\(id) k=\(k)")
        #expect(runner.posted.count == k, "\(id) k=\(k)")
        // No dangling prompt or task once killed.
        #expect(runner.host.stage.prompts.isEmpty, "\(id) k=\(k)")
        #expect(runner.host.main == nil, "\(id) k=\(k)")
        #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0, "\(id) k=\(k)")
        // What she told is never on the phone.
        let kept = String(decoding: (try? JSONEncoder().encode(killed.phone)) ?? Data(), as: UTF8.self)
        for s in sentinels { #expect(!kept.contains(s), "\(id) k=\(k): \(s) on the phone") }

        guard let from = resumeAnswer(for: killed.phone, prompts: kinds) else { continue }
        #expect(from <= k - 1, "\(id) k=\(k): resumes ahead of the kill")
        let once = Set(answeredOnce(kinds, from: from, killedAt: k))
        let replay = answers.indices.filter { $0 >= from && !once.contains($0) }.map { answers[$0] }
        let expected = kinds.indices.filter { $0 >= from && !once.contains($0) }.map { kinds[$0] }
        let resumed = await runner.relaunch(answers: replay, until: until(walk.launches[0].until, from: from, skipped: once.count))
        #expect(resumed.outcome == whole.outcome, "\(id) k=\(k) from=\(from)")
        #expect(runner.host.stage.prompts.isEmpty, "\(id) k=\(k)")
        #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0, "\(id) k=\(k)")
        // It starts where the table says and takes the same path to the same phone.
        #expect(Array(runner.posted.dropFirst(k).map(\.ask.kind)) == expected, "\(id) k=\(k) from=\(from)")
        #expect(samePhone(resumed.phone, whole.phone), "\(id) k=\(k) from=\(from)")
        // One relaunch, and nothing from the killed run is written after the kill.
        let lines = shape(resumed.transcript.render().split(separator: "\n"))
        let relaunches = lines.indices.filter { lines[$0] == "relaunch" }
        #expect(relaunches.count == 1, "\(id) k=\(k)")
        if let at = relaunches.first { #expect(Array(lines[..<at]) == Array(wholeLines.prefix(at)), "\(id) k=\(k)") }
    }
}

@Test func aKilledRunLeavesNoTimerBehind() async throws {
    let walk = try Walk.load("F02")
    let runner = WalkWorld.runner(for: walk)
    _ = await runner.run(toPrompt: 1)
    // Only the cancelled answers' timers could be left; the kill cancels them, so nothing waits on time.
    #expect(runner.clock.pending == 0)
    #expect(!runner.clock.advance())
}

@Test func killingAParkedRunEndsThePark() async throws {
    let walk = try firstLaunch("F16")
    let runner = WalkWorld.runner(for: walk)
    let result = await runner.run()
    #expect(result.outcome == .parked)
    #expect(runner.host.stage.prompts.isEmpty)
    #expect(runner.host.main == nil)
    #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0)
}

/// A kill while the corner sheet is open ends the menu's run too: no prompt, task or menu is left (S0 review B3).
@Test func aKillWithTheSheetOpenLeavesNothing() async throws {
    var walk = try Walk.load("F02")
    // keeping.js's main view is one choose (C-21): Close is its "close" value.
    walk.launches[0].answers.insert(contentsOf: [.sheet(.keeping), .choose("close")], at: 0)
    let runner = WalkWorld.runner(for: walk)
    let killed = await runner.run(toPrompt: 2)
    #expect(killed.outcome == .finished)
    #expect(runner.posted.map(\.ask.kind) == ["tap", "choose"])
    #expect(runner.host.stage.prompts.isEmpty)
    #expect(runner.host.main == nil && runner.host.menu == nil)
    #expect(runner.clock.ledger.live == 0 && runner.clock.ledger.blocked == 0)
}
