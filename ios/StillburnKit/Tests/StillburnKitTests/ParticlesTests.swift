// The effect layers and the acts (E; architecture.md 3.12, map-look 1.7, 3.15, 4.4, 4.5): particles are the same for
// the same seed; a slow frame moves them on 48 ms at most; Reduce Motion holds the dust, the grain and the orbs still
// and spins the ring in 600 ms; and every act is rendered at its start, halfway and its end into the ignored
// ios/.snapshots/e/ (<act>-0.png, -50.png, -100.png) for the lead to review.

import Testing
import SwiftUI
import Foundation
import ImageIO
@testable import StillburnKit
import StillburnRules
import StillburnFlow

// MARK: Helpers

/// Where E's frames go: ios/.snapshots/e/ (git-ignored).
enum FrameFiles {
    static let folder = Vectors.folder.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".snapshots/e")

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

    /// The whole stage at stage time `t`, as the snapshots draw it.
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
    let gift = sc.add(.giftWords("what the day left"))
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
    let paper = sc.add(.paper(PaperSpec(lines: ["The thing I keep going over"])))
    let seal = sc.add(.seal(SealSpec(bija: try MarkFixture.bija())))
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
    sc.at(1900 + 480)
    sc.stage.set(seal, .stamped)
    sc.stage.fx.post(.flare(item: paper.id, use: .stampSeal))
    sc.at(1900 + 480 + 300)
    frames.append(try sc.frame("seal-100"))
    expectProgress(frames, "seal")
    // Landed: on the paper's centre, at .8 of its size.
    let f = SealAct.flight(t: 1900 + 500, from: 1900, paperHeight: 78)
    #expect(abs(f.below) < 1e-9 && abs(f.scale - 0.8) < 1e-9)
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
    sc.stage.fx.post(.knot(item: knot.id, ms: UntieAct.fadeMs))
    sc.at(3700)
    frames.append(try sc.frame("untie-100"))
    expectProgress(frames, "untie")
    #expect(UntieAct.loosened(knot, t: 3700) == 1)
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
    sc.stage.set(lights, .done)
    sc.stage.fx.post(.flare(item: lights.id, use: .callBack))
    sc.at(5900)
    frames.append(try sc.frame("callback-100"))
    expectProgress(frames, "callback")
    #expect(CallbackAct.coreScale(stage: sc.stage, item: lights, t: 5900, share: 1) == 2.8)
    #expect(abs(CallbackAct.coreScale(stage: sc.stage, item: lights, t: 3500, share: 0.5) - 1.7) < 1e-9)
}
