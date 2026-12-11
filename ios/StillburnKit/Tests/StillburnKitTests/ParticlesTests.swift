// The effect layers and the acts (E; architecture.md 3.12, map-look 1.7, 3.15, 4.4, 4.5): particles are the same for
// the same seed; a slow frame moves them on 48 ms at most; Reduce Motion holds the dust, the grain and the orbs still
// and spins the ring in 600 ms; and every act is rendered at its start, halfway and its end into the ignored
// ios/.snapshots/latest/acts/ (<act>-0.png, -50.png, -100.png), which the snapshot gallery lists and checks.

import Testing
import SwiftUI
import Foundation
import ImageIO
@testable import StillburnKit
import StillburnRules
import StillburnFlow

// MARK: Helpers

/// Where E's frames go: ios/.snapshots/latest/acts/ (git-ignored). `swift test` runs before the snapshots in test.sh,
/// and StillburnSnapshots lists and checks what it finds there beside the catalogue (it never clears the folder).
enum FrameFiles {
    static let folder = Vectors.folder.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(".snapshots/latest/acts")

    static func write(_ png: Data, _ name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try png.write(to: folder.appendingPathComponent(name))
    }

    static func png(_ img: CGImage) -> Data? {
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out as CFMutableData, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, img, nil)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
}

/// A stage on a virtual clock with one screen, for driving an act by hand as the flow would.
@MainActor
final class ActRig {
    let clock: VirtualClock
    let stage: Stage
    private(set) var screen: Screen?

    init(pace: Pace = .normal) {
        clock = VirtualClock(pace: pace)
        stage = Stage(clock: clock, record: false)
    }

    func open(_ kind: ScreenKind = .centred) async throws {
        screen = try await stage.screen(kind)
    }

    @discardableResult
    func add(_ c: Content) -> Item {
        stage.add(screen!.main, c)
    }

    /// Moves the clock on to `t`, waking what is due on the way.
    func at(_ t: StageMS) {
        clock.schedule(at: t) {}
        while clock.now < t, clock.advance() {}
    }

    /// The prompt the flow has opened on `item`.
    func prompt(on item: Item) async throws -> Prompt {
        for _ in 0..<500 {
            if let p = stage.prompt(for: item) { return p }
            await Task.yield()
        }
        throw RigError.noPrompt
    }

    /// The whole stage at stage time `t`, as the snapshots draw it (StageFrame's layers, the flights layer among them).
    func render(at t: StageMS, metrics: Metrics = .pro, reduce: Bool = false) -> CGImage? {
        let view = StageView(stage: stage)
            .environment(\.stageTime, .fixed(t))
            .environment(\.metrics, metrics)
            .environment(\.renderMode, .snapshot)
            .environment(\.access, Access(reduceMotion: reduce))
            .frame(width: metrics.width, height: metrics.height)
        let r = ImageRenderer(content: view)
        r.scale = 2
        return r.cgImage
    }

    /// Renders now and writes `<name>.png`; returns the pixels. Each frame must draw something: it differs from an
    /// empty stage at the same time (the same ground, dust and grain).
    func frame(_ name: String) throws -> PixelGrid {
        let img = try #require(render(at: clock.now))
        let png = try #require(FrameFiles.png(img))
        try FrameFiles.write(png, name + ".png")
        let px = try #require(PixelGrid(img))
        let empty = ActRig(pace: clock.pace).render(at: clock.now).flatMap(PixelGrid.init)
        #expect(empty != nil && px.sha256 != empty?.sha256, "\(name) draws nothing over the ground")
        return px
    }

    enum RigError: Error { case noPrompt }
}

