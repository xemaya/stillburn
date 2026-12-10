// Tracing the mark against mark.js (E; architecture.md 9.6): ios/tools/vectors/trace.json is giveMark's tracing
// listener, cut from mark.js and run under node on synthetic pointer events (make-vectors.mjs).

import Foundation
import Testing
@testable import StillburnKit
import StillburnRules

private struct TraceFile: Decodable {
    struct Spine: Decodable { let x: Double; let top: Double; let bottom: Double }
    struct Case: Decodable {
        let name: String
        let events: [[Field]]
        let lit: [Double]
    }
    enum Field: Decodable {
        case kind(String), number(Double)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { self = .kind(s) } else { self = .number(try c.decode(Double.self)) }
        }
        var string: String? { if case .kind(let s) = self { return s } else { return nil } }
        var double: Double? { if case .number(let d) = self { return d } else { return nil } }
    }
    let spine: Spine
    let near: Double
    let window: Double
    let finish: Double
    let cases: [Case]
}

@Test func theTraceMatchesTheWebsVectors() throws {
    let file = try Vectors.load("trace.json", as: TraceFile.self)
    #expect(file.near == TraceModel.near && file.window == TraceModel.window && file.finish == TraceModel.finish)
    #expect(TraceModel.spine == [Point2(x: file.spine.x, y: file.spine.top), Point2(x: file.spine.x, y: file.spine.bottom)])
    #expect(file.cases.count >= 8)
    for c in file.cases {
        var trace = TraceModel()
        for (k, e) in c.events.enumerated() {
            guard let kind = e[0].string, let x = e[1].double, let y = e[2].double else {
                Issue.record("\(c.name): a bad event")
                continue
            }
            let p = Point2(x: x, y: y)
            switch kind {
            case "down": trace.press(at: p)
            case "up": trace.release()
            default: trace.move(to: p)
            }
            #expect(abs(trace.lit - c.lit[k]) < 1e-9, "\(c.name) event \(k): \(trace.lit) vs \(c.lit[k])")
        }
        #expect(trace.done == (c.lit.last == 1), "\(c.name): done")
    }
}

@Test func theLightSitsWhereTheTraceHasReached() {
    var trace = TraceModel()
    #expect(trace.point == Point2(x: 150, y: 26))
    trace.press(at: Point2(x: 150, y: 30))
    trace.move(to: Point2(x: 160, y: 90))
    #expect(abs(trace.point.y - 90) < 1e-9 && trace.point.x == 150)
    // A bent stroke: the light follows the second part once the first is done.
    var bent = TraceModel(path: [Point2(x: 0, y: 0), Point2(x: 0, y: 100), Point2(x: 100, y: 100)])
    bent.press(at: Point2(x: 0, y: 0))
    for y in stride(from: 10.0, through: 100, by: 10) { bent.move(to: Point2(x: 0, y: y)) }
    for x in stride(from: 10.0, through: 100, by: 10) { bent.move(to: Point2(x: x, y: 100)) }
    #expect(bent.done && bent.lit == 1)
}
