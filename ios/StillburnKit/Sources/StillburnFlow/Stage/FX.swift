// Effect requests (architecture.md 3.9): particles and flights the fx layer draws, posted by the scripts.
// Each post is a transcript line, as the web's fx stub logs each fx call.
//
// S0 review (B7, E3, E6, E10): a flare names its use and a dissolve its style, each with the web's radius, colour and
// duration (map-look 4.5, the fx.js call sites), so the flow waits the same time the layer draws; the ring's spin is
// RingSpin's numbers; the queue keeps only what is still running and hands a dissolve's words over once.

import Foundation
import StillburnRules

nonisolated public enum FXRequest: Equatable, Sendable {
    /// fx.js flare at the item's centre, at star `star` of a ring item (reading.js pointOf), or at a point in the
    /// item's unit square (mark.js: the seal's place in the mark; opening.js: 16 % above the screen's centre).
    case flare(item: Int, use: FlareUse, star: Int? = nil, at: Point2? = nil)
    /// fx.js embers along the item's burning edge (its progress says where the edge is).
    case embers(item: Int, count: Int)
    /// fx.js dissolveToPoint: the item's words turn to dots that travel to item `to`'s centre, or to `at` (a point in
    /// the screen's unit square). The flow waits `style.ms` (plus the stagger per line) where the web awaits it.
    /// The words live only here and in the particle layer's memory (map-look 3.19).
    case dissolve(item: Int, words: [String], to: Int? = nil, at: Point2? = nil, style: DissolveStyle)
    /// fx.js scattered(center, 70): the callback act's lights, until the act ends.
    case scattered(item: Int)
    case knot(item: Int, ms: StageMS)
    /// The ring's spin (RingSpin): from the rotation at release to the rotation with tonight's mansion at the top.
    case spin(item: Int, fromDeg: Double, toDeg: Double, ms: StageMS)
    case zoom(item: Int, to: Point2?, scale: Double, ms: StageMS)
    case dust(Bool)
    /// fx.js appearLight (51d7779, web/js/lights/*): the guardian's light seeps out of the card's engraving. The flow
    /// waits for it, at most 9 s (opening.js: `Promise.race([light, 9 s])`).
    case appear(item: Int, guardian: GuardianKey)
    /// fx.js flowers({ n, avoid }): petals start to fall, parting around these items; they fall until `.flowersStop`.
    case flowers(avoid: [Int], count: Int)
    /// rain.avoid(el): one more item the petals part around (the guardian's name, its words).
    case flowersAvoid(item: Int)
    /// rain.stop(): no new petals; the ones falling finish.
    case flowersStop
    /// fx.js sheen(rect, { art }): a light passes over the card once its dust is cleared (1500 ms).
    case sheen(item: Int)

    /// How long the effect draws, in stage ms; nil while it lasts until replaced (dust) or until the act ends
    /// (scattered). Embers live up to 2.2 s (map-look 4.5).
    public var lifetime: StageMS? {
        switch self {
        case .flare(_, let use, _, _): return use.ms
        case .embers: return 2200
        case .dissolve(_, let words, _, _, let style): return style.ms + style.stagger * Double(max(0, words.count - 1))
        case .knot(_, let ms), .spin(_, _, _, let ms), .zoom(_, _, _, let ms): return ms
        case .appear(_, let g): return Self.appearMs(g)
        case .sheen: return 1500
        case .scattered, .dust, .flowers, .flowersAvoid, .flowersStop: return nil
        }
    }

    /// web/js/lights/*.js `ms`: how long each guardian's light takes.
    public static func appearMs(_ g: GuardianKey) -> StageMS {
        switch g {
        case .acala, .akasagarbha: return 7000
        case .amitabha: return 7400
        case .mahasthamaprapta, .samantabhadra, .vairocana: return 7200
        case .manjushri: return 6400
        case .sahasrabhuja: return 7600
        }
    }

    /// The item the effect is drawn on, if any.
    public var item: Int? {
        switch self {
        case .flare(let i, _, _, _), .embers(let i, _), .dissolve(let i, _, _, _, _), .scattered(let i), .knot(let i, _),
             .spin(let i, _, _, _), .zoom(let i, _, _, _), .appear(let i, _), .flowersAvoid(let i), .sheen(let i):
            return i
        case .dust, .flowers, .flowersStop:
            return nil
        }
    }
}

