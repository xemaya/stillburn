// The sky ring's drag against fx.js (E; architecture.md 9.6): ios/tools/vectors/ring.json is fx.js ring() run under
// node on synthetic pointer events (make-vectors.mjs). The drag is RingDrag's; the spin is S0's RingSpin.plan, checked
// here against the web's frames, so the speed of her swipe gives the same turns and duration as on the web. And the
// ring as reading.js turnSky shows it: only her star until the turn, tonight's lit when the spin is done.

import Foundation
import Testing
import SwiftUI
@testable import StillburnKit
import StillburnFlow

/// The vectors E generates from the web (ios/tools/vectors), read from the source tree.
enum Vectors {
    static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("tools/vectors")

    static func load<T: Decodable>(_ name: String, as: T.Type) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(contentsOf: folder.appendingPathComponent(name)))
    }
}

private struct RingFile: Decodable {
    struct Sample: Decodable { let t: Double; let angle: Double; let rotation: Double }
    struct Case: Decodable {
        let name: String
        let reduced: Bool
        let natal: Int
        let tonight: Int
        let start: Double
        let samples: [Sample]
        let up: Double
        let velocity: Double
        let releaseDeg: Double
        let endDeg: Double
        let ms: Double
        let curve: [[Double]]
        let done: Bool
    }
    let cases: [Case]
}

@Test func theDragFollowsTheFingerAsTheWebDoes() throws {
    let file = try Vectors.load("ring.json", as: RingFile.self)
    #expect(file.cases.count >= 7)
    for c in file.cases {
        #expect(abs(c.start - RingSpin.angle(for: c.natal)) < 1e-6, "\(c.name): the ring starts at her star")
        var drag = RingDrag(rotation: c.start)
        for (k, s) in c.samples.enumerated() {
            if k == 0 { drag.press(angleDeg: s.angle, at: s.t) } else { drag.sample(angleDeg: s.angle, at: s.t) }
            #expect(abs(drag.rotation - s.rotation) < 1e-6, "\(c.name) sample \(k): \(drag.rotation) vs \(s.rotation)")
        }
        let v = drag.release(at: c.up)
        #expect(abs(v - c.velocity) < 1e-9, "\(c.name): velocity \(v) vs \(c.velocity)")
        #expect(abs(drag.rotation - c.releaseDeg) < 1e-6, "\(c.name): released at \(drag.rotation)")
        #expect(!drag.pressed)
    }
}

