// The particle layer (E; map-look 1.7 and 4.5, fx.js): flares, embers and the dots words turn into, over every
// screen. StageFrame draws it additively (`.plusLighter`) and gives it every item's frame (ItemBoundsKey), so an
// effect finds the item it was posted on.
//
// Time: the web's effects run on performance.now(), not on the paced waits, so the layer turns stage time back into
// raw time (stage ms x pace factor). Live, it steps by each frame's raw time, capped at 48 ms as fx.js caps it (about
// 21 fps: a slow frame slows the effects instead of making them jump). Under a fixed stage time (snapshots) it
// replays every running post from its own time at 60 steps a second, from a seed, so a frame is the same every run.
// Live, it takes new posts once (FXQueue.take(since:)), which blanks a dissolve's words in the queue: the words live
// only as the points sampled from them, for as long as they fly (map-look 3.19).
//
// Drawn elsewhere: the callback's scattered lights (LightsView, which holds the gesture), the knot (KnotView), the
// ring's spin (SkyRing), the plate's zoom (PlateView) and the dust (Dust).

import SwiftUI
import StillburnRules
import StillburnFlow

struct Particles: View {
    let stage: Stage
    let t: StageMS
    let frames: [Int: CGRect]
    @Environment(\.stageTime) private var source
    @State private var field = ParticleField()

    var body: some View {
        Canvas { ctx, size in
            if case .live = source {
                field.advance(stage: stage, t: t, frames: frames, size: size)
                field.draw(&ctx, t: t, factor: stage.clock.pace.factor)
            } else {
                let replay = ParticleField()
                replay.replay(stage: stage, t: t, frames: frames, size: size)
                replay.draw(&ctx, t: t, factor: stage.clock.pace.factor)
            }
        }
    }
}

/// A dot on its way from a letter to where the words go (fx.js dissolveToPoint).
struct Mote: Equatable {
    var sx: Double
    var sy: Double
    var cx: Double
    var cy: Double
    var tx: Double
    var ty: Double
    var life: Double
    var max: Double
    var color: Color

    /// fx.js easeInOut, cubic.
    static func easeInOut(_ t: Double) -> Double { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }

    /// Where it is and how it is drawn now; nil once it has arrived.
    var look: (x: Double, y: Double, r: Double, a: Double)? {
        if life < 0 { return (sx, sy, 0.9, 0.8) }
        let t = Swift.min(1, life / max)
        guard life <= max + 1e-9 else { return nil }
        let e = Mote.easeInOut(t)
        let x = (1 - e) * (1 - e) * sx + 2 * (1 - e) * e * cx + e * e * tx
        let y = (1 - e) * (1 - e) * sy + 2 * (1 - e) * e * cy + e * e * ty
        return (x, y, 1.1 + (0.6 - 1.1) * t, 0.9 + (0.5 - 0.9) * t)
    }
}

/// Everything the layer is drawing, and how it moves on. A class held in @State live; a fresh one per snapshot.
final class ParticleField {
    /// fx.js: `dt = Math.min(48, t - fx.last)`.
    static let cap = 48.0
    /// A replay steps at 60 frames a second.
    static let step = 1000.0 / 60
    static let seed: UInt64 = 0x5717_1B0E_2026_1210

    struct Lit: Equatable {
        var at: StageMS
        var p: CGPoint
        var r: Double
        var color: Color
        var ms: Double
    }

    private(set) var embers: [Ember] = []
    private(set) var motes: [Mote] = []
    private(set) var flares: [Lit] = []
    /// Lines of a dissolve waiting for their turn (the stagger between lines), in stage time.
    private var waiting: [(at: StageMS, motes: [Mote])] = []
    private var serial = 0
    private var lastT: StageMS?

    /// The steps a live frame takes: its raw time, capped.
    static func liveStep(from last: StageMS?, to t: StageMS, factor: Double) -> Double {
        guard let last else { return 0 }
        return min(cap, max(0, (t - last) * factor))
    }

    /// Live: move on by this frame's raw time (capped), then take what was posted since the last frame.
    func advance(stage: Stage, t: StageMS, frames: [Int: CGRect], size: CGSize) {
        let factor = stage.clock.pace.factor
        move(Self.liveStep(from: lastT, to: t, factor: factor), now: t)
        lastT = t
        for post in stage.fx.take(since: serial) {
            serial = max(serial, post.serial)
            spawn(post, stage: stage, frames: frames, size: size, now: t, live: true)
        }
    }

    /// A fixed stage time: every running post, from its own time, at 60 steps a second.
    func replay(stage: Stage, t: StageMS, frames: [Int: CGRect], size: CGSize) {
        let factor = stage.clock.pace.factor
        let posts = stage.fx.posted.filter { $0.at <= t }.sorted { $0.serial < $1.serial }
        guard let first = posts.first else { return }
        var now = first.at
        var i = 0
        while true {
            while i < posts.count && posts[i].at <= now + 1e-9 {
                spawn(posts[i], stage: stage, frames: frames, size: size, now: t, live: false)
                i += 1
            }
            let next = min(t, i < posts.count ? min(posts[i].at, now + Self.step / factor) : now + Self.step / factor)
            if next <= now + 1e-9 { break }
            move((next - now) * factor, now: next)
            now = next
        }
    }

