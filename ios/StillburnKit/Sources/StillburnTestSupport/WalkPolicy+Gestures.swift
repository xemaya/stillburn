// The gesture answers (B; architecture.md 5.1), the same times as ios/tools/walk/policy/index.mjs: change one, change
// the other. Each returns its timed steps: the events the web's pointer listeners would see (a press at +600, presses
// 500 ms apart, the hold's frames, a pick per lifted object or touched eye), then the reply, at the frame where the web
// resolves (S0 review SF1). `buy` is the runner's (S0 review C2).
//
//   hold      first press at posted + 600; presses as given (default one of ms + 50); 500 ms between presses. Frames
//             come 16 ms after the press and each 16 ms after: held grows 16 a frame (ui.js tick), the progress is
//             held / ms, and the reply is the frame where it reaches 1. A release resets held unless accumulating; a
//             frame due at the same ms as a release never comes (the release was asked for first).
//   breath    press at posted + 600, released `ms` later (the reply)
//   take      a pick every 1200 ms from posted (`first`, if it differs, then `object`); "Take it" 1200 after the last
//   dates     posted + 1500                           notice: posted + 1200
//   eyes      the eyes in order, at posted + 1200, then 900 apart; the reply with the last
//   wipe      the share cleared is k / 40 after k moves (a move each frame from posted + 600), read every 6th move: done
//             at the first read >= need, and the haze answers 900 ms after
//   ring      let go at posted + 1000 at the walk's speed, from the rotation the ring rests at (her star at the top)
//   swipe     down at posted + 600, then up 10 px a frame: away at the first move past `past` px
//   dust      max(1, level) taps on the card, at posted + 900 and then 600 apart, each a progress of the share fallen
//             (dust.js knocks off ceil(resting / tapsLeft) of the specks still resting); done 600 after the last tap
//
// The back half's gestures, as policy/back.mjs (stream C) times them:
//
//   trace     down at posted + 600, a twelfth of the stroke a frame (the progress): lit at the 12th move (+792)
//   gather    down at posted + 600, held on the frames until `ms`: press + 16 * ceil(ms / 16). The lights are not all
//             home then: a progress of 0 at the first frame, so the script waits its 1500 as the web does
//   keep      posted + 1200
//   hold      of no length (the lamp's touch): done at the press, with the press planned (`hold 50`)

import Foundation
import StillburnRules
import StillburnFlow

extension WalkPolicy {
    /// The oracle's frame: requestAnimationFrame calls back 16 ms after it was asked (clock.mjs FRAME_MS).
    static let frameMS: StageMS = 16

    static func gesture(_ p: Prompt, answer: WalkAnswer, stage: Stage) throws -> [WalkStep] {
        switch (p.ask, answer) {
        case (.hold(_, let ms, let accumulate), .hold(let given)):
            return try holdSteps(p, ms: ms, accumulate: accumulate, presses: given ?? [ms + 50])

        case (.breath, .breath(let ms)):
            let down = p.at + 600
            return [.event(.down, at: down), .reply(.breath(ms: ms), at: down + ms)]

        case (.take, .take(let object, let first)):
            // opening.js take(): the four objects, in this order.
            let keys: [WarmObject] = [.lamp, .key, .thread, .paper]
            let picks = first.map { $0 == object ? [object] : [$0, object] } ?? [object]
            var out: [WalkStep] = []
            for (i, k) in picks.enumerated() {
                guard let at = keys.firstIndex(of: k) else { throw WalkPolicyError.notOffered(k.rawValue, offered: keys.map(\.rawValue)) }
                out.append(.event(.pick(at), at: p.at + 1200 * StageMS(i + 1)))
            }
            // The web times the first lift from when the objects come on, which is when the prompt is posted.
            out.append(.reply(.take(object: object, first: picks[0], ms: 1200), at: p.at + 1200 * StageMS(picks.count + 1)))
            return out

        case (.dates, .dates(let day)):
            return [.reply(.dates(day), at: p.at + 1500)]

        case (.notice, .notice(let ai, let health)):
            return [.reply(.notice(ai: ai, health: health), at: p.at + 1200)]

        case (.eyes(_, let count), .eyes):
            guard count > 0 else { throw WalkPolicyError.badSteps("eyes") }
            var out = (0..<count).map { i in WalkStep.event(.pick(i), at: p.at + 1200 + 900 * StageMS(i)) }
            out.append(.reply(.done, at: p.at + 1200 + 900 * StageMS(count - 1)))
            return out

        case (.wipe(_, let need), .wipe):
            return [.reply(.done, at: p.at + 600 + frameMS * StageMS(try wipeMoves(need)) + 900)]

        case (.ring(let item), .ring(let speed)):
            return [.reply(.velocity(degPerMs: speed, releaseDeg: restingDeg(of: item, on: stage)), at: p.at + 1000)]

        case (.swipe(_, let past), .swipe):
            // clearing.js sendoff: away once the paper is dragged more than `past` px up, 10 px a frame.
            let moves = StageMS(Int((past / 10).rounded(.down)) + 1)
            return [.event(.down, at: p.at + 600), .reply(.done, at: p.at + 600 + frameMS * moves)]

        case (.trace, .trace):
            let down = p.at + 600
            let moves = (1..<12).map { k in WalkStep.event(.progress(Double(k) / 12), at: down + frameMS * Double(k)) }
            return [.event(.down, at: down)] + moves + [.reply(.done, at: down + frameMS * 12)]

        case (.gather(_, let ms), .gather):
            let down = p.at + 600
            return [.event(.down, at: down), .event(.progress(0), at: down + frameMS),
                    .reply(.done, at: down + max(frameMS, frameMS * (ms / frameMS).rounded(.up)))]

        case (.keep, .keep(let kept)):
            return [.reply(.kept(kept), at: p.at + 1200)]

        case (.dust(_, let level), .dust):
            let shares = dustShares(level)
            var out = shares.indices.map { k in WalkStep.event(.progress(shares[k]), at: p.at + 900 + 600 * StageMS(k)) }
            out.append(.reply(.done, at: p.at + 900 + 600 * StageMS(shares.count)))
            return out

        default:
            throw WalkPolicyError.notPorted(p.ask.kind)
        }
    }

