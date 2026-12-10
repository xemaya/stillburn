// Checks (D; architecture.md 6 Checks): overflow (an item off its screen, or a D item wider than its column), the
// layout against the web's boxes (within 2 pt), the unsupported-view yellow (R9), Han glyphs (OCR, and in the texts),
// and the string checks. Each writes its JSON; any finding fails `ios/test.sh --snapshots`.

import Foundation
import CoreGraphics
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
    var strings: [Finding] = []
    /// StringChecks is stream B's; until it lands it traps, so it runs only when asked (`--string-checks`).
    var runStringChecks = false

    static let limit = 2.0

    /// The web's measured boxes against the native frame (map-look's measured positions; ref/<ref>.json).
    func compare(_ s: Staged, _ f: Frame) {
        for m in s.matches {
            guard let n = f.boxes[m.item] else {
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
        try enc.encode(strings).write(to: out.appendingPathComponent("strings.json"))
    }

    var summary: String {
        let keys = layout.filter(\.key)
        return "layout \(keys.count - layoutFailures.count)/\(keys.count) within \(Int(Self.limit)) pt; overflow \(overflow.count); "
            + "yellow \(yellow.count); ocr \(ocr.count); strings \(strings.count)"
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