/// The flares the web makes, by use (map-look 4.5 and the fx.js call sites). Defaults: `#FFF4DE`, r 30, 1100 ms.
nonisolated public enum FlareUse: String, Sendable, CaseIterable {
    /// reading.js:64 her star, reading.js:81 tonight's star.
    case star
    /// opening.js:226 the birth date gone to light.
    case birth
    /// opening.js:278 an eye opening.
    case eye
    /// opening.js:337 the guardian's seal, clearing.js:80 the clearing seal.
    case stampSeal
    /// asking.js:214 the sealed matter.
    case stampMatter
    /// lamp.js:202 the seal over the returned vow.
    case stampVow
    /// clearing.js:112 the lamp act, lamp.js:362 a night tended.
    case lamp
    /// clearing.js:181 the lights called back.
    case callBack
    /// lamp.js:331 a gift taken in.
    case gift
    /// mark.js:275 the mark traced.
    case mark
    /// lamp.js:178 the lamp turned gold.
    case gold
    /// asking.js:346 their star.
    case theirStar
    /// home.js a tap on thick dust (r 16, 600 ms).
    case dust
    /// home.js a tap on a few specks (r 12, 500 ms).
    case dustDrift

    /// Radius in points (the web's `r`).
    public var r: Double {
        switch self {
        case .star, .theirStar: return 30
        case .birth: return 36
        case .eye: return 18
        case .stampSeal, .gold, .callBack: return 70
        case .stampMatter: return 40
        case .stampVow, .lamp: return 60
        case .gift: return 44
        case .mark: return 46
        case .dust: return 16
        case .dustDrift: return 12
        }
    }

    /// The colour as the web writes it.
    public var color: String {
        switch self {
        case .star, .theirStar, .birth, .lamp, .callBack, .dust, .dustDrift: return "#FFF4DE"
        case .eye: return "#FF8E7E"
        case .stampSeal, .stampMatter, .stampVow: return "#C8372D"
        case .gift, .mark: return "#F6C9A8"
        case .gold: return "#F4CF7E"
        }
    }

    public var ms: StageMS {
        switch self {
        case .eye, .stampMatter: return 800
        case .stampSeal, .stampVow: return 900
        case .dust: return 600
        case .dustDrift: return 500
        default: return 1100
        }
    }
}

/// How words go to light (fx.js dissolveToPoint and its callers).
nonisolated public enum DissolveStyle: String, Sendable, CaseIterable {
    /// The default: opening.js:225 the birth date, asking.js:345 their date.
    case plain
    /// lamp.js:330 a gift's lines, 220 ms apart.
    case gift
    /// lamp.js:190 the vow's lines into the gold lamp, 200 ms apart.
    case vow

    public var color: String { self == .vow ? "#F6D79A" : "#F6ECD8" }
    public var ms: StageMS {
        switch self {
        case .plain: return 2200
        case .gift: return 1900
        case .vow: return 2000
        }
    }
    /// Between one line's start and the next's.
    public var stagger: StageMS {
        switch self {
        case .plain: return 0
        case .gift: return 220
        case .vow: return 200
        }
    }
}