    /// Moves every particle on by `dt` raw ms; lines whose turn has come start flying.
    func move(_ dt: Double, now: StageMS) {
        if !waiting.isEmpty {
            for line in waiting where line.at <= now + 1e-9 { motes.append(contentsOf: line.motes) }
            waiting.removeAll { $0.at <= now + 1e-9 }
        }
        guard dt > 0 else { return }
        var next: [Ember] = []
        next.reserveCapacity(embers.count)
        for e0 in embers {
            var e = e0
            if Embers.step(&e, dt: dt) { next.append(e) }
        }
        embers = next
        for k in motes.indices { motes[k].life += dt }
        motes.removeAll { $0.life > $0.max }
    }

    func draw(_ ctx: inout GraphicsContext, t: StageMS, factor: Double) {
        ctx.blendMode = .plusLighter
        flares.removeAll { (t - $0.at) * factor >= $0.ms }
        for f in flares { Flare.draw(&ctx, at: f.p, r: f.r, color: f.color, k: max(0, (t - f.at) * factor / f.ms)) }
        for e in embers { Embers.draw(e, in: &ctx) }
        for m in motes {
            guard let l = m.look else { continue }
            Embers.dot(&ctx, l.x, l.y, l.r, m.color, l.a)
        }
    }

    // MARK: Spawning

    private func spawn(_ post: FXPost, stage: Stage, frames: [Int: CGRect], size: CGSize, now: StageMS, live: Bool) {
        var rng = SeededRandom(seed: SeededRandom.mix(Self.seed, post.serial))
        switch post.fx {
        case .flare(let id, let use, let star, let at):
            guard let frame = frames[id] else { return }
            let p: CGPoint
            if let star, let item = stage.item(id), case .ring = item.content {
                p = RingLook.point(of: star, in: frame, rotation: RingLook.rotation(stage: stage, item: item, t: post.at))
            } else if let at = at ?? (live && use == .dust ? DustTaps.lastTouch[id] : nil) {
                // A tap on the dust: the flow's flare carries no point, so live it goes where she touched.
                p = CGPoint(x: frame.minX + at.x * frame.width, y: frame.minY + at.y * frame.height)
            } else {
                p = CGPoint(x: frame.midX, y: frame.midY)
            }
            flares.append(Lit(at: post.at, p: p, r: use.r, color: Flare.color(use), ms: use.ms))
        case .embers(let id, let count):
            guard let frame = frames[id], let item = stage.item(id) else { return }
            let p = BurnAct.level(item: item, stage: stage, at: post.at, now: now, live: live)
            embers += Embers.spawn(count, x0: frame.minX + 8, x1: frame.maxX - 8, y: frame.maxY - p * frame.height, rng: &rng)
        case .dissolve(let id, let words, let to, let at, let style):
            guard let frame = frames[id] else { return }
            let target: CGPoint
            if let to, let f = frames[to] { target = CGPoint(x: f.midX, y: f.midY) }
            else if let at { target = CGPoint(x: at.x * size.width, y: at.y * size.height) }
            else { target = CGPoint(x: frame.midX, y: frame.midY) }
            let face = DissolveFace.of(stage.item(id)?.content)
            let n = max(1, words.count)
            let band = frame.height / Double(n)
            for (k, word) in words.enumerated() where !word.isEmpty {
                let origin = CGPoint(x: frame.minX, y: frame.minY + band * Double(k))
                let pts = TextSampler.points(word, font: face.font, tracking: face.tracking,
                                             size: CGSize(width: frame.width, height: band))
                let line = pts.map { q in
                    Self.mote(from: CGPoint(x: origin.x + q.x, y: origin.y + q.y), to: target, ms: style.ms,
                              color: Flare.color(style), rng: &rng)
                }
                let due = post.at + style.stagger * Double(k)
                if due <= now + 1e-9 && k == 0 { motes += line } else { waiting.append((due, line)) }
            }
        // The light, the petals and the sheen are the leader's layers (ios-catch-up); they draw no motes here.
        case .scattered, .knot, .spin, .zoom, .dust, .appear, .flowers, .flowersAvoid, .flowersStop, .sheen:
            return
        }
    }

    /// One dot of a dissolve, drawn from the generator in the web's order: delay, duration, the curve's two numbers.
    static func mote(from p: CGPoint, to target: CGPoint, ms: Double, color: Color, rng: inout SeededRandom) -> Mote {
        let delay = rng.unit() * ms * 0.35
        let max = ms * (0.55 + rng.unit() * 0.25)
        let cx = p.x + (target.x - p.x) * 0.5 + (rng.unit() - 0.5) * 120
        let cy = Swift.min(p.y, target.y) - 40 - rng.unit() * 120
        return Mote(sx: p.x, sy: p.y, cx: cx, cy: cy, tx: target.x, ty: target.y, life: -delay, max: max, color: color)
    }
}

/// The face a dissolving item's words are set in, as the web's element has it (app.css).
struct DissolveFace {
    let font: CTFont
    let tracking: CGFloat

    static func of(_ content: Content?) -> DissolveFace {
        switch content {
        case .bigDate?: return DissolveFace(font: Typeface.mono.font(22), tracking: 22 * 0.2)          // .date-big
        case .giftWords?: return DissolveFace(font: Typeface.cormorant.font(21), tracking: 0)          // .giftline
        default: return DissolveFace(font: Typeface.cormorant.font(22), tracking: 0)
        }
    }
}
