// SealView (E; architecture.md 3.12, map-look 3.9): the guardian's seal. The rough cinnabar rings and disc are the
// web's own SVG rendered to pictures (Resources/Art); the progress ring and the syllable are drawn here, the syllable
// placed by its ink (CentredGlyph). Held, it fills its ring with the hold's progress; stamped, the disc fills in
// (.12 s), the syllable turns to paper (.2 s) and the seal lands: 1.18 -> .94 -> 1 over .55 s.
//
// What it reads: the content (bija, small), the item's progress (the hold), `stamped` and its time. In the clearing's
// seal act it flies onto the paper above it (SealAct): PaperView draws it there, and it hides here. A small seal on a
// screen with a lamp is the vow's seal (lamp.js .vow-seal), drawn over the lamp by OrbView. Answers `hold`.

import SwiftUI
import StillburnFlow

struct SealView: View, GestureScene {
    static let gestures = ["hold"]

    let stage: Stage
    let item: Item
    let t: StageMS

    var body: some View {
        let spec = SealLook.spec(item)
        if spec.small && SealLook.overLamp(stage: stage, seal: item) {
            EmptyView()
        } else {
            let box = spec.small ? SealLook.smallBox : SealLook.box
            SealFace(spec: spec, box: box, progress: item.progress?.value ?? 0, stampedAt: item.flags[.stamped], t: t)
                .frame(width: box, height: box)
                .opacity(SealAct.flightStart(seal: item, stage: stage, t: t) == nil ? 1 : 0)
                .holdGesture(stage: stage, item: item)
                .gestureAccess(stage: stage, item: item, t: t)
        }
    }
}

/// The seal itself, at a stage time: rings, disc, progress ring and syllable.
struct SealFace: View {
    let spec: SealSpec
    let box: Double
    let progress: Double
    let stampedAt: StageMS?
    let t: StageMS
    @Environment(\.displayScale) private var scale

    var body: some View {
        let stamped = stampedAt.map { t >= $0 } ?? false
        let unit = box / 120
        ZStack {
            if let disc = Art.image("seal-disc", scale: scale) {
                disc.resizable().frame(width: box, height: box)
                    .opacity(0.94 * Ease.css(Since.k(t, from: stampedAt, ms: 120)))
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
            CentredGlyph(text: spec.bija, size: SealLook.glyphSize(box), color: SealLook.glyphColor(t: t, stampedAt: stampedAt))
                .frame(width: box, height: box)
        }
        .scaleEffect(SealLook.stampScale(t: t, from: stampedAt))
    }
}

enum SealLook {
    static let box = 134.0
    static let smallBox = 64.0

    static func spec(_ item: Item) -> SealSpec {
        if case .seal(let s) = item.content { return s }
        return SealSpec(bija: "")
    }

    /// The syllable's size in a seal of `box` points: 46, 22 small, 15 in a plan row.
    static func glyphSize(_ box: Double) -> Double { box >= 100 ? 46 : box >= 60 ? 22 : 15 }

    /// The vow's seal: a small seal on a screen with a lamp.
    static func overLamp(stage: Stage, seal: Item) -> Bool {
        SceneScreen.other(stage, seal) { if case .orb = $0 { return true } else { return false } } != nil
    }

    /// app.css `stamp`: 1.18 -> .94 at 60 % -> 1 over 550 ms, each part on cubic-bezier(.3, 1.6, .5, 1).
    static func stampScale(t: StageMS, from: StageMS?) -> Double {
        guard let from, t >= from else { return 1 }
        let x = (t - from) / 550
        if x >= 1 { return 1 }
        if x < 0.6 { return 1.18 + (0.94 - 1.18) * Ease.bezier(0.3, 1.6, 0.5, 1, x / 0.6) }
        return 0.94 + (1 - 0.94) * Ease.bezier(0.3, 1.6, 0.5, 1, (x - 0.6) / 0.4)
    }

    /// Cinnabar, turning to paper over .2 s once stamped.
    static func glyphColor(t: StageMS, stampedAt: StageMS?) -> Color {
        Mix.color(0xC8372D, 0xF3EFE6, Ease.css(Since.k(t, from: stampedAt, ms: 200)))
    }
}
