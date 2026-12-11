// SVG path data as a SwiftUI Path (D; map-look Appendix C): the objects of the warm close (glyphs.js OBJECT_SVG) and
// the plan's icons, drawn from their own path strings in their 64 unit box, stroked with round caps and joins, never
// filled. Commands M L H V C S Q T A Z, absolute and relative, as the glyphs use them.

import SwiftUI
import StillburnRules

enum GlyphPath {
    /// The glyph's paths and circles, scaled from its box into `rect`.
    static func path(_ g: Glyph, in rect: CGRect) -> Path {
        var p = Path()
        for d in g.paths { p.addPath(parse(d)) }
        for c in g.circles { p.addEllipse(in: CGRect(x: c.cx - c.r, y: c.cy - c.r, width: 2 * c.r, height: 2 * c.r)) }
        let k = min(rect.width, rect.height) / g.box
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: k, y: k))
    }

    /// One `d` attribute.
    static func parse(_ d: String) -> Path {
        var p = Path()
        var tokens = Tokens(d)
        var cur = CGPoint.zero, start = CGPoint.zero, lastCtrl: CGPoint?
        var cmd: Character = "M"
        while let c = tokens.command(or: cmd) {
            cmd = c
            let rel = c.isLowercase
            func pt(_ x: Double, _ y: Double) -> CGPoint { rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y) }
            switch Character(c.uppercased()) {
            case "M":
                guard let x = tokens.number(), let y = tokens.number() else { return p }
                cur = pt(x, y); start = cur; p.move(to: cur)
                cmd = rel ? "l" : "L"   // further pairs are lines
                lastCtrl = nil
            case "L":
                guard let x = tokens.number(), let y = tokens.number() else { return p }
                cur = pt(x, y); p.addLine(to: cur); lastCtrl = nil
            case "H":
                guard let x = tokens.number() else { return p }
                cur = CGPoint(x: rel ? cur.x + x : x, y: cur.y); p.addLine(to: cur); lastCtrl = nil
            case "V":
                guard let y = tokens.number() else { return p }
                cur = CGPoint(x: cur.x, y: rel ? cur.y + y : y); p.addLine(to: cur); lastCtrl = nil
            case "C":
                guard let a = tokens.number(), let b = tokens.number(), let c2 = tokens.number(), let d2 = tokens.number(),
                      let x = tokens.number(), let y = tokens.number() else { return p }
                let c1 = pt(a, b), cc = pt(c2, d2), e = pt(x, y)
                p.addCurve(to: e, control1: c1, control2: cc); cur = e; lastCtrl = cc
            case "S":
                guard let c2 = tokens.number(), let d2 = tokens.number(), let x = tokens.number(), let y = tokens.number() else { return p }
                let c1 = lastCtrl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let cc = pt(c2, d2), e = pt(x, y)
                p.addCurve(to: e, control1: c1, control2: cc); cur = e; lastCtrl = cc
            case "Q":
                guard let a = tokens.number(), let b = tokens.number(), let x = tokens.number(), let y = tokens.number() else { return p }
                let c1 = pt(a, b), e = pt(x, y)
                p.addQuadCurve(to: e, control: c1); cur = e; lastCtrl = c1
            case "T":
                guard let x = tokens.number(), let y = tokens.number() else { return p }
                let c1 = lastCtrl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let e = pt(x, y)
                p.addQuadCurve(to: e, control: c1); cur = e; lastCtrl = c1
            case "A":
                guard let rx = tokens.number(), let ry = tokens.number(), let rot = tokens.number(), let large = tokens.flag(),
                      let sweep = tokens.flag(), let x = tokens.number(), let y = tokens.number() else { return p }
                let e = pt(x, y)
                arc(&p, from: cur, to: e, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = e; lastCtrl = nil
            case "Z":
                p.closeSubpath(); cur = start; lastCtrl = nil
            default:
                return p
            }
        }
        return p
    }

    /// An elliptical arc from SVG's endpoint form (SVG 1.1 F.6.5), as cubic curves.
    static func arc(_ p: inout Path, from a: CGPoint, to b: CGPoint, rx rx0: Double, ry ry0: Double, rotation: Double,
                    large: Bool, sweep: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        guard rx > 0, ry > 0, a != b else { p.addLine(to: b); return }
        let phi = rotation * .pi / 180, cosP = cos(phi), sinP = sin(phi)
        let dx = (a.x - b.x) / 2, dy = (a.y - b.y) / 2
        let x1 = cosP * dx + sinP * dy, y1 = -sinP * dx + cosP * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 { rx *= lambda.squareRoot(); ry *= lambda.squareRoot() }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var co = (max(0, num) / den).squareRoot()
        if large == sweep { co = -co }
        let cx1 = co * rx * y1 / ry, cy1 = -co * ry * x1 / rx
        let cx = cosP * cx1 - sinP * cy1 + (a.x + b.x) / 2, cy = sinP * cx1 + cosP * cy1 + (a.y + b.y) / 2
        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let s = ux * vy - uy * vx >= 0 ? 1.0 : -1.0
            let d = (ux * vx + uy * vy) / ((ux * ux + uy * uy).squareRoot() * (vx * vx + vy * vy).squareRoot())
            return s * acos(min(1, max(-1, d)))
        }
        let t1 = angle(1, 0, (x1 - cx1) / rx, (y1 - cy1) / ry)
        var dt = angle((x1 - cx1) / rx, (y1 - cy1) / ry, (-x1 - cx1) / rx, (-y1 - cy1) / ry)
        if !sweep && dt > 0 { dt -= 2 * .pi } else if sweep && dt < 0 { dt += 2 * .pi }
        let n = max(1, Int(ceil(abs(dt) / (.pi / 2))))
        let step = dt / Double(n)
        let k = 4.0 / 3.0 * tan(step / 4)
        func point(_ t: Double) -> (CGPoint, CGPoint) {
            let x = rx * cos(t), y = ry * sin(t)
            let px = cosP * x - sinP * y + cx, py = sinP * x + cosP * y + cy
            let tx = -rx * sin(t), ty = ry * cos(t)
            return (CGPoint(x: px, y: py), CGPoint(x: cosP * tx - sinP * ty, y: sinP * tx + cosP * ty))
        }
        var t = t1
        for _ in 0..<n {
            let (p0, d0) = point(t), (p1, d1) = point(t + step)
            p.addCurve(to: p1, control1: CGPoint(x: p0.x + k * d0.x, y: p0.y + k * d0.y),
                       control2: CGPoint(x: p1.x - k * d1.x, y: p1.y - k * d1.y))
            t += step
        }
    }

    /// A tokenizer over path data: commands, numbers (with the shorthand `.5.5` and `1-2`), and arc flags.
    struct Tokens {
        let chars: [Character]
        var i = 0
        init(_ s: String) { chars = Array(s) }

        mutating func skip() { while i < chars.count, chars[i] == " " || chars[i] == "," || chars[i] == "\n" { i += 1 } }

        /// The next command letter, or `implicit` when numbers follow (a repeated command).
        mutating func command(or implicit: Character) -> Character? {
            skip()
            guard i < chars.count else { return nil }
            if chars[i].isLetter { defer { i += 1 }; return chars[i] }
            return implicit
        }

        mutating func number() -> Double? {
            skip()
            var s = ""
            var dot = false, exp = false
            while i < chars.count {
                let c = chars[i]
                if c == "-" || c == "+" {
                    if !s.isEmpty && !(exp && (s.last == "e" || s.last == "E")) { break }
                } else if c == "." {
                    if dot || exp { break }
                    dot = true
                } else if c == "e" || c == "E" {
                    exp = true
                } else if !c.isNumber { break }
                s.append(c)
                i += 1
            }
            return Double(s)
        }

        mutating func flag() -> Bool? {
            skip()
            guard i < chars.count, chars[i] == "0" || chars[i] == "1" else { return nil }
            defer { i += 1 }
            return chars[i] == "1"
        }
    }
}

