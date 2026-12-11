// The Reply an accessibility action sends for each gesture Ask (E; architecture.md 3.12, deviation hold-a11y, R10).
// Pure, unit-tested (A11yTests). Every view that waits for a gesture registers `actionName` as an accessibility action
// that sends `reply` (`stage.answer`), so the evening can be walked with VoiceOver, as the web's buttons allow.
//
// The names are the web's own words: its aria-labels and the hints that say what to do (copy.js INVITE, TURN, MARK,
// REMEDIES, LAMP; opening.js:76), copied verbatim.

import Foundation
import StillburnFlow

nonisolated public enum A11yReplies {
    /// A breath for the action: in the "even" bucket (copy.js BREATH, 3 to 6 seconds), the middle of the five.
    public static let breathMs = 4500.0
    /// A ring let go without a turn: fx.js counts it as .6 deg/ms.
    public static let stillRing = 0.6

    /// The reply the gesture would send at its end. `releaseDeg` is where the ring stands (Reply.velocity), for `ring`.
    /// Nil for asks with plain buttons or fields, which answer through their own controls, and for `parked`.
    public static func reply(for ask: Ask, at t: StageMS, releaseDeg: Double = 0) -> Reply? {
        _ = t
        switch ask {
        case .tap: return .tap
        case .hold(_, let ms, _): return .held([ms])
        case .breath: return .breath(ms: breathMs)
        case .wipe, .eyes, .trace, .swipe, .gather, .dust: return .done
        case .ring: return .velocity(degPerMs: stillRing, releaseDeg: releaseDeg)
        case .choose, .clicked, .take, .dates, .field, .notice, .buy, .keep, .parked: return nil
        }
    }

    /// The action's English name; nil for asks with a plain button. A hold is named by what is held (`content`).
    public static func actionName(for ask: Ask, on content: Content? = nil) -> String? {
        switch ask {
        case .tap(let hint, _): return hint
        case .hold:
            switch content {
            case .seal?: return "Press and hold the seal"           // REMEDIES.seal.hint
            case .orb?: return "Press and hold the lamp"            // LAMP.tendHint
            case .knot?: return "Press and hold the centre"         // REMEDIES.untie.hint
            case .paper?: return "Press and hold the words"         // REMEDIES.burn.hint
            default: return "Press and hold"                        // INVITE.sealHint
            }
        case .breath: return "Press and hold the light"             // opening.js:76
        case .wipe: return "Wipe away the haze"                     // INVITE.wipeHint
        case .eyes: return "Touch its eyes"                         // INVITE.eyesHint
        case .ring: return "Swipe the ring"                         // TURN.hint
        case .trace: return "Trace the light, top to bottom"        // MARK.hint
        case .swipe: return "Swipe it up and away"                  // REMEDIES.sendoff.hint
        case .gather: return "Call it back"                         // clearing.js:158 aria-label
        case .dust: return "Tap lightly"                            // HOME.dustHint
        case .choose, .clicked, .take, .dates, .field, .notice, .buy, .keep, .parked: return nil
        }
    }

    /// What VoiceOver calls the thing itself (the web's aria-labels); nil where the web gives none.
    public static func label(for content: Content, ask: Ask? = nil) -> String? {
        switch content {
        case .orb(let state, _):
            if case .breath? = ask { return "The light" }           // opening.js:73
            if state == .held { return "The light" }                // the breath's orb, once pressed
            return "The lamp"                                       // lamp.js:20, clearing.js:103
        case .seal: return "Seal"                                   // glyphs.js:25
        case .plate:
            if case .eyes? = ask { return "Eye" }                   // opening.js:269
            return "Haze"                                           // opening.js:241
        case .knot: return "The knot"                               // clearing.js:87
        case .lights: return "Call it back"                         // clearing.js:158
        case .mark: return "The mark"                               // MARK.aria
        default: return nil
        }
    }
}