extension PixelGrid {
    /// How many pixels differ from `o`'s by more than `by` in some channel (soft edges moved by a fraction of a
    /// pixel stay under it).
    func differing(from o: PixelGrid, by: Int = 48) -> Int {
        guard width == o.width, height == o.height else { return width * height }
        var n = 0
        for i in stride(from: 0, to: bytes.count, by: 4) {
            for c in 0..<3 where abs(Int(bytes[i + c]) - Int(o.bytes[i + c])) > by {
                n += 1
                break
            }
        }
        return n
    }
}

/// An act's three frames show it moving on.
private func expectProgress(_ frames: [PixelGrid], _ act: String) {
    #expect(frames.count == 3, "\(act)")
    #expect(Set(frames.map(\.sha256)).count == frames.count, "\(act): its frames must differ")
}

// MARK: Effects

@Test func theSameSeedGivesTheSameParticles() async throws {
    var a = SeededRandom(seed: 9)
    var b = SeededRandom(seed: 9)
    var c = SeededRandom(seed: 10)
    let one = Embers.spawn(5, x0: 40, x1: 360, y: 500, rng: &a)
    #expect(one == Embers.spawn(5, x0: 40, x1: 360, y: 500, rng: &b))
    #expect(one != Embers.spawn(5, x0: 40, x1: 360, y: 500, rng: &c))

    let sc = ActRig()
    try await sc.open()
    let paper = sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    let gift = sc.add(.giftWords(lines: ["what the day left"], vow: false))
    let frames = [paper.id: CGRect(x: 36, y: 420, width: 330, height: 78), gift.id: CGRect(x: 60, y: 540, width: 282, height: 29)]
    let size = CGSize(width: 402, height: 874)
    for t in stride(from: 1000.0, through: 1400, by: 45) {
        sc.at(t)
        sc.stage.setProgress(paper, (t - 1000) / 2800)
        sc.stage.fx.post(.embers(item: paper.id, count: 5))
    }
    sc.stage.fx.post(.dissolve(item: gift.id, words: ["what the day left"], at: Point2(x: 0.5, y: 0.2), style: .gift))
    sc.at(1900)
    let x = ParticleField()
    x.replay(stage: sc.stage, t: 1900, frames: frames, size: size)
    let y = ParticleField()
    y.replay(stage: sc.stage, t: 1900, frames: frames, size: size)
    #expect(!x.embers.isEmpty && !x.motes.isEmpty)
    #expect(x.embers == y.embers)
    #expect(x.motes == y.motes)

    let lights = sc.add(.lights(count: 70))
    sc.stage.fx.post(.scattered(item: lights.id))
    let post = try #require(CallbackAct.scattered(stage: sc.stage, item: lights, t: 1900))
    let l1 = LightField.replay(post: post, n: 70, reach: 393, t: 2600, factor: 1, share: 0.5)
    let l2 = LightField.replay(post: post, n: 70, reach: 393, t: 2600, factor: 1, share: 0.5)
    #expect(l1.lights == l2.lights)
    #expect(l1.home == 35)
}

@Test func aSlowFrameMovesTheEffectsOn48msAtMost() async throws {
    #expect(ParticleField.liveStep(from: 1000, to: 1500, factor: 1) == 48)
    #expect(ParticleField.liveStep(from: 1000, to: 1016, factor: 1) == 16)
    #expect(ParticleField.liveStep(from: 1000, to: 1040, factor: 0.5) == 20)   // raw = stage x factor
    #expect(ParticleField.liveStep(from: nil, to: 1500, factor: 1) == 0)

    let sc = ActRig()
    try await sc.open()
    let paper = sc.add(.paper(PaperSpec(lines: ["words"])))
    let frames = [paper.id: CGRect(x: 36, y: 420, width: 330, height: 78)]
    let size = CGSize(width: 402, height: 874)
    sc.at(1000)
    sc.stage.setProgress(paper, 0.3)
    sc.stage.fx.post(.embers(item: paper.id, count: 5))
    let live = ParticleField()
    live.advance(stage: sc.stage, t: 1000, frames: frames, size: size)
    #expect(live.embers.count == 5 && live.embers.allSatisfy { $0.life == 0 })
    sc.at(1500)
    live.advance(stage: sc.stage, t: 1500, frames: frames, size: size)
    #expect(live.embers.allSatisfy { $0.life == 48 })
    // The lights of the call-back step the same way.
    let lights = LightField()
    let item = sc.add(.lights(count: 70))
    sc.stage.fx.post(.scattered(item: item.id))
    let post = CallbackAct.scattered(stage: sc.stage, item: item, t: 1500)
    lights.advance(post: post, n: 70, reach: 393, t: 1500, factor: 1, pulling: false)
    let before = lights.lights
    lights.advance(post: post, n: 70, reach: 393, t: 2500, factor: 1, pulling: false)
    #expect(zip(before, lights.lights).allSatisfy { abs(($1.ph - $0.ph) - 48 * 0.003) < 1e-9 })
}