/// fx.js ring().spin(i, velocity) as numbers (S0 review E6), so the flow and SkyRing agree: where the ring comes to rest,
/// with mansion `target` at the top, and how long it takes. Pure; the flow posts `.spin` (or animates the ring) with it.
nonisolated public enum RingSpin {
    /// 360 / 27.
    public static let step = 360.0 / 27
    /// fx.js angleFor(i): the ring's rotation with mansion i at the top.
    public static func angle(for mansion: Int) -> Double { -Double(mansion) * step }

    /// fx.js spin: `fromDeg` is the rotation at release (Reply.velocity's releaseDeg); `velocity` in deg/ms.
    public static func plan(fromDeg rot: Double, target mansion: Int, velocity: Double, reduced: Bool) -> (endDeg: Double, ms: StageMS) {
        let dir: Double = velocity >= 0 ? 1 : -1
        let turns = 1 + min(3, abs(velocity) * 1.2)
        var end = rot + dir * turns * 360
        let target = angle(for: mansion)
        end = dir > 0 ? end + mod(target - end) : end - mod(end - target)
        let ms = reduced ? 600 : min(5600, 2600 + abs(end - rot) * 1.6)
        return (end, ms)
    }

    /// JS `((x % 360) + 360) % 360`.
    static func mod(_ x: Double) -> Double {
        (x.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    }
}

/// One posted effect: its serial number (for `take(since:)`), when it was posted, the request.
nonisolated public struct FXPost: Equatable, Sendable {
    public let serial: Int
    public let at: StageMS
    public internal(set) var fx: FXRequest
}

public final class FXQueue {
    /// The effects still running, oldest first. Finished ones are dropped at each post and take; of the lasting ones
    /// (dust, scattered) only the latest of each kind is kept (S0 review E10). New flowers replace the old rain with
    /// its avoids and its stop.
    public private(set) var posted: [FXPost] = []
    /// The serial of the last post.
    public private(set) var last = 0
    weak var stage: Stage?

    init() {}

    public func post(_ r: FXRequest) {
        let now = stage?.clock.now ?? 0
        prune(now: now, adding: r)
        last += 1
        posted.append(FXPost(serial: last, at: now, fx: r))
        stage?.log("fx " + describe(r))
    }

    /// The effects posted after `serial`, for the particle layer, which samples a dissolve's words once: from here on
    /// those words are blanked in the queue, so they live only as long as the animation (map-look 3.19).
    public func take(since serial: Int) -> [FXPost] {
        prune(now: stage?.clock.now ?? 0, adding: nil)
        let new = posted.filter { $0.serial > serial }
        for k in posted.indices where posted[k].serial > serial {
            if case .dissolve(let i, let words, let to, let at, let style) = posted[k].fx {
                posted[k].fx = .dissolve(item: i, words: words.map { _ in "" }, to: to, at: at, style: style)
            }
        }
        return new
    }

    /// Stage.clear and Stage.cancelAll: nothing left to draw.
    func clear() { posted = [] }

    private func prune(now: StageMS, adding r: FXRequest?) {
        posted.removeAll { p in
            if let life = p.fx.lifetime { return p.at + life <= now }
            guard let r else { return false }
            switch (p.fx, r) {
            case (.dust, .dust), (.scattered, .scattered): return true
            case (.flowers, .flowers), (.flowersAvoid, .flowers), (.flowersStop, .flowers), (.flowersStop, .flowersStop): return true
            default: return false
            }
        }
    }

    /// `fx <name> <args>`. The words of a dissolve are never written out, only how many there are.
    private func describe(_ r: FXRequest) -> String {
        let n = JSNumber.format
        func ref(_ id: Int) -> String { stage?.ref(id) ?? "#?" }
        func point(_ p: Point2) -> String { n(p.x) + "," + n(p.y) }
        switch r {
        case .flare(let i, let use, let star, let at):
            return "flare \(ref(i)) \(use.rawValue)" + (star.map { " star=\($0)" } ?? "") + (at.map { " at=" + point($0) } ?? "")
        case .embers(let i, let count): return "embers \(ref(i)) \(count)"
        case .dissolve(let i, let words, let to, let at, let style):
            return "dissolve \(ref(i)) \(style.rawValue) words=\(words.count)" + (to.map { " to=" + ref($0) } ?? "")
                + (at.map { " at=" + point($0) } ?? "")
        case .scattered(let i): return "scattered \(ref(i))"
        case .knot(let i, let ms): return "knot \(ref(i)) \(n(ms))"
        case .spin(let i, let from, let to, let ms): return "spin \(ref(i)) \(n(from)) \(n(to)) \(n(ms))"
        case .zoom(let i, let to, let scale, let ms): return "zoom \(ref(i)) \(to.map(point) ?? "-") \(n(scale)) \(n(ms))"
        case .dust(let on): return "dust \(on)"
        case .appear(let i, let g): return "appear \(ref(i)) \(g.rawValue)"
        case .flowers(let avoid, let count): return "flowers n=\(count)" + (avoid.isEmpty ? "" : " avoid=" + avoid.map(ref).joined(separator: ","))
        case .flowersAvoid(let i): return "flowers-avoid \(ref(i))"
        case .flowersStop: return "flowers-stop"
        case .sheen(let i): return "sheen \(ref(i))"
        }
    }
}
