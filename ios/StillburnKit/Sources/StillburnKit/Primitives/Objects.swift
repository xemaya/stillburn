// ObjectsView (D; architecture.md 3.12, map-look 3.10): the four objects of the warm close in a 2 x 2 grid, 18
// between rows and 34 between columns, as the web's (css .objects). Each is a 124 pt round target holding its picture
// (web/img/objects, 112 pt, brightness .86 with a dark drop shadow), bobbing 6 pt every 6 s (each 1.7 s ahead of the one
// before; still under Reduce Motion). A touch lifts it (10 up, 1.14 larger, brightness 1.04 and a warm glow, over .5 s)
// and the others go to .3; once taken they go to 0. The lift goes to the script as a pick (`stage.press(.pick)`), and
// the lifted object is kept in Drafts for Take it. Once taken, the item's `picked` names it (the script sets it at the
// take), so a frame drawn without the drafts, a walk's, shows it lifted and the others gone, as the web does.

import SwiftUI
import ImageIO
import StillburnRules
import StillburnFlow

struct ObjectsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.access) private var access
    @Environment(\.drafts) private var drafts

    var body: some View {
        if case .objects(let objects) = item.content {
            Grid(horizontalSpacing: 34, verticalSpacing: 18) {
                ForEach(0..<((objects.count + 1) / 2), id: \.self) { r in
                    GridRow {
                        ForEach([2 * r, 2 * r + 1].filter { $0 < objects.count }, id: \.self) { i in
                            object(objects[i], i)
                        }
                    }
                }
            }
        }
    }

    /// The lifted object: the touch (Drafts, live), else the take as the stage records it (`picked`). Without the
    /// second a walk's frames would show the four objects untouched after the take, where the web shows the one taken,
    /// lifted, and the others gone (`.objects.taken .obj:not(.lifted)`).
    private var lifted: Int? { drafts?.lifted[item.id] ?? item.picked }
    /// When the lift happened, for the .5 s transition: the drafts' first lift, or the has-lift flag.
    private var liftedAt: StageMS { drafts?.firstLift[item.id]?.at ?? item.flags[.hasLift] ?? item.at }

    private func object(_ o: ObjectChoice, _ i: Int) -> some View {
        let up = lifted == i ? Transition.rise(from: liftedAt, t: t, ms: Tempo.lift, curve: Ease.lift) : 0
        let bob = access.reduceMotion ? 0 : Transition.loop(start: item.at - Double(i) * 1700, t: t, period: Tempo.bob, rest: 0, peak: -6)
        return Button { lift(i) } label: {
            ObjectArt.image(o.object)
                .frame(width: 112, height: 112)
                .brightness(Transition.mix(-0.14, 0.04, up))
                .shadow(color: .black.opacity(0.55 * (1 - up)), radius: 5, y: 6 * (1 - up))
                .shadow(color: Color(red: 242 / 255, green: 226 / 255, blue: 196 / 255).opacity(0.38 * up), radius: 9)
                .scaleEffect(1 + 0.14 * up)
                .offset(y: -10 * up)
                .frame(width: 124, height: 124)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .offset(y: bob)
        .opacity(others(i))
        .accessibilityLabel(Text(verbatim: o.name))
        .accessibilityAddTraits(lifted == i ? .isSelected : [])
    }

    /// `.has-lift .obj:not(.lifted)` .3; `.taken` 0; each over .6 s.
    private func others(_ i: Int) -> Double {
        guard let k = lifted, k != i else { return 1 }
        if let taken = item.flags[.taken] { return Transition.mix(0.3, 0, Transition.rise(from: taken, t: t, ms: 600)) }
        return Transition.mix(1, 0.3, Transition.rise(from: liftedAt, t: t, ms: 600))
    }

    private func lift(_ i: Int) {
        guard let d = drafts, item.flags[.taken] == nil else { return }
        d.lifted[item.id] = i
        if d.firstLift[item.id] == nil { d.firstLift[item.id] = (index: i, at: stage.clock.now) }
        if let p = stage.prompts.last(where: { if case .take(let g) = $0.ask { return g == item.id } else { return false } }) {
            stage.press(p.id, .pick(i))
        }
    }
}

/// The objects' pictures (web/img/objects, here Resources/Art/object-<key>.png), read once.
enum ObjectArt {
    private static var cache: [WarmObject: CGImage] = [:]

    static func image(_ o: WarmObject) -> some View {
        Group {
            if let cg = cgImage(o) {
                Image(decorative: cg, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                GlyphShape(glyph: OBJECT_SVG[o]).padding(25)
            }
        }
    }

    static func cgImage(_ o: WarmObject) -> CGImage? {
        if let c = cache[o] { return c }
        let name = "object-\(o.rawValue)"
        guard let url = Bundle.module.url(forResource: name, withExtension: "png")
                ?? Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Art"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        cache[o] = img
        return img
    }
}