@Test func reduceMotionHoldsTheDustTheGrainAndTheOrbsStill() async throws {
    let sc = ActRig()
    try await sc.open()
    sc.at(1000)
    let still1 = try #require(sc.render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    let still2 = try #require(sc.render(at: 4000, reduce: true).flatMap(PixelGrid.init))
    #expect(still1.sha256 == still2.sha256)
    let moving = try #require(sc.render(at: 4000, reduce: false).flatMap(PixelGrid.init))
    #expect(moving.sha256 != still2.sha256)
    // The motes themselves: the same at every time when still, not when moving.
    let size = CGSize(width: 402, height: 874)
    #expect(DustField.motes(in: size, at: 0) != DustField.motes(in: size, at: 3000))
    #expect(DustField.motes(in: size, at: 0).count == DustField.count)

    // The grain never moves.
    let g1 = ImageRenderer(content: Grain(stage: sc.stage, t: 0).frame(width: 200, height: 200)).cgImage.flatMap(PixelGrid.init)
    let g2 = ImageRenderer(content: Grain(stage: sc.stage, t: 9000).frame(width: 200, height: 200)).cgImage.flatMap(PixelGrid.init)
    #expect(g1 != nil && g1?.sha256 == g2?.sha256)

    // The idle orb pulses and the lit one flickers, but not with Reduce Motion.
    let idle = sc.add(.orb(.idle))
    let lamp = sc.add(.orb(.flicker))
    for orb in [idle, lamp] {
        let a = OrbLook.pose(stage: sc.stage, item: orb, t: 1000, reduce: true, pressing: false)
        let b = OrbLook.pose(stage: sc.stage, item: orb, t: 1800, reduce: true, pressing: false)
        #expect(a == b)
        let c = OrbLook.pose(stage: sc.stage, item: orb, t: 1800, reduce: false, pressing: false)
        #expect(c != b)
    }

    // The ring spins in 600 ms and rests with tonight's mansion at the top.
    let ring = sc.add(.ring(RingSpec(natal: 15, tonight: 6, labels: [])))
    let from = RingSpin.angle(for: 15)
    let plan = RingSpin.plan(fromDeg: from, target: 6, velocity: 0.6, reduced: true)
    #expect(plan.ms == 600)
    sc.at(2000)
    sc.stage.fx.post(.spin(item: ring.id, fromDeg: from, toDeg: plan.endDeg, ms: plan.ms))
    #expect(abs(RingLook.rotation(stage: sc.stage, item: ring, t: 2000) - from) < 1e-9)
    #expect(abs(RingLook.rotation(stage: sc.stage, item: ring, t: 2600) - plan.endDeg) < 1e-9)
}

// MARK: What the flow writes

