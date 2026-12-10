// Holds against ui.js hold() (E; architecture.md 9.6): ios/tools/vectors/hold.json is the web's hold run under node,
// its pointer events at raw ms and its animation frames every 16 ms. A plain hold starts again when let go; an
// accumulating one (the burn, the knot, the call back) keeps what was held.

import Foundation
import Testing
@testable import StillburnKit

private struct HoldFile: Decodable {
    struct Case: Decodable {
        let name: String
        let ms: Double
        let accumulate: Bool
        let events: [[Event]]
        let frame: Double
        let reports: [[Double]]
        let doneAt: Double?
    }
    enum Event: Decodable {
        case kind(String), time(Double)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { self = .kind(s) } else { self = .time(try c.decode(Double.self)) }
        }
    }
    let cases: [Case]
}

/// Plays a case as the web's page did: at each 16 ms frame, the events due by then, then the frame.
private func play(_ c: HoldFile.Case) -> (reports: [(Double, Double)], doneAt: Double?) {
    var hold = HoldTracker(ms: c.ms, accumulate: c.accumulate)
    let events: [(String, Double)] = c.events.compactMap { e in
        guard case .kind(let k)? = e.first, case .time(let t)? = e.last else { return nil }
        return (k, t)
    }
    var reports: [(Double, Double)] = []
    var doneAt: Double?
    var e = 0
    let end = (events.last?.1 ?? 0) + 200
    var t = 0.0
    while t <= end {
        while e < events.count && events[e].1 <= t {
            let (kind, at) = events[e]
            if kind == "down" {
                hold.press(at: at)
            } else if hold.down {
                hold.release(at: at)
                if !c.accumulate { reports.append((at, 0)) }
            }
            e += 1
        }
        if hold.down {
            let p = hold.tick(at: t)
            reports.append((t, p))
            if hold.complete && doneAt == nil {
                doneAt = t
                reports.append((t, 1))
            }
        }
        t += c.frame
    }
    return (reports, doneAt)
}

@Test func holdsAccumulateAndResetAsTheWebsDo() throws {
    let file = try Vectors.load("hold.json", as: HoldFile.self)
    #expect(file.cases.count >= 5)
    for c in file.cases {
        let run = play(c)
        #expect(run.doneAt == c.doneAt, "\(c.name): done at \(String(describing: run.doneAt)) vs \(String(describing: c.doneAt))")
        // Every report the web kept is one this tracker made at the same moment, with the same value.
        for r in c.reports {
            let mine = run.reports.filter { abs($0.0 - r[0]) < 1e-9 }.map(\.1)
            #expect(mine.contains { abs($0 - r[1]) < 1e-9 }, "\(c.name) at \(r[0]): \(mine) vs \(r[1])")
        }
    }
}

@Test func aPlainHoldStartsAgainAndAnAccumulatingOneKeepsWhatWasHeld() {
    var plain = HoldTracker(ms: 900, accumulate: false)
    plain.press(at: 0)
    plain.tick(at: 400)
    plain.release(at: 400)
    #expect(plain.progress(at: 500) == 0 && !plain.complete)
    var burn = HoldTracker(ms: 2800, accumulate: true)
    burn.press(at: 0)
    burn.tick(at: 1400)
    burn.release(at: 1400)
    #expect(burn.progress(at: 3000) == 0.5)
    burn.press(at: 3000)
    #expect(abs(burn.progress(at: 3700) - 0.75) < 1e-12, "between frames the progress runs on")
    burn.tick(at: 4400)
    #expect(burn.complete && burn.progress(at: 9999) == 1)
    #expect(burn.presses == [1400, 1400])
    // Once complete, nothing more happens.
    burn.press(at: 5000)
    burn.release(at: 5100)
    #expect(burn.complete && burn.presses.count == 2)
    // ?fast: the press is the whole hold.
    var fast = HoldTracker(ms: 2400, accumulate: true)
    fast.finishOnPress(at: 10)
    #expect(fast.complete && fast.progress(at: 10) == 1)
}
