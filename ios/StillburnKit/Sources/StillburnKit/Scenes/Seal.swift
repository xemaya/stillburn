// SealView (E; architecture.md 3.12, map-look 3.9): the guardian's seal. The rough cinnabar rings and disc are the
// web's own SVG rendered to pictures (Resources/Art); the progress ring and the syllable are drawn here, the syllable
// placed by its ink (CentredGlyph). Held, it fills its ring with the hold's progress; stamped, the disc fills in
// (.12 s), the syllable turns to paper (.2 s) and the seal lands: 1.18 -> .94 -> 1 over .55 s.
//
// What it reads: the content (bija, small, vow, held, stamped) and the item's progress (the hold). `stamped` is the
// view's state and carries no time: the stamp is the stamp flare the flow posts with it (SealLook.stamp). `held` is
// clearing.js's bare holder, drawn as the seal itself; in the clearing's seal act the seal flies onto the paper above
// it (SealAct): the flights layer (or, on a stage without one, PaperView) draws it on its way and where it lands, and
// it hides here. The vow's seal is the orb's (`.orb(_, vowSeal:)`, drawn by OrbView); a vow seal staged as an item of
// its own is drawn in its place, unseen until stamped. Every other seal is glyphs.js seal(). Answers `hold`.

import SwiftUI
import StillburnFlow

struct SealView: View, GestureScene {
    static let gestures = ["hold"]

    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        let spec = SealLook.spec(item)
        let box = spec.small ? SealLook.smallBox : SealLook.box
        let stamp = SealLook.stamp(of: item, stage: stage)
        let shown = spec.vow ? SealLook.vowOpacity(stamp, t: t) : SealAct.flightStart(seal: item, stage: stage, t: t) == nil ? 1 : 0
        SealFace(spec: spec, box: box, progress: item.progress?.value ?? 0, stamp: stamp, t: t)
            .frame(width: box, height: box)
            .opacity(shown)
            .holdGesture(stage: stage, item: item)
            .gestureAccess(stage: stage, item: item, t: t)
    }
}

/// The seal itself, at a stage time: rings, disc, progress ring and syllable.
struct SealFace: View {
    let spec: SealSpec
    let box: Double
    let progress: Double
    /// When it was stamped (SealLook.stamp); nil while it is not.
    let stamp: SealLook.Stamp?
    let t: StageMS
    @Environment(\.displayScale) private var scale

    var body: some View {
        let stamped = stamp?.done(t) ?? false
        let unit = box / 120
        ZStack {
            if let disc = Art.image("seal-disc", scale: scale) {
                disc.resizable().frame(width: box, height: box)
                    .opacity(0.94 * SealLook.turned(stamp, t: t, ms: 120))
            }
            if let rings = Art.image("seal-rings", scale: scale) {
                rings.resizable().frame(width: box, height: box)
            }
            if !stamped && progress > 0 {
                Circle()
                    .trim(from: 0, to: min(1, progress))
                    .stroke(Palette.pearl.opacity(0.7), style: StrokeStyle(lineWidth: 1.2 * unit, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 126 * unit, height: 126 * unit)
            }
            CentredGlyph(text: spec.bija, size: SealLook.glyphSize(box), color: SealLook.glyphColor(stamp, t: t))
                .frame(width: box, height: box)
        }
        .scaleEffect(SealLook.stampScale(t: t, from: stamp?.land))
    }
}

enum SealLook {
    static let box = 134.0
    static let smallBox = 64.0

    static func spec(_ item: Item) -> SealSpec {
        if case .seal(let s) = item.content { return s }
        return SealSpec(bija: "")
    }

    /// When a seal was stamped. `at`: the disc fills in and the syllable turns to paper (CSS transitions) from here;
    /// nil when it was stamped before it was put up, or so long ago that only its rest is left. `land`: the stamp's
    /// landing (app.css `stamp`, a CSS animation, which also runs as a stamped seal is put up) runs from here.
    struct Stamp: Equatable {
        var at: StageMS?
        var land: StageMS

        /// Stamped by `t`.
        func done(_ t: StageMS) -> Bool { at.map { t >= $0 } ?? true }
    }

    /// The flares the web lights as it stamps a seal.
    static let stampFlares: Set<FlareUse> = [.stampSeal, .stampMatter, .stampVow]

    /// When the seal `spec` was stamped, nil while it is not. `stamped` carries no time (the oracle never writes it),
    /// but the web flares as it stamps at every call site (opening.js:335-337, asking.js:212-214, clearing.js:79-80,
    /// lamp.js:201-202), so the stamp is the latest stamp flare on `on` (the seal's item, the orb it sits in, the paper
    /// it stamps). With none in the queue it was made stamped (asking.js:268, lamp.js:240), and lands as it is put up
    /// at `made`; or it was stamped long enough ago that its flare, which outlives the stamp, has gone.
    static func stamp(_ spec: SealSpec, stage: Stage, on items: [Int], made: StageMS) -> Stamp? {
        guard spec.stamped else { return nil }
        var flare: StageMS?
        for post in stage.fx.posted {
            guard case .flare(let i, let use, _, _) = post.fx, items.contains(i), stampFlares.contains(use) else { continue }
            flare = max(flare ?? post.at, post.at)
        }
        if let flare { return Stamp(at: flare, land: flare) }
        return Stamp(at: nil, land: made)
    }

    /// The stamp of the seal on `seal`: its flare is on the seal, or on the paper it stamps in the seal act.
    static func stamp(of seal: Item, stage: Stage) -> Stamp? {
        let paper = SealAct.paper(before: seal, stage: stage)
        return stamp(spec(seal), stage: stage, on: [seal.id] + (paper.map { [$0.id] } ?? []), made: seal.at)
    }

    /// How far a stamped seal's transition of `ms` has gone at `t`: 0 before the stamp, 1 for one stamped before it
    /// was put up (a transition does not run as an element is put up).
    static func turned(_ stamp: Stamp?, t: StageMS, ms: StageMS) -> Double {
        guard let stamp else { return 0 }
        guard let at = stamp.at else { return 1 }
        return Ease.css(Since.k(t, from: at, ms: ms))
    }

    /// lamp.js's vow seal: unseen until stamped, then shown over .4 s (`.vow-seal .seal`, `transition: opacity .4s`).
    static func vowOpacity(_ stamp: Stamp?, t: StageMS) -> Double { turned(stamp, t: t, ms: 400) }

    /// The syllable's size in a seal of `box` points: 46, 22 small, 15 in a plan row.
    static func glyphSize(_ box: Double) -> Double { box >= 100 ? 46 : box >= 60 ? 22 : 15 }

    /// app.css `stamp`: 1.18 -> .94 at 60 % -> 1 over 550 ms, each part on cubic-bezier(.3, 1.6, .5, 1).
    static func stampScale(t: StageMS, from: StageMS?) -> Double {
        guard let from, t >= from else { return 1 }
        let x = (t - from) / 550
        if x >= 1 { return 1 }
        if x < 0.6 { return 1.18 + (0.94 - 1.18) * Ease.bezier(0.3, 1.6, 0.5, 1, x / 0.6) }
        return 0.94 + (1 - 0.94) * Ease.bezier(0.3, 1.6, 0.5, 1, (x - 0.6) / 0.4)
    }

    /// Cinnabar, turning to paper over .2 s once stamped.
    static func glyphColor(_ stamp: Stamp?, t: StageMS) -> Color {
        Palette.mix(Palette.cinnabar, Palette.paper, turned(stamp, t: t, ms: 200))
    }
}