@Test func theBreathsOrbOncePressedNoLongerPulses() async throws {
    let sc = ActRig()
    try await sc.open()
    let orb = sc.add(.orb(.idle))
    sc.at(1000)
    let (fill, beat) = OrbLook.state(orb, t: 1000)
    #expect(fill == .lit && beat == .pulse)
    let breath = Task { try await sc.stage.ask(.breath(orb: orb.id)) }
    let p = try await sc.prompt(on: orb)
    // opening.js takes `idle` off at the press; the oracle writes `update #2 div.orb`.
    sc.at(1200)
    sc.stage.press(p.id, .down)
    sc.stage.update(orb, to: .orb(.held))
    let (_, still) = OrbLook.state(orb, t: 1200)
    #expect(still == .none)
    // Pressed, it does not pulse: the same at every moment until it grows.
    let a = OrbLook.pose(stage: sc.stage, item: orb, t: 1300, reduce: false, pressing: false)
    let b = OrbLook.pose(stage: sc.stage, item: orb, t: 2900, reduce: false, pressing: false)
    #expect(a == b && a.scale == 1 && a.haloOpacity == 0)
    // It grows with the breath ...
    sc.at(3000)
    sc.stage.press(p.id, .progress(OrbLook.breathValue(heldMs: 1800)))
    let grown = OrbLook.pose(stage: sc.stage, item: orb, t: 3000, reduce: false, pressing: false)
    #expect(grown.scale > 1.5 && grown.haloOpacity > 0)
    // ... and, let go, eases to 1.5 and stays there, still not pulsing.
    sc.stage.press(p.id, .up)
    sc.stage.answer(p.id, .breath(ms: 1800))
    _ = try await breath.value
    let rest = OrbLook.pose(stage: sc.stage, item: orb, t: 3000 + 1600, reduce: false, pressing: false)
    let later = OrbLook.pose(stage: sc.stage, item: orb, t: 3000 + 5000, reduce: false, pressing: false)
    #expect(abs(rest.scale - 1.5) < 1e-9 && rest == later)
    #expect(A11yReplies.label(for: orb.content) == "The light")
}

