// Checks (D; architecture.md 6 Checks): overflow (an item off its screen, or a D item wider than its column), the
// layout against the web's boxes (within 2 pt), the unsupported-view yellow (R9), Han glyphs (OCR, and in the texts),
// and the string checks. Each writes its JSON; any finding fails `ios/test.sh --snapshots`.

import Foundation
import CoreGraphics
import SwiftUI
import StillburnFlow
import StillburnKit
import StillburnTestSupport

struct LayoutRow: Encodable {
    let view: String
    let el: String
    let item: Int
    let native: [Double]
    let web: [Double]
    let dx: Double?
    let dy: Double
    let dh: Double
    let key: Bool
    let ok: Bool
}

struct OverflowRow: Encodable {
    let frame: String
    let item: Int
    let content: String
    let box: [Double]
    let limit: String
}

struct Finding: Encodable {
    let frame: String
    let what: String
}

final class Checks {
    var layout: [LayoutRow] = []
    var overflow: [OverflowRow] = []
    var yellow: [Finding] = []
    var ocr: [Finding] = []
    /// Han that Vision read once and not again on the frame read larger (OCR.read): written down, never failed on.
    var ocrDropped: [Finding] = []
    var strings: [Finding] = []
    /// StringChecks is stream B's; until it lands it traps, so it runs only when asked (`--string-checks`).
    var runStringChecks = false

    static let limit = 2.0

    /// The web's measured boxes against the native frame (map-look's measured positions; ref/<ref>.json).
    func compare(_ s: Staged, _ f: Frame) {
        for m in s.matches {
            // A part is found among the parts only: a missing part is a missing box, not its item's.
            let found: CGRect? = m.part.map { f.parts["\(m.item).\($0)"] } ?? f.boxes[m.item]
            guard let n = found else {
                layout.append(LayoutRow(view: s.view.name, el: m.el, item: m.item, native: [], web: Self.rect(m.web), dx: nil, dy: .infinity,
                                        dh: .infinity, key: m.key, ok: !m.key))
                continue
            }
            let dy = Self.round(n.minY - m.web.minY)
            let dx = m.x ? Self.round(n.minX - m.web.minX) : nil
            let ok = abs(dy) <= Self.limit && abs(dx ?? 0) <= Self.limit
            layout.append(LayoutRow(view: s.view.name, el: m.el, item: m.item, native: Self.rect(n), web: Self.rect(m.web), dx: dx, dy: dy,
                                    dh: Self.round(n.height - m.web.height), key: m.key, ok: ok))
        }
    }

    var layoutFailures: [LayoutRow] { layout.filter { $0.key && !$0.ok } }

    /// Items off the screen, and D's text and controls wider than the column. Scroll screens may run past the foot.
    func overflow(_ name: String, _ stage: Stage, _ f: Frame, _ m: Metrics) {
        let box = min(m.width, 460), x0 = (m.width - box) / 2
        var screens: [(Screen, Bool)] = stage.screens.filter { $0.leftAt == nil }.map { ($0, $0.kind == .scroll) }
        if let s = stage.sheet { screens.append((s.screen, true)) }
        for (s, scrolls) in screens {
            for it in s.items {
                guard let r = f.boxes[it.id], r.width > 0 || r.height > 0 else { continue }
                if r.minX < x0 - 0.5 || r.maxX > x0 + box + 0.5 {
                    overflow.append(OverflowRow(frame: name, item: it.id, content: it.content.signature, box: Self.rect(r), limit: "screen width"))
                } else if Self.inColumn(it.content), r.minX < x0 + 26 - 1 || r.maxX > x0 + box - 26 + 1 {
                    overflow.append(OverflowRow(frame: name, item: it.id, content: it.content.signature, box: Self.rect(r), limit: "column"))
                }
                if !scrolls && r.maxY > m.height + 0.5 {
                    overflow.append(OverflowRow(frame: name, item: it.id, content: it.content.signature, box: Self.rect(r), limit: "screen foot"))
                }
            }
        }
    }

    /// D's column content: everything but the corner word, the hint (across the box) and E's drawings.
    static func inColumn(_ c: Content) -> Bool {
        switch c {
        case .corner, .hint, .orb, .nights, .seal, .hexagram, .ring, .plate, .paper, .knot, .lights, .mark, .giftWords, .spacer: return false
        default: return true
        }
    }

