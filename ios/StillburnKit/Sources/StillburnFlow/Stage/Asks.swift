// What the stage waits for, and the answers (architecture.md 3.9). Changes only through the lead.
// Live, views call `stage.answer(_:_:)`; headless, the walk policy does, at the dwell times of 5.1. What happens
// during a gesture, before its answer, goes to `stage.press(_:_:)` as GestureEvents (S0 review: the gesture channel).

import Foundation
import StillburnRules

nonisolated public struct PromptID: Hashable, Sendable {
    public let raw: Int
    public init(raw: Int) { self.raw = raw }
}

nonisolated public struct Prompt: Identifiable, Equatable, Sendable {
    public let id: PromptID
    public let ask: Ask
    public let at: StageMS
    public let armAt: StageMS
    /// Posted inside a sheet (keeping.js views); the main script's prompt waits under it.
    public let sheet: Bool
    /// For `choose`: the buttons offered, in order (they may sit in different items) (S0).
    public let buttons: [ButtonRef]
    /// For `choose`: the value each button resolves with, as a walk names it (a JS key such as `love`) (S0).
    public let values: [String]

    public init(id: PromptID, ask: Ask, at: StageMS, armAt: StageMS, sheet: Bool, buttons: [ButtonRef] = [], values: [String] = []) {
        self.id = id; self.ask = ask; self.at = at; self.armAt = armAt; self.sheet = sheet; self.buttons = buttons; self.values = values
    }
}

nonisolated public enum Ask: Equatable, Sendable {
    case tap(hint: String, delay: StageMS)
    case choose(item: Int, labels: [String])
    case clicked(item: Int, label: String)
    case hold(item: Int, ms: Double, accumulate: Bool)
    case breath(orb: Int)
    case take(grid: Int)
    case dates(item: Int)
    case field(item: Int, maxLength: Int)
    case notice(item: Int)
    case wipe(plate: Int, need: Double)
    case eyes(plate: Int, count: Int)
    case ring(item: Int)
    case trace(mark: Int)
    case swipe(item: Int, past: Double)
    case gather(item: Int, ms: Double)
    case buy(packs: Int)
    case keep(mark: Int)
    /// home.js dustOn on the main screen's card when the dust is thick (dust.js level 2 and up, 51d7779), which holds
    /// tonight's line back until it is cleared. Each tap's fall comes first as `.progress(p)`, p the share of the specks
    /// fallen so far (a tap knocks off the loosest 1/tapsLeft of those still resting, max(1, level) taps in all), and
    /// the main screen posts that tap's flare on the card; the reply is `.done` once every speck has fallen (the field's
    /// `done`), written "dust". A few specks (level 1) ask nothing: they fall by themselves 5 s after the card is up
    /// (C, catch-up).
    case dust(card: Int, level: Int)
    case parked

    /// The kind's name, as walk files and policy errors write it (S0).
    public var kind: String {
        switch self {
        case .tap: return "tap"
        case .choose: return "choose"
        case .clicked: return "clicked"
        case .hold: return "hold"
        case .breath: return "breath"
        case .take: return "take"
        case .dates: return "dates"
        case .field: return "text"
        case .notice: return "notice"
        case .wipe: return "wipe"
        case .eyes: return "eyes"
        case .ring: return "ring"
        case .trace: return "trace"
        case .swipe: return "swipe"
        case .gather: return "gather"
        case .buy: return "buy"
        case .keep: return "keep"
        case .dust: return "dust"
        case .parked: return "parked"
        }
    }

    /// The item the prompt belongs to, if any (views find their prompt by it).
    public var item: Int? {
        switch self {
        case .choose(let i, _), .clicked(let i, _), .hold(let i, _, _), .breath(let i), .take(let i), .dates(let i),
             .field(let i, _), .notice(let i), .wipe(let i, _), .eyes(let i, _), .ring(let i), .trace(let i),
             .swipe(let i, _), .gather(let i, _), .buy(let i), .keep(let i), .dust(let i, _):
            return i
        case .tap, .parked:
            return nil
        }
    }
}

nonisolated public enum Reply: Equatable, Sendable {
    case tap
    case index(Int)
    /// Press lengths, raw ms.
    case held([Double])
    case breath(ms: Double)
    case take(object: WarmObject, first: WarmObject?, ms: Double)
    case dates(DayKey)
    /// nil: "None of these" or skipped.
    case text(String?)
    case notice(ai: Bool, health: Bool)
    case done
    /// The ring let go: the speed, and the ring's rotation at that moment (fx.js `rot`), which RingSpin needs (S0 review E6).
    case velocity(degPerMs: Double, releaseDeg: Double)
    case bought(BuyOutcome)
    case kept(Bool)
}

/// What happens during a gesture, before its reply (S0 review: the gesture channel). Views send these live and the
/// walk policy sends them headless, both through `Stage.press(_:_:)`; the script reacts in the handlers it gave
/// `hold` or `ask`, as the web's pointer listeners do. None is logged by itself: only what a handler changes is.
nonisolated public enum GestureEvent: Equatable, Sendable {
    /// pointerdown on the prompt's item (ui.js hold `onDown`; the breath's press; sendoff's grab).
    case down
    /// pointerup or pointercancel before the gesture is done (ui.js hold `onUp`).
    case up
    /// How far along, 0...1: held / ms for a hold, the share wiped, traced or gathered. Also put on the item's
    /// `progress`, unlogged, for the views and the snapshots.
    case progress(Double)
    /// One part of the gesture chosen: the object lifted (take), the eye touched (eyes), by index.
    case pick(Int)
}
