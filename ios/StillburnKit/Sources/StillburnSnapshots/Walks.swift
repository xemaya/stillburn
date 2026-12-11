// Walk frames (D; architecture.md 6 States): each walk runs in its world (WalkWorld: a web walk on its tape, an ios
// walk on FakeServer, the App Store from the walk's `buy` answers), and the runner's checkpoint hook renders the stage
// at every prompt at rest (arm + 400 ms), at the moment of answering, and at the walk file's named checkpoints, at
// each size and variant asked for. A walk that stops short (its scripts not ported yet) is drawn as far as it gets,
// and its outcome reported.

import Foundation
import StillburnRules
import StillburnFlow
import StillburnKit
import StillburnTestSupport
import StillburnWire

struct WalkFrame {
    let index: Int
    let name: String
    let t: StageMS
    let frames: [String: [Variant: Frame]]   // size -> variant -> frame
}

enum WalkShots {
    /// The walks to draw: "all", or ids separated by commas.
    static func walks(_ spec: String) -> [Walk] {
        if spec == "all" { return (try? Walk.all()) ?? [] }
        return spec.split(separator: ",").compactMap { try? Walk.load(String($0)) }
    }

    /// The prompt's ask as a file-name word: `choose`, `tap`, `hold` ...
    static func askName(_ a: Ask) -> String {
        let s = String(describing: a)
        return String(s.prefix { $0.isLetter })
    }

    static func run(_ walk: Walk, sizes: [PhoneSize], variants: [Variant], scale: Double) async -> (frames: [WalkFrame], outcome: WalkOutcome) {
        let runner = WalkWorld.runner(for: walk)
        // The hook captures the clock, not the runner: a runner holding a closure that holds the runner kept every
        // walk's stage and frames alive, and after some 2,000 frames the PNG writes failed (B's request 1, 2026-12-11).
        let clock = runner.clock
        var out: [WalkFrame] = []
        runner.checkpoint = { prompt, stage, moment in
            let t = clock.now
            let name: String
            switch moment {
            case .settled: name = askName(prompt.ask)
            case .answering: name = askName(prompt.ask) + "-answer"
            case .named(let n): name = n
            }
            var bySize: [String: [Variant: Frame]] = [:]
            for size in sizes {
                var byVariant: [Variant: Frame] = [:]
                for v in variants {
                    if let f = Renderer.render(stage, at: t, size: size.metrics, variant: v, scale: scale) { byVariant[v] = f }
                }
                bySize[size.name] = byVariant
            }
            out.append(WalkFrame(index: out.count + 1, name: name, t: t, frames: bySize))
        }
        let result = await runner.run()
        runner.checkpoint = nil
        return (out, result.outcome)
    }
}