    /// The yellow check, checked: a TextField under ImageRenderer must come out as placeholder yellow here, or the
    /// check could not see a platform control that lost its snapshot face. And Vision must read a Han glyph, or the
    /// OCR check could not see one; with a drawing's mask over the half without it, still; over its own half, not (the
    /// mask lands where it is told, the right way up); and a mask on paper is paper (it takes the colour round it, and
    /// leaves no dark box to be read). A Han glyph drawn in a frame, in a seal's ring or inside a line of Latin, must
    /// hold up when the frame is read again larger (OCR.read), or that second read would let a real one by. Run before
    /// every render.
    static func selfTest(ocr: Bool) -> [String] {
        var failures: [String] = []
        let field = TextField(text: .constant("")) { Text(verbatim: "field") }.frame(width: 120, height: 40)
        if let img = Renderer.image(field, width: 120, height: 40, scale: 1), PNG.yellow(img) == 0 {
            failures.append("the yellow check sees no placeholder in a TextField: ImageRenderer has changed its face")
        }
        if ocr {
            let han = String(UnicodeScalar(0x6C34)!)   // one Han glyph, from its code point (no literal in the package)
            // A read that should find the glyph is tried three times: once, in the gate, one found nothing while another
            // process was reading its frames (it did not happen again in 15 runs, 9 of them three at a time).
            func reads(_ img: CGImage, masking art: [CGRect] = []) -> Bool {
                for _ in 0..<3 where !OCR.han(in: img, masking: art, scale: 2).isEmpty { return true }
                return false
            }
            let vision = { OCR.lastError.map { " (Vision: \($0))" } ?? "" }
            let probe = Text(verbatim: han + han).font(.system(size: 64)).foregroundStyle(.white).background(.black)
            if let img = Renderer.image(probe, width: 200, height: 100, scale: 2), !reads(img) {
                failures.append("Vision reads no Han glyph in a test render: the OCR check is blind" + vision())
            }
            let top = VStack(spacing: 0) {
                Text(verbatim: han + han).font(.system(size: 40)).foregroundStyle(.white).frame(width: 200, height: 50)
                Color.black.frame(width: 200, height: 50)
            }
            .background(.black)
            if let img = Renderer.image(top, width: 200, height: 100, scale: 2) {
                if !reads(img, masking: [CGRect(x: 0, y: 56, width: 200, height: 44)]) {
                    failures.append("a drawing's mask below a Han glyph hides it: the mask lands in the wrong place" + vision())
                }
                if !OCR.han(in: img, masking: [CGRect(x: 0, y: 0, width: 200, height: 50)], scale: 2).isEmpty {
                    failures.append("a drawing's mask over a Han glyph leaves it read: the mask does not land")
                }
            }
            // A real glyph drawn in a frame, as art would draw it by mistake: in a seal's ring where its bija should be,
            // and inside a line of Latin where a Sanskrit mark should be, with the screen's text round it.
            let pearl = Color(red: 0xC9 / 255, green: 0xE7 / 255, blue: 0xE2 / 255)
            let cinnabar = Color(red: 0xC8 / 255, green: 0x37 / 255, blue: 0x2D / 255)
            func screen(_ art: some View) -> some View {
                VStack(spacing: 28) {
                    Text(verbatim: "TONIGHT").font(.system(size: 11, design: .monospaced)).tracking(3).foregroundStyle(pearl.opacity(0.6))
                    Text(verbatim: "Bring me what weighs on you.").font(.system(size: 22, design: .serif)).foregroundStyle(pearl)
                    art
                    Text(verbatim: "Hold to keep the vow").font(.system(size: 15, weight: .light)).foregroundStyle(pearl.opacity(0.6))
                }
                .frame(width: 402, height: 874)
                .background(Color(red: 0x0B / 255, green: 0x0C / 255, blue: 0x0E / 255))
            }
            let seal = Text(verbatim: han).font(.system(size: 20)).foregroundStyle(cinnabar)
                .frame(width: 40, height: 40).overlay(Circle().stroke(cinnabar, lineWidth: 2))
            let line = Text(verbatim: "NIGHT " + han + " OF 7").font(.system(size: 12, design: .monospaced)).tracking(3)
                .foregroundStyle(pearl.opacity(0.6))
            for (name, frame) in [("in a seal's ring", AnyView(screen(seal))), ("inside a line of Latin", AnyView(screen(line)))] {
                if let img = Renderer.image(frame, width: 402, height: 874, scale: 2), !reads(img) {
                    failures.append("a Han glyph drawn in a frame, \(name), is not read or not read again larger: the OCR check "
                                    + "would let it by" + vision())
                }
            }
            let paper = Text(verbatim: han).font(.system(size: 40)).foregroundStyle(.black)
                .frame(width: 200, height: 100).background(Color(red: 0xF3 / 255, green: 0xEF / 255, blue: 0xE6 / 255))
            if let img = Renderer.image(paper, width: 200, height: 100, scale: 2),
               let m = OCR.masked(img, [CGRect(x: 70, y: 25, width: 60, height: 50)], scale: 2),
               let inside = Self.rgb(m, x: 200, y: 100), let outside = Self.rgb(m, x: 10, y: 10),
               zip(inside, outside).contains(where: { abs($0 - $1) > 2 }) {
                failures.append("a drawing's mask on paper is \(inside), the paper round it \(outside): the mask draws a box")
            }
        }
        return failures
    }

