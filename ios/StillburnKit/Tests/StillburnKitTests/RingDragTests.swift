// The sky ring's drag against fx.js (E; architecture.md 9.6): ios/tools/vectors/ring.json is fx.js ring() run under
// node on synthetic pointer events (make-vectors.mjs). The drag is RingDrag's; the spin is S0's RingSpin.plan, checked
// here against the web's frames, so the speed of her swipe gives the same turns and duration as on the web.

import Foundation
import Testing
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
