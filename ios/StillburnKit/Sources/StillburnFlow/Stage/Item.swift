// One thing on screen, as data with timestamps (architecture.md 3.8). Views are functions of (stage, stage time):
// every item carries the stage times at which it appears, reveals, gains a flag and fades.

import Foundation
import Observation
import StillburnRules

@Observable public final class Item: Identifiable {
    public let id: Int
    public let region: Region
    public let at: StageMS
    /// The item's number on its screen, in order of appearance: `#<order>` in transcripts (S0).
    public let order: Int
    public internal(set) var content: Content
    /// Per sentence.
    public internal(set) var revealAt: [StageMS] = []
    /// Hints.
    public internal(set) var showAt: StageMS?
    /// Class added at.
    public internal(set) var flags: [Flag: StageMS] = [:]
    /// The chosen button's index, set when a `choose` is answered (the web's `door.open`, `card.on`).
    public internal(set) var picked: Int?
    /// Buttons set to display: none.
    public internal(set) var hidden: Set<Int> = []
    public internal(set) var fade: Fade?
    /// Created with `.fade` and shown by `.on`: buttons, notes and metas are `.fade` on some screens and not on
    /// others, so the content alone cannot say (D lead request 1). Not written in transcripts: the oracle does not
    /// write the class either (`+ button.btn "Take it"`).
    public internal(set) var fades = false
    public internal(set) var motion: [MotionRun] = []
    /// Holds, wipes, rings, traces: value + when. Unlogged: written by `Stage.press(_:_:)` (.progress events) and
    /// `Stage.setProgress(_:_:)`, from the live views or the walk policy, and set to 1 when a hold completes.
    public internal(set) var progress: StageProgress?

    init(id: Int, region: Region, at: StageMS, order: Int, content: Content) {
        self.id = id
        self.region = region
        self.at = at
        self.order = order
        self.content = content
    }

    public func button(_ i: Int) -> ButtonRef { ButtonRef(item: id, index: i) }
}

/// The web's classes, added and removed with set/unset (`<flag> #n`, `unset <flag> #n`). S0 review B6 added, from the
/// web's class inventory: has-lift and taken (the four objects), closeup (the plate), flicker and idle (the orb),
/// glint and done (the eyes), lifted (an object), tonight (a star on the ring). The 51d7779 opening: the plate is
/// `div.plate.unseen` when added, `appearing` 900 ms into its light (the card's fade and the grey's lift count from
/// it), `awake` once the light is done.
nonisolated public enum Flag: String, Sendable, Hashable {
    case on, chosen, open, lit, dim, stamped, small, gold, away, awake, quiet, out, appearing
    case hasLift = "has-lift", taken, closeup, flicker, idle, glint, done, lifted, tonight
}

nonisolated public struct Fade: Equatable, Sendable {
    public var at: StageMS
    public var ms: StageMS
    public init(at: StageMS, ms: StageMS) { self.at = at; self.ms = ms }
}

nonisolated public enum Motion: Equatable, Sendable {
    /// `spin`: the ring from its rotation at release to RingSpin's end, ease-out quart (fx.js ring().spin).
    case lift(Double), drop, spin(fromDeg: Double, toDeg: Double), zoom(to: Point2?, scale: Double), fly(Point2), fadeTo(Double)
}

nonisolated public struct MotionRun: Equatable, Sendable {
    public let motion: Motion
    public let at: StageMS
    public let ms: StageMS
    public init(motion: Motion, at: StageMS, ms: StageMS) { self.motion = motion; self.at = at; self.ms = ms }
}

/// Not `Progress`: Foundation's (R2).
nonisolated public struct StageProgress: Equatable, Sendable {
    public var value: Double
    public var at: StageMS
    public init(value: Double, at: StageMS) { self.value = value; self.at = at }
}
