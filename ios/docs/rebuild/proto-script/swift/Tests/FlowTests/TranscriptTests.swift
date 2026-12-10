import Testing
@testable import Flow

@MainActor
final class Recorder: Events {
    let stage: Stage
    init(_ stage: Stage) { self.stage = stage }
    func event(_ name: String, _ props: [String: String]) {
        stage.log("event \(name) " + props.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " "))
    }
}

@MainActor
func walk(_ choices: [String], _ body: @escaping @MainActor (Flow) async throws -> Void) async -> (ScriptedRun.Outcome, [String]) {
    let run = ScriptedRun(choices: choices)
    let flow = Flow(stage: run.stage, api: Recorder(run.stage))
    let out = await run.run { try await body(flow) }
    return (out, run.stage.transcript.map(\.description))
}

@MainActor @Test func doorsThenShadowsGolden() async {
    let (out, t) = await walk(["love", "left"]) { f in
        let door = try await f.doors("work")
        let shadow = try await f.shadows(door)
        f.stage.log("-> \(door)/\(shadow)")
    }
    #expect(out == .finished)
    let golden = """
          0  screen centred
          0  + button.corner
          0  + p.voice "Bring me what weighs on you."
          0  + div.doors [Work* Love Family Myself]
        860  on #div.doors
       2060  choose -> Love
       2060  chosen #div.doors
       2060  event door door=love hit=false
       2060  vanish p.voice 400
       2460  + p.voice.small "Not that one, then. That one can wait. This one first."
       6780  screen top
       6780  + div.meta "Love"
       6780  + p.voice.small "There's a shadow on it. Which one?"
       6780  + div.cards [One who won't choose | One who left | One between you | The one within]
       8640  on #div.cards
       9840  choose -> One who left
       9840  chosen #div.cards
       9840  event shadow door=love shadow=left
       9840  vanish p.voice.small 400
      10240  + p.voice "Someone gone, and a door still open."
      11100  + div.hint "Tap to go on"
      13600  tap
      13600  -> love/left
    """.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
    #expect(t.map { $0.trimmingCharacters(in: .whitespaces) } == golden)
}

@MainActor @Test func readingRaceIsDeterministic() async {
    for (latency, expected) in [(1200.0, "5200  reading slots"), (21000, "21000  reading slots"), (30000, "21200  reading offline")] {
        let (out, t) = await walk([]) { f in _ = try await f.readingRace(latency: latency, clock: f.stage.clock) }
        #expect(out == .finished)
        #expect(t.last?.trimmingCharacters(in: .whitespaces) == expected)
    }
}

@MainActor @Test func parkThenKill() async {
    let run = ScriptedRun(choices: ["work"])
    let flow = Flow(stage: run.stage, api: Recorder(run.stage))
    let out = await run.run { _ = try await flow.doors("work"); try await flow.stage.park() }
    #expect(out == .parked)
    #expect(await run.kill() == .failed("cancelled"))
    #expect(run.stage.prompts.isEmpty)
    #expect(run.clock.ledger.live == 0 && run.clock.ledger.blocked == 0)
}

@MainActor @Test func unansweredPromptIsReported() async {
    let (out, _) = await walk([]) { f in _ = try await f.doors("work") }
    guard case .stuck = out else { Issue.record("expected stuck, got \(out)"); return }
}

@Test func sentencesMatchTheWeb() {
    #expect(Sentences.split("There's a shadow on it. Which one?") == ["There's a shadow on it.", "Which one?"])
    #expect(Sentences.split("He said \"go.\" Then left") == ["He said \"go.\"", "Then left"])
    #expect(Sentences.split("...") == ["..."])
}

/// The web's own transcript (proto-script/js/walk-asking.mjs) must equal the Swift one.
@MainActor @Test func matchesTheWebTranscript() async throws {
    let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../js/asking.transcript.txt").standardized.path
    guard let web = try? String(contentsOfFile: path, encoding: .utf8) else { return }
    let (_, t) = await walk(["love", "left"]) { f in
        let door = try await f.doors("work")
        let shadow = try await f.shadows(door)
        f.stage.log("-> \(door)/\(shadow)")
    }
    #expect(t == web.split(separator: "\n").map(String.init))
}
