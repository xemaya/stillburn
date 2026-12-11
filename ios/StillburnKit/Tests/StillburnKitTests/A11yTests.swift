// Gestures without the gesture (E; architecture.md 3.12, hold-a11y): every gesture Ask has an accessibility action
// that sends the reply the gesture would send, named in the web's own words, and every view that answers a gesture
// registers it (GestureAccess).

import Testing
import Foundation
@testable import StillburnKit
import StillburnRules
import StillburnFlow

@Test func everyGestureAskMapsToTheReplyItsGestureSends() {
    #expect(A11yReplies.reply(for: .tap(hint: "Tap to go on", delay: 2400), at: 0) == .tap)
    #expect(A11yReplies.reply(for: .hold(item: 1, ms: 900, accumulate: false), at: 0) == .held([900]))
    #expect(A11yReplies.reply(for: .hold(item: 1, ms: 2800, accumulate: true), at: 0) == .held([2800]))
    #expect(A11yReplies.reply(for: .breath(orb: 1), at: 0) == .breath(ms: A11yReplies.breathMs))
    #expect(A11yReplies.reply(for: .wipe(plate: 1, need: 0.55), at: 0) == .done)
    #expect(A11yReplies.reply(for: .eyes(plate: 1, count: 2), at: 0) == .done)
    #expect(A11yReplies.reply(for: .trace(mark: 1), at: 0) == .done)
    #expect(A11yReplies.reply(for: .swipe(item: 1, past: 70), at: 0) == .done)
    #expect(A11yReplies.reply(for: .gather(item: 1, ms: 4200), at: 0) == .done)
    #expect(A11yReplies.reply(for: .ring(item: 1), at: 0, releaseDeg: 12) == .velocity(degPerMs: 0.6, releaseDeg: 12))
    // Asks with their own controls have no gesture to stand in for.
    for ask: Ask in [.choose(item: 1, labels: ["a"]), .clicked(item: 1, label: "a"), .take(grid: 1), .dates(item: 1),
                     .field(item: 1, maxLength: 80), .notice(item: 1), .buy(packs: 1), .keep(mark: 1), .parked] {
        #expect(A11yReplies.reply(for: ask, at: 0) == nil)
        #expect(A11yReplies.actionName(for: ask) == nil)
    }
    // The breath's even bucket (opening.js: 3 to 6 s).
    #expect(A11yReplies.breathMs > 3000 && A11yReplies.breathMs <= 6000)
}

@Test func theActionsAreNamedInTheWebsWords() {
    #expect(A11yReplies.actionName(for: .hold(item: 1, ms: 900, accumulate: false), on: .seal(SealSpec(bija: "a"))) == "Press and hold the seal")
    #expect(A11yReplies.actionName(for: .hold(item: 1, ms: 1400, accumulate: false), on: .orb(.out)) == "Press and hold the lamp")
    #expect(A11yReplies.actionName(for: .hold(item: 1, ms: 2400, accumulate: true), on: .knot) == "Press and hold the centre")
    #expect(A11yReplies.actionName(for: .hold(item: 1, ms: 2800, accumulate: true), on: .paper(PaperSpec(lines: ["a"]))) == "Press and hold the words")
    #expect(A11yReplies.actionName(for: .breath(orb: 1)) == "Press and hold the light")
    #expect(A11yReplies.actionName(for: .wipe(plate: 1, need: 0.55)) == "Wipe away the haze")
    #expect(A11yReplies.actionName(for: .eyes(plate: 1, count: 2)) == "Touch its eyes")
    #expect(A11yReplies.actionName(for: .ring(item: 1)) == "Swipe the ring")
    #expect(A11yReplies.actionName(for: .trace(mark: 1)) == "Trace the light, top to bottom")
    #expect(A11yReplies.actionName(for: .swipe(item: 1, past: 70)) == "Swipe it up and away")
    #expect(A11yReplies.actionName(for: .gather(item: 1, ms: 4200)) == "Call it back")
    #expect(A11yReplies.label(for: .orb(.idle), ask: .breath(orb: 1)) == "The light")
    #expect(A11yReplies.label(for: .orb(.held)) == "The light")
    #expect(A11yReplies.label(for: .orb(.out)) == "The lamp")
    #expect(A11yReplies.label(for: .knot) == "The knot")
}

@Test func theActionAnswersTheOpenPromptOnARealStage() async throws {
    let sc = ActRig()
    try await sc.open()
    let seal = sc.add(.seal(SealSpec(bija: try MarkFixture.bija())))
    let held = Task { try await sc.stage.hold(seal, ms: SealAct.hold) }
    _ = try await sc.prompt(on: seal)
    #expect(A11yAction.name(stage: sc.stage, item: seal) == "Press and hold the seal")
    #expect(A11yAction.perform(stage: sc.stage, item: seal, t: sc.clock.now))
    try await held.value
    #expect(seal.progress?.value == 1)
    #expect(sc.stage.prompt(for: seal) == nil)
    #expect(A11yAction.perform(stage: sc.stage, item: seal, t: sc.clock.now) == false)

    let ring = sc.add(.ring(RingSpec(natal: 15, tonight: 6, labels: [])))
    let spun = Task { try await sc.stage.ask(.ring(item: ring.id)) }
    _ = try await sc.prompt(on: ring)
    #expect(A11yAction.perform(stage: sc.stage, item: ring, t: sc.clock.now, releaseDeg: 33))
    #expect(try await spun.value == .velocity(degPerMs: 0.6, releaseDeg: 33))

    let orb = sc.add(.orb(.idle))
    let breath = Task { try await sc.stage.ask(.breath(orb: orb.id)) }
    _ = try await sc.prompt(on: orb)
    #expect(A11yAction.name(stage: sc.stage, item: orb) == "Press and hold the light")
    #expect(A11yAction.perform(stage: sc.stage, item: orb, t: sc.clock.now))
    #expect(try await breath.value == .breath(ms: A11yReplies.breathMs))
}

@Test func everyGestureHasAViewThatAnswersItAndRegistersTheAction() throws {
    let scenes: [(GestureScene.Type, String)] = [
        (OrbView.self, "Orb.swift"), (SealView.self, "Seal.swift"), (SkyRing.self, "SkyRing.swift"), (PlateView.self, "Plate.swift"),
        (PaperView.self, "Paper.swift"), (KnotView.self, "Knot.swift"), (LightsView.self, "Lights.swift"), (MarkCanvas.self, "MarkCanvas.swift"),
    ]
    let answered = Set(scenes.flatMap { $0.0.gestures })
    for kind in ["hold", "breath", "wipe", "eyes", "ring", "trace", "swipe", "gather"] {
        #expect(answered.contains(kind), "no view answers \(kind)")
    }
    // Each registers the accessibility action, through GestureAccess.
    let folder = Vectors.folder.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("StillburnKit/Sources/StillburnKit/Scenes")
    for (_, file) in scenes {
        let source = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
        #expect(source.contains(".gestureAccess("), "\(file) does not register the action")
    }
}