@Test func aFlaresColourIsThePalettesNameForTheWebsString() {
    // FlareUse.color and DissolveStyle.color are the web's strings (fx.js call sites); Flare draws them by name.
    func rgb(_ hex: String) -> [Int] {
        let v = Int(hex.dropFirst(), radix: 16) ?? -1
        return [(v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF]
    }
    func rgb(_ c: Color) -> [Int] { Palette.components(c).prefix(3).map { Int(($0 * 255).rounded()) } }
    for use in FlareUse.allCases { #expect(rgb(Flare.color(use)) == rgb(use.color), "\(use)") }
    for style in DissolveStyle.allCases { #expect(rgb(Flare.color(style)) == rgb(style.color), "\(style)") }
}

@Test func theVowsSealIsTheOrbsAndShowsOnlyOnceStamped() async throws {
    let bija = try MarkFixture.bija()
    let spec = SealSpec(bija: bija, small: true, vow: true)
    // lamp.js:195-197: the vow's seal goes into the orb-hit, over where the lamp stood, unseen until stamped.
    let alone = ActRig()
    try await alone.open()
    alone.add(.orb(.gold))
    let vow = ActRig()
    try await vow.open()
    let orb = vow.add(.orb(.gold, vowSeal: spec))
    // glyphs.js: div.seal.small, the matter's stamp, in its place under whatever is above it.
    let plain = ActRig()
    try await plain.open()
    plain.add(.orb(.gold))
    plain.add(.seal(SealSpec(bija: bija, small: true)))
    for r in [alone, vow, plain] { r.at(1000) }
    #expect(OrbLook.vowSeal(orb) == spec)

    let a = try #require(alone.render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    let v = try #require(vow.render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    let s = try #require(plain.render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    #expect(v.sha256 == a.sha256, "the vow's seal is unseen until stamped")
    #expect(s.differing(from: a) > 1000, "glyphs.js's seal is drawn in its place")

    // Stamped: the view's state (the content's `stamped`), timed by the stampVow flare the flow lights on the orb with
    // it (lamp.js:201-202). It shows over .4 s.
    vow.stage.update(orb, to: .orb(.gold, vowSeal: SealSpec(bija: bija, small: true, vow: true, stamped: true)))
    vow.stage.fx.post(.flare(item: orb.id, use: .stampVow))
    let stamp = try #require(OrbLook.vowSeal(orb).flatMap { SealLook.stamp($0, stage: vow.stage, on: [orb.id], made: orb.at) })
    #expect(stamp == SealLook.Stamp(at: 1000, land: 1000))
    #expect(SealLook.vowOpacity(stamp, t: 999) == 0)
    #expect(SealLook.vowOpacity(stamp, t: 1200) > 0 && SealLook.vowOpacity(stamp, t: 1200) < 1)
    #expect(SealLook.vowOpacity(stamp, t: 1400) == 1)
    // Once its flare is over, it rests over the lamp.
    vow.at(2000)
    alone.at(2000)
    let stamped = try #require(vow.render(at: 2000, reduce: true).flatMap(PixelGrid.init))
    let lamp = try #require(alone.render(at: 2000, reduce: true).flatMap(PixelGrid.init))
    #expect(stamped.differing(from: lamp) > 1000)

    // The seal act's seal is glyphs.js's large one only.
    let act = ActRig()
    try await act.open()
    let paper = act.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    act.add(.seal(SealSpec(bija: bija, vow: true)))
    #expect(SealAct.seal(after: paper, stage: act.stage) == nil)
}

@Test func aSealsStampIsTheFlareLitWithIt() async throws {
    let bija = try MarkFixture.bija()
    let sc = ActRig()
    try await sc.open()
    sc.at(500)
    let open = sc.add(.seal(SealSpec(bija: bija)))
    #expect(SealLook.stamp(of: open, stage: sc.stage) == nil, "not stamped")
    // Stamped with its flare (opening.js:335-337): disc, syllable and landing all run from the flare.
    sc.at(1000)
    sc.stage.update(open, to: .seal(SealSpec(bija: bija, stamped: true)))
    sc.stage.fx.post(.flare(item: open.id, use: .stampSeal))
    let stamp = try #require(SealLook.stamp(of: open, stage: sc.stage))
    #expect(stamp == SealLook.Stamp(at: 1000, land: 1000))
    #expect(!stamp.done(999) && stamp.done(1000))
    #expect(SealLook.turned(stamp, t: 1060, ms: 120) > 0 && SealLook.turned(stamp, t: 1060, ms: 120) < 1)
    #expect(abs(SealLook.stampScale(t: 1000, from: stamp.land) - 1.18) < 1e-9)
    #expect(SealLook.stampScale(t: 1550, from: stamp.land) == 1)
    // Another item's flare, or a flare that is not a stamp's, is not this seal's.
    let other = sc.add(.seal(SealSpec(bija: bija, small: true, stamped: true)))
    sc.stage.fx.post(.flare(item: other.id, use: .gift))
    let made = try #require(SealLook.stamp(of: other, stage: sc.stage))
    // Made stamped (lamp.js:240): disc and syllable stamped from the start; the landing runs as it is put up.
    #expect(made == SealLook.Stamp(at: nil, land: other.at))
    #expect(made.done(0) && SealLook.turned(made, t: other.at, ms: 120) == 1)
    #expect(abs(SealLook.stampScale(t: other.at, from: made.land) - 1.18) < 1e-9)
}

@Test func theGiftsLinesAreTheContentsAndTheVowsAreDim() async throws {
    // lamp.js wraps the words (24 for a gift, 26 for the vow's line); the view draws the content's lines as they come,
    // the vow night's (div.giftline.dim) in pearl-dim.
    func drawn(_ lines: [String], vow: Bool) async throws -> PixelGrid {
        let sc = ActRig()
        try await sc.open()
        sc.add(.giftWords(lines: lines, vow: vow))
        sc.at(1000)
        return try #require(sc.render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    }
    let lines = ["They keep me waiting at", "the door"]
    let ground = try #require(ActRig().render(at: 1000, reduce: true).flatMap(PixelGrid.init))
    let one = try await drawn([lines.joined(separator: " ")], vow: false)
    let gift = try await drawn(lines, vow: false)
    let vow = try await drawn(lines, vow: true)
    #expect(gift.differing(from: one) > 1000, "two lines are drawn as two, not wrapped again")
    // Where the words are, the vow's are dimmer than the gift's.
    var bright = 0, dim = 0
    for i in stride(from: 0, to: gift.bytes.count, by: 4) where abs(Int(gift.bytes[i]) - Int(ground.bytes[i])) > 48 {
        bright += Int(gift.bytes[i])
        dim += Int(vow.bytes[i])
    }
    #expect(bright > 0 && dim < bright)
}

@Test func theSealLeavesFromWhereItStandsAndLandsOnThePapersCentre() async throws {
    // D measured an 8 pt jump at the start of the flight when its start was assumed. The flights layer StageFrame lays
    // over the screens draws it from the seal's own frame: the first frame of the flight is the seal where it stood,
    // it moves on, and once landed it stays.
    let sc = ActRig()
    try await sc.open()
    sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    let seal = sc.add(.seal(SealSpec(bija: try MarkFixture.bija(), held: true)))
    sc.at(1000)
    let hold = Task { try await sc.stage.hold(seal, ms: SealAct.hold) }
    let p = try await sc.prompt(on: seal)
    sc.at(1890)
    sc.stage.press(p.id, .progress(1))
    let standing = try #require(sc.render(at: 1895, reduce: true).flatMap(PixelGrid.init))
    sc.at(1900)
    sc.stage.answer(p.id, .held([SealAct.hold]))
    try await hold.value
    #expect(SealAct.flightStart(seal: seal, stage: sc.stage, t: 1900) == 1900)
    let leaving = try #require(sc.render(at: 1900, reduce: true).flatMap(PixelGrid.init))
    let moved = leaving.differing(from: standing)
    #expect(moved < 300, "\(moved) pixels moved as the flight began")
    let midway = try #require(sc.render(at: 2150, reduce: true).flatMap(PixelGrid.init))
    #expect(midway.differing(from: standing) > 1000, "on its way")
    let landed = try #require(sc.render(at: 2400, reduce: true).flatMap(PixelGrid.init))
    #expect(landed.differing(from: midway) > 300, "it goes on to the paper")
    let after = try #require(sc.render(at: 2600, reduce: true).flatMap(PixelGrid.init))
    #expect(after.differing(from: landed) < 300, "landed, it stays")
    // Midway it is between where it stood and the paper's centre, and between its size and .8 of it.
    let f = SealAct.flight(t: 2150, from: 1900, start: CGPoint(x: 201, y: 560), to: CGPoint(x: 201, y: 440))
    #expect(f.centre.y > 440 && f.centre.y < 560 && f.scale > SealAct.landed && f.scale < 1)
}

// MARK: The acts

@Test func theBurnAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let paper = sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    sc.at(1000)
    let hold = Task { try await sc.stage.hold(paper, ms: BurnAct.ms, accumulate: true) }
    let p = try await sc.prompt(on: paper)
    var frames = [try sc.frame("burn-0")]
    // She holds; the edge burns up and the flow posts embers from it every 45 ms.
    func burn(to end: StageMS) {
        var t = sc.clock.now
        while t < end {
            t = min(end, t + 45)
            sc.at(t)
            let v = (t - 1000) / BurnAct.ms
            sc.stage.press(p.id, .progress(min(1, v)))
            if v < 1 { sc.stage.fx.post(.embers(item: paper.id, count: 5)) }
        }
    }
    burn(to: 2400)
    frames.append(try sc.frame("burn-50"))
    burn(to: 3800)
    sc.stage.answer(p.id, .held([BurnAct.ms]))
    try await hold.value
    sc.at(4100)
    frames.append(try sc.frame("burn-100"))
    expectProgress(frames, "burn")
    #expect(BurnAct.burned(paper, stage: sc.stage, t: 4100) == 1)
}

@Test func theSealAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let bija = try MarkFixture.bija()
    let paper = sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    // clearing.js:67-69: the seal in its bare holder, right after the paper.
    let seal = sc.add(.seal(SealSpec(bija: bija, held: true)))
    sc.at(1000)
    let hold = Task { try await sc.stage.hold(seal, ms: SealAct.hold) }
    let p = try await sc.prompt(on: seal)
    var frames = [try sc.frame("seal-0")]
    sc.at(1450)
    sc.stage.press(p.id, .progress(0.5))
    frames.append(try sc.frame("seal-50"))
    sc.at(1900)
    sc.stage.answer(p.id, .held([SealAct.hold]))
    try await hold.value
    #expect(SealAct.flightStart(seal: seal, stage: sc.stage, t: 1900) == 1900)
    // 480 ms after it leaves, the web stamps it inside its holder (no line) and flares at the paper's centre.
    sc.at(1900 + 480)
    sc.stage.update(seal, to: .seal(SealSpec(bija: bija, held: true, stamped: true)))
    sc.stage.fx.post(.flare(item: paper.id, use: .stampSeal))
    #expect(SealLook.stamp(of: seal, stage: sc.stage) == SealLook.Stamp(at: 1900 + 480, land: 1900 + 480))
    // 1.2 s after the stamp the paper dims to .35 over 1 s (a style: no line, no wait), and the act is over. The seal
    // keeps its own opacity: it is drawn by the flights layer, not inside the paper.
    sc.at(1900 + 480 + 1200)
    sc.stage.style(paper, .fadeTo(0.35), ms: 1000)
    sc.at(1900 + 480 + 1200 + 1000)
    #expect(abs(MotionLook.opacity(paper, t: sc.clock.now) - 0.35) < 1e-9)
    frames.append(try sc.frame("seal-100"))
    expectProgress(frames, "seal")
    // Landed: on the paper's centre, at .8 of its size.
    let to = CGPoint(x: 201, y: 440)
    let f = SealAct.flight(t: 1900 + 500, from: 1900, start: CGPoint(x: 201, y: 560), to: to)
    #expect(abs(f.centre.x - to.x) < 1e-9 && abs(f.centre.y - to.y) < 1e-9 && abs(f.scale - 0.8) < 1e-9)
}

@Test func theUntieAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let knot = sc.add(.knot)
    sc.at(1000)
    let hold = Task { try await sc.stage.hold(knot, ms: UntieAct.hold, accumulate: true) }
    let p = try await sc.prompt(on: knot)
    var frames = [try sc.frame("untie-0")]
    sc.at(2200)
    sc.stage.press(p.id, .progress(0.5))
    frames.append(try sc.frame("untie-50"))
    sc.at(3400)
    sc.stage.answer(p.id, .held([UntieAct.hold]))
    try await hold.value
    // The oracle writes nothing for the knot: it fades (1.2 s) from the moment the hold let go, with no fx posted.
    #expect(sc.stage.fx.posted.isEmpty)
    #expect(UntieAct.untied(knot, stage: sc.stage, t: 3400) == 3400)
    #expect(UntieAct.opacity(stage: sc.stage, item: knot, t: 3399) == 1)
    sc.at(3700)
    frames.append(try sc.frame("untie-100"))
    expectProgress(frames, "untie")
    #expect(UntieAct.loosened(knot, t: 3700) == 1)
    #expect(UntieAct.opacity(stage: sc.stage, item: knot, t: 3700) < 1)
    #expect(UntieAct.opacity(stage: sc.stage, item: knot, t: 3400 + UntieAct.fadeMs) == 0)
}

@Test func theLampAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let orb = sc.add(.orb(.out))
    sc.at(1000)
    var frames = [try sc.frame("lamp-0")]
    sc.at(1100)
    sc.stage.set(orb, .flicker)
    sc.stage.fx.post(.flare(item: orb.id, use: .lamp))
    sc.at(1375)
    frames.append(try sc.frame("lamp-50"))
    sc.at(1100 + LampAct.after)
    frames.append(try sc.frame("lamp-100"))
    expectProgress(frames, "lamp")
    let pose = OrbLook.pose(stage: sc.stage, item: orb, t: 1100, reduce: true, pressing: false)
    #expect(pose.fill == .lit && pose.scale == LampAct.scale)
}