    /// One pixel's red, green and blue (pixels, origin at the top left).
    private static func rgb(_ image: CGImage, x: Int, y: Int) -> [Int]? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        ctx.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        return [Int(data[0]), Int(data[1]), Int(data[2])]
    }

    func ocr(_ name: String, _ reading: OCR.Reading) {
        ocr += reading.held.map { Finding(frame: name, what: $0) }
        ocrDropped += reading.dropped.map { Finding(frame: name, what: $0) }
    }

    func yellow(_ name: String, _ image: CGImage) {
        let n = PNG.yellow(image)
        if n > 0 { yellow.append(Finding(frame: name, what: "\(n) placeholder-yellow pixels (an unsupported view under ImageRenderer)")) }
    }

    func texts(_ name: String, _ texts: [String]) {
        for s in texts {
            if s.unicodeScalars.contains(where: Self.isHan) { strings.append(Finding(frame: name, what: "Han glyph in \"\(s)\"")) }
            if runStringChecks {
                for p in StringChecks.problems(in: s, context: name) { strings.append(Finding(frame: name, what: p)) }
            }
        }
    }

    static func isHan(_ c: Unicode.Scalar) -> Bool {
        (0x4E00...0x9FFF).contains(c.value) || (0x3400...0x4DBF).contains(c.value) || (0x20000...0x2A6DF).contains(c.value)
            || (0xF900...0xFAFF).contains(c.value)
    }

    var failed: Bool { !overflow.isEmpty || !layoutFailures.isEmpty || !yellow.isEmpty || !ocr.isEmpty || !strings.isEmpty }

    func write(to out: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(layout.map { Safe($0) }).write(to: out.appendingPathComponent("layout.json"))
        try enc.encode(layoutFailures.map { Safe($0) }).write(to: out.appendingPathComponent("layout-diff.json"))
        try enc.encode(overflow).write(to: out.appendingPathComponent("overflow.json"))
        try enc.encode(yellow).write(to: out.appendingPathComponent("yellow.json"))
        try enc.encode(ocr).write(to: out.appendingPathComponent("ocr.json"))
        try enc.encode(ocrDropped).write(to: out.appendingPathComponent("ocr-dropped.json"))
        try enc.encode(strings).write(to: out.appendingPathComponent("strings.json"))
    }

    var summary: String {
        let keys = layout.filter(\.key)
        return "layout \(keys.count - layoutFailures.count)/\(keys.count) within \(Int(Self.limit)) pt; overflow \(overflow.count); "
            + "yellow \(yellow.count); ocr \(ocr.count)" + (ocrDropped.isEmpty ? "" : " (\(ocrDropped.count) dropped)")
            + "; strings \(strings.count)"
    }

    static func rect(_ r: CGRect) -> [Double] { [round(r.minX), round(r.minY), round(r.width), round(r.height)] }
    static func round(_ x: Double) -> Double { (x * 10).rounded() / 10 }
}

/// JSON has no infinity: a missing frame is written as null.
struct Safe: Encodable {
    let row: LayoutRow
    init(_ r: LayoutRow) { row = r }
    enum K: String, CodingKey { case view, el, item, native, web, dx, dy, dh, key, ok }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(row.view, forKey: .view)
        try c.encode(row.el, forKey: .el)
        try c.encode(row.item, forKey: .item)
        try c.encode(row.native, forKey: .native)
        try c.encode(row.web, forKey: .web)
        try c.encode(row.dx, forKey: .dx)
        if row.dy.isFinite { try c.encode(row.dy, forKey: .dy) } else { try c.encodeNil(forKey: .dy) }
        if row.dh.isFinite { try c.encode(row.dh, forKey: .dh) } else { try c.encodeNil(forKey: .dh) }
        try c.encode(row.key, forKey: .key)
        try c.encode(row.ok, forKey: .ok)
    }
}