@Test func theSwipesSpeedGivesTheWebsTurnsAndDuration() throws {
    let file = try Vectors.load("ring.json", as: RingFile.self)
    for c in file.cases {
        let plan = RingSpin.plan(fromDeg: c.releaseDeg, target: c.tonight, velocity: c.velocity, reduced: c.reduced)
        #expect(abs(plan.endDeg - c.endDeg) < 1e-6, "\(c.name): ends at \(plan.endDeg) vs \(c.endDeg)")
        #expect(abs(plan.ms - c.ms) < 1e-3, "\(c.name): \(plan.ms) ms vs \(c.ms)")
        if c.reduced { #expect(plan.ms == 600, "\(c.name): Reduce Motion spins for 600 ms") }
        // Tonight's mansion comes to the top, after at least one whole turn.
        let off = (plan.endDeg - RingSpin.angle(for: c.tonight)).truncatingRemainder(dividingBy: 360)
        #expect(abs(off) < 1e-6 || abs(abs(off) - 360) < 1e-6, "\(c.name): tonight at the top")
        #expect(abs(plan.endDeg - c.releaseDeg) >= 360)
        // Frame by frame, the ease-out quart over that duration.
        for point in c.curve {
            let k = min(1, point[0] / plan.ms)
            let rot = c.releaseDeg + (plan.endDeg - c.releaseDeg) * (1 - pow(1 - k, 4))
            #expect(abs(rot - point[1]) < 1e-6, "\(c.name) at \(point[0]) ms: \(rot) vs \(point[1])")
        }
        #expect(c.done)
    }
}

@Test func aStillReleaseAndTheEightSampleWindow() {
    // No movement in the last 120 ms: counts as .6.
    var still = RingDrag(rotation: 0)
    still.press(angleDeg: 10, at: 0)
    still.sample(angleDeg: 40, at: 50)
    #expect(still.release(at: 400) == 0.6)
    // A tiny turn: under .05 deg/ms either way counts as .6 too.
    var tiny = RingDrag(rotation: 0)
    tiny.press(angleDeg: 0, at: 0)
    tiny.sample(angleDeg: -1, at: 100)
    #expect(tiny.release(at: 100) == 0.6)
    // Across the seam at 180 degrees the ring turns the short way.
    var seam = RingDrag(rotation: 0)
    seam.press(angleDeg: 175, at: 0)
    seam.sample(angleDeg: -175, at: 16)
    #expect(abs(seam.rotation - 10) < 1e-9)
    // A sample with no finger down only presses.
    var fresh = RingDrag()
    fresh.sample(angleDeg: 30, at: 0)
    #expect(fresh.pressed && fresh.rotation == 0)
}

/// The ring alone, drawn in its own 400 pt square on black.
@MainActor
private func ringPixels(_ ring: Item, rotation: Double, spin: RingLook.Spin?, t: StageMS) -> PixelGrid? {
    let spec = RingLook.spec(ring)
    let view = Canvas { ctx, size in
        RingLook.draw(&ctx, size: size, spec: spec, rotation: rotation, spin: spin, item: ring, t: t)
    }
    .frame(width: 400, height: 400)
    .background(Color.black)
    let r = ImageRenderer(content: view)
    r.scale = 1
    return r.cgImage.flatMap(PixelGrid.init)
}

/// The brightest red value in a box of the picture.
private func brightest(_ px: PixelGrid, x: ClosedRange<Int>, y: ClosedRange<Int>) -> Int {
    var top = 0
    for j in y { for i in x { top = max(top, px.rgb(i, j).r) } }
    return top
}

@Test func theRingShowsOnlyHerStarUntilTheTurn() async throws {
    let sc = ActRig()
    try await sc.open()
    let labels = (0..<27).map { "Mansion \($0)" }
    // F02: `+ svg.ring natal=15`, her star under the marker.
    let ring = sc.add(.ring(RingSpec(natal: 15, tonight: nil, labels: labels)))
    sc.at(1000)
    #expect(RingLook.rotation(stage: sc.stage, item: ring, t: 1000) == RingSpin.angle(for: 15))
    #expect(RingLook.lit(RingLook.spec(ring), spin: nil, t: 1000) == nil)

    // `ring 1.2`, then `fx spin #1 -200 826.6666666666666 4242.666666666666`.
    let plan = RingSpin.plan(fromDeg: -200, target: 19, velocity: 1.2, reduced: false)
    #expect(abs(plan.endDeg - 826.6666666666666) < 1e-9 && abs(plan.ms - 4242.666666666666) < 1e-9)
    sc.at(5000)
    sc.stage.fx.post(.spin(item: ring.id, fromDeg: -200, toDeg: plan.endDeg, ms: plan.ms))
    let spin = try #require(RingLook.latestSpin(stage: sc.stage, item: ring, t: 7000))
    #expect(RingLook.lit(RingLook.spec(ring), spin: spin, t: 7000) == nil)

    // In the gap between the queue dropping a finished spin and the flow lighting tonight, the view's memory keeps the
    // ring where the spin left it: without it, the ring would jump back to her star for a frame.
    sc.at(5000 + plan.ms)
    _ = sc.stage.fx.take(since: 0)
    #expect(RingLook.latestSpin(stage: sc.stage, item: ring, t: sc.clock.now) == nil)
    #expect(RingLook.rotation(stage: sc.stage, item: ring, t: sc.clock.now) == RingSpin.angle(for: 15))
    #expect(abs(RingLook.rotation(stage: sc.stage, item: ring, t: sc.clock.now, remembered: spin) - plan.endDeg) < 1e-9)

    // `update #1 svg.ring natal=15 tonight=19`: tonight's star is lit, and its name fades in over 1 s.
    sc.stage.update(ring, to: .ring(RingSpec(natal: 15, tonight: 19, labels: labels)))
    let end = spin.end
    #expect(RingLook.lit(RingLook.spec(ring), spin: spin, t: end) == 19)
    #expect(RingLook.nameIn(item: ring, spin: spin, t: end) == 0)
    #expect(RingLook.nameIn(item: ring, spin: spin, t: end + 1000) == 1)
    #expect(RingLook.nameIn(item: ring, spin: nil, t: end) == 1, "a ring put up lit has its name at once")
    // With no spin known it rests with tonight at the top.
    let rest = RingLook.rotation(stage: sc.stage, item: ring, t: end + 10) - plan.endDeg
    let off = rest.truncatingRemainder(dividingBy: 360)
    #expect(abs(off) < 1e-6 || abs(abs(off) - 360) < 1e-6)

    // Drawn: before the turn the star under the marker is hers (cinnabar) and no other name is written; tonight lit,
    // the star under the marker is tonight's (#FFF6E4) with its name above it.
    let top = RingSpin.angle(for: 19)
    let unlit = sc.add(.ring(RingSpec(natal: 15, tonight: nil, labels: labels)))
    let before = try #require(ringPixels(unlit, rotation: top, spin: nil, t: end + 2000))
    let after = try #require(ringPixels(ring, rotation: top, spin: nil, t: end + 2000))
    // Her star (r 3.6) sits at the top of a ring turned to her; tonight's (r 4.2) at the top of one turned to tonight.
    #expect(before.rgb(200, 52).r < 180, "before the turn, tonight's place holds an ordinary star")
    #expect(after.rgb(200, 52).r > 230 && after.rgb(200, 52).b > 200, "tonight's star is lit")
    #expect(brightest(before, x: 160...240, y: 28...42) < 40, "no name over tonight's place before the turn")
    #expect(brightest(after, x: 160...240, y: 28...42) > 120, "tonight's name is written")
}