@Test func theSendoffAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let paper = sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    sc.at(1000)
    let swipe = Task { try await sc.stage.ask(.swipe(item: paper.id, past: SendoffAct.past)) }
    let p = try await sc.prompt(on: paper)
    var frames = [try sc.frame("sendoff-0")]
    sc.at(1300)
    sc.stage.press(p.id, .down)
    sc.stage.press(p.id, .progress(0.5))
    #expect(SendoffAct.pose(stage: sc.stage, item: paper, t: 1300, live: nil, screenHeight: 874).dy == -35)
    frames.append(try sc.frame("sendoff-50"))
    sc.at(1500)
    sc.stage.answer(p.id, .done)
    _ = try await swipe.value
    sc.stage.set(paper, .away)
    sc.at(1500 + 1200)
    frames.append(try sc.frame("sendoff-100"))
    expectProgress(frames, "sendoff")
    let gone = SendoffAct.pose(stage: sc.stage, item: paper, t: 1500 + SendoffAct.flightMs, live: nil, screenHeight: 874)
    #expect(abs(gone.dy + 0.6 * 874) < 1e-9 && gone.opacity == 0 && gone.scale == 0.5)
}

@Test func theCallbackAct() async throws {
    let sc = ActRig()
    try await sc.open()
    let lights = sc.add(.lights(count: CallbackAct.count))
    sc.at(1050)
    sc.stage.fx.post(.scattered(item: lights.id))
    let gather = Task { try await sc.stage.ask(.gather(item: lights.id, ms: CallbackAct.hold)) }
    let p = try await sc.prompt(on: lights)
    sc.at(1400)
    var frames = [try sc.frame("callback-0")]
    sc.at(3500)
    sc.stage.press(p.id, .down)
    sc.stage.press(p.id, .progress(0.5))
    frames.append(try sc.frame("callback-50"))
    sc.at(5600)
    sc.stage.press(p.id, .progress(1))
    sc.stage.answer(p.id, .done)
    _ = try await gather.value
    // The web sets the orb to 2.8 (a style: no line) and lights the flare; nothing else marks the end.
    sc.stage.fx.post(.flare(item: lights.id, use: .callBack))
    sc.at(5900)
    frames.append(try sc.frame("callback-100"))
    expectProgress(frames, "callback")
    #expect(CallbackAct.ended(stage: sc.stage, item: lights) == 5600)
    #expect(CallbackAct.coreScale(stage: sc.stage, item: lights, t: 5900, share: 1) == 2.8)
    #expect(abs(CallbackAct.coreScale(stage: sc.stage, item: lights, t: 3500, share: 0.5) - 1.7) < 1e-9)
    // The flare lives 1.1 s, the act 1.2 s after it: once the queue lets it go, the view's memory of it holds the orb.
    sc.at(5600 + 1150)
    sc.stage.fx.post(.dust(true))
    #expect(CallbackAct.ended(stage: sc.stage, item: lights) == nil)
    #expect(CallbackAct.coreScale(stage: sc.stage, item: lights, t: 5600 + 1150, share: 0.6, remembered: 5600) == 2.8)
}