/// A glyph drawn in its box: stroked in the current colour (or the glyph's own), round caps and joins.
struct GlyphShape: View {
    let glyph: Glyph
    var colour: Color = Palette.pearl
    var scale: Double = 1

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let k = min(size.width, size.height) / glyph.box
            ctx.stroke(GlyphPath.path(glyph, in: rect), with: .color(glyph.stroke.map(Self.hex) ?? colour),
                       style: StrokeStyle(lineWidth: glyph.width * k * scale, lineCap: .round, lineJoin: .round))
        }
    }

    /// A CSS hex colour as Palette names it (the thread is cinnabar).
    static func hex(_ s: String) -> Color {
        s.uppercased() == SEAL.colour.uppercased() ? Palette.cinnabar : Palette.pearl
    }
}

/// asking.js STARS_SVG: a faint ring with a bright star at the top and two dim ones, for the plan's sky rows.
enum StarsGlyph {
    static let glyph = Glyph(box: 64, stroke: nil, width: 1.25, paths: [], circles: [GlyphCircle(cx: 32, cy: 32, r: 21)])
    /// The three filled stars: (cx, cy, r, opacity).
    static let stars: [(Double, Double, Double, Double)] = [(32, 11, 3.2, 1), (50.2, 42.5, 2, 0.7), (13.8, 42.5, 2, 0.7)]
}
