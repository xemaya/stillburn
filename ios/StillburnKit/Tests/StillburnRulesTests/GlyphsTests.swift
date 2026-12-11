// The line drawings and the seed syllables (glyphs.json): OBJECT_SVG and STARS_SVG against their markup, the seed
// syllables scalar for scalar, the eyes, and the seal's geometry.

import Foundation
import Testing
@testable import StillburnRules

/// Every match of a pattern's first group, in order.
private func all(_ pattern: String, _ s: String) -> [String] {
    let re = try! NSRegularExpression(pattern: pattern)
    let ns = s as NSString
    return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
}

private func attribute(_ name: String, _ tag: String) -> String? { all(" \(name)=\"([^\"]*)\"", tag).first }

/// The circles of some markup, as Glyph writes them.
private func circles(_ markup: String) -> [GlyphCircle] {
    all("(<circle [^>]*>)", markup).map { tag in
        GlyphCircle(cx: Double(attribute("cx", tag)!)!, cy: Double(attribute("cy", tag)!)!, r: Double(attribute("r", tag)!)!,
                    filled: attribute("fill", tag) == "currentColor", opacity: attribute("opacity", tag).map { Double($0)! } ?? 1)
    }
}

/// What a glyph's markup says, read the way the generator reads it.
private func expected(_ markup: String, line: String) -> Glyph {
    let svg = all("(<svg [^>]*>)", markup).first!.replacingOccurrences(of: "${line}", with: line)
    let stroke = attribute("stroke", svg)!
    let box = attribute("viewBox", svg)!.split(separator: " ").map { Double($0)! }
    return Glyph(box: box[2], stroke: stroke == "currentColor" ? nil : stroke, width: Double(attribute("stroke-width", svg)!)!,
                 paths: all("<path d=\"([^\"]*)\"", markup), circles: circles(markup))
}

@Test func objectGlyphs() throws {
    let f = try fixture("glyphs")
    let line = try #require(f["line"].string)
    for o in WarmObject.allCases {
        let markup = try #require(f["objects"][o.rawValue].string)
        #expect(OBJECT_SVG[o] == expected(markup, line: line), "\(o)")
    }
    let stars = try #require(f["stars"].string)
    #expect(STARS_SVG == expected(stars, line: line))
    #expect(STARS_SVG.paths.isEmpty && STARS_SVG.circles.count == 4)
}

@Test func seedSyllables() throws {
    let f = try fixture("glyphs")
    var misses = Misses("seed syllables, names and eyes")
    for k in GUARDIAN_KEYS {
        let b = f["bija"][k.rawValue]
        let g = GUARDIANS[k]
        misses.check(g.bija.unicodeScalars.map(\.value) == b["scalars"].array.map { UInt32($0.int!) }, "\(k) bija")
        misses.same(g.iast, b["iast"], "\(k) iast")
        misses.same(g.deva, b["deva"], "\(k) deva")
        misses.same(.array(g.eyes.map { .array([.number($0.x), .number($0.y)]) }), b["eyes"], "\(k) eyes")
    }
    misses.expectNone(atLeast: 32)
}

/// The seal's geometry; the progress ring's width (1.2) is CSS, drawn by the view, not glyphs.js.
@Test func sealGeometry() throws {
    let s = try fixture("glyphs")["seal"]
    #expect(SEAL.box == s["viewBox"].number && SEAL.centre == SEAL.box / 2)
    #expect(SEAL.disc == s["disc"].number && SEAL.disc == s["ring"]["r"].number && SEAL.ringWidth == s["ring"]["width"].number)
    #expect(SEAL.inner == s["inner"]["r"].number && SEAL.innerWidth == s["inner"]["width"].number && SEAL.innerOpacity == s["inner"]["opacity"].number)
    #expect(SEAL.progress == s["progress"]["r"].number)
    #expect(SEAL.roughFrequency == s["rough"]["baseFrequency"].number && SEAL.roughOctaves == s["rough"]["numOctaves"].int
            && SEAL.roughSeed == s["rough"]["seed"].int && SEAL.roughScale == s["rough"]["scale"].number)
}