    /// dust.js COUNT: the specks on the card at each level.
    static let dustCount = [0, 22, 120, 340]

    /// dust.js: the share of the specks fallen after each of max(1, level) taps, each knocking off ceil(resting /
    /// tapsLeft) of those still resting, so the last tap clears the card.
    static func dustShares(_ level: Int) -> [Double] {
        let total = dustCount[min(max(level, 0), dustCount.count - 1)]
        var resting = total
        var out: [Double] = []
        for left in stride(from: max(1, level), to: 0, by: -1) {
            resting -= Int((Double(resting) / Double(left)).rounded(.up))
            out.append(total > 0 ? Double(total - resting) / Double(total) : 1)
        }
        return out
    }

    /// ui.js hold on the oracle's frames: the presses, the progress at each frame, and the reply at the frame where
    /// the time held reaches `ms`. The reply carries every press planned, as walk.mjs logs them.
    static func holdSteps(_ p: Prompt, ms: Double, accumulate: Bool, presses: [Double]) throws -> [WalkStep] {
        // A hold of no length resolves at the press (back.mjs: the lamp's touch).
        if ms <= 0, !presses.isEmpty { return [.event(.down, at: p.at + 600), .reply(.held(presses), at: p.at + 600)] }
        var out: [WalkStep] = []
        var held: Double = 0
        var t = p.at + 600
        for len in presses {
            let down = t
            out.append(.event(.down, at: down))
            var k: Double = 1
            while frameMS * k < len {
                held += frameMS
                let progress = min(1, held / ms)
                if progress >= 1 {
                    out.append(.reply(.held(presses), at: down + frameMS * k))
                    return out
                }
                out.append(.event(.progress(progress), at: down + frameMS * k))
                k += 1
            }
            out.append(.event(.up, at: down + len))
            if !accumulate { held = 0 }
            t = down + len + 500
        }
        // Never held long enough: the walk file asks for less than the hold needs.
        throw WalkPolicyError.badSteps("hold")
    }

    /// The wipe's last move: the first sixth move whose share k / 40 reaches `need` (policy/index.mjs wipeMoves).
    static func wipeMoves(_ need: Double) throws -> Int {
        for k in stride(from: 6, through: 600, by: 6) where Double(k) / 40 >= need { return k }
        throw WalkPolicyError.badSteps("wipe")
    }

    /// The rotation the ring rests at before she turns it: her star at the top (fx.js angleFor, `-i * 360 / 27`).
    static func restingDeg(of item: Int, on stage: Stage) -> Double {
        guard case .ring(let spec)? = stage.item(item)?.content, spec.natal != 0 else { return 0 }
        return -Double(spec.natal) * (360.0 / 27.0)
    }
}
