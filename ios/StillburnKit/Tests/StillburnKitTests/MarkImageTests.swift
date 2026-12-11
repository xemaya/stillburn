// MarkImage (E; architecture.md 3.12, map-look 3.18): the picture she keeps, 1080 x 1620, for birth 1994-03-02,
// sealed 2026-12-10, plan "for tomorrow". The glyph is A's: Compose.markOf over Compose.reading, with the inputs
// tools/vectors/make-vectors.mjs gives the web, and it must equal the web's own (tools/vectors/mark.json), so the
// syllable is never typed by hand. The star's name is A's Rules.mansionName. The golden is E's own render, reviewed by
// the lead: ios/.snapshots/latest/acts/mark.png, which the snapshot gallery lists. It is a hash of the decoded pixels, so a different PNG encoder does not move
// it; a different drawing does.

import Testing
import Foundation
import CoreGraphics
import CryptoKit
import ImageIO
@testable import StillburnKit
import StillburnRules

private struct MarkVector: Decodable {
    struct Glyph: Decodable {
        let bija: String
        let lines: [Int]
        let moving: Int
        let natal: Int
        let label: String
        let day: String
        let stamp: String
    }

    let glyph: Glyph
    let guardian: String
    let mansionName: String
    let bijaFromCopy: String
}

enum MarkFixture {
    enum Missing: Error { case date, shadow, mark }

    /// The web's glyph and its star's name, as make-vectors.mjs had the web's own code make them.
    static func load() throws -> (glyph: MarkGlyph, name: String) {
        let v = try Vectors.load("mark.json", as: MarkVector.self)
        let p = v.glyph.day.split(separator: "-").compactMap { Int($0) }
        let day = p.count == 3 ? DayKey(y: p[0], m: p[1], d: p[2]) : nil
        let g = MarkGlyph(bija: v.glyph.bija, lines: v.glyph.lines, moving: v.glyph.moving, natal: v.glyph.natal,
                          label: v.glyph.label, day: day, stamp: v.glyph.stamp)
        return (g, v.mansionName)
    }

    /// The same mark made by A's port, from the inputs make-vectors.mjs gives the web: her chart, the skeleton for the
    /// love door's "won't choose" shadow, the phone's own slots with the lamp she took, and a plan for tomorrow.
    static func composed() throws -> (glyph: MarkGlyph, chart: Chart) {
        guard let birth = DayKey(y: 1994, m: 3, d: 2), let sealed = DayKey(y: 2026, m: 12, d: 10) else { throw Missing.date }
        let c = Rules.chartOf(birth: birth)
        let chart = Chart(birth: birth, natal: c.natal, guardian: c.guardian)
        let line = "They keep me waiting at the door and I cannot tell what we are."
        let sk = try Rules.skeleton(SkeletonInput(door: .love, shadowKey: .wontchoose, line: line, natal: chart.natal, sealed: sealed))
        guard let shadow = Rules.shadowOf(.love, .wontchoose) else { throw Missing.shadow }
        let pick = Rules.chooseRemedy(candidates: shadow.remedies, object: .lamp, pick: nil, still: sk.still)
        let r = ReadingSlots(block: sk.block, focus: nil, line: nil, source: "local", remedy: pick.remedy, foretold: pick.foretold)
        let plan = Plan(route: .knot, act: nil, occasion: true, occasionInDays: 1)
        let reading = Compose.reading(ComposeInput(sk: sk, r: r, chart: chart, object: .lamp, sealed: sealed, line: line, plan: plan,
                                                   between: nil))
        guard let glyph = Compose.markOf(plan: plan, reading: reading, chart: chart, sealed: sealed) else { throw Missing.mark }
        return (glyph, chart)
    }

    /// The glyph's syllable, from the web's vectors: never typed by hand.
    static func bija() throws -> String { try load().glyph.bija }
}

/// Decoded RGBA pixels, top row first.
struct PixelGrid {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init?(png: Data) {
        guard let src = CGImageSourceCreateWithData(png as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        self.init(img)
    }

    init?(_ img: CGImage) {
        let w = img.width, h = img.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ok = data.withUnsafeMutableBytes { buf -> Bool in
            guard let cg = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                     space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            cg.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        width = w
        height = h
        bytes = data
    }

    var sha256: String { SHA256.hash(data: Data(bytes)).map { String(format: "%02x", $0) }.joined() }

    /// (r, g, b) at a point, top left at the origin.
    func rgb(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
        let i = (y * width + x) * 4
        return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]))
    }
}

/// E's own render, reviewed by the lead (stream E report).
private let golden = "8edfcdb0237239fcb8d4be7eaf9815d2faec7af5231e3209871e71dad43f8cf4"

@Test func aComposesTheMarkTheWebComposes() throws {
    let web = try MarkFixture.load()
    let v = try Vectors.load("mark.json", as: MarkVector.self)
    let (glyph, chart) = try MarkFixture.composed()
    #expect(glyph == web.glyph)
    #expect(Rules.mansionName(glyph.natal) == web.name)
    #expect(chart.guardian.rawValue == v.guardian)
    #expect(GUARDIANS[chart.guardian].bija == v.bijaFromCopy)
}

@Test func theMarkIsTheWebsSizeAndMatchesItsGolden() throws {
    // A's glyph, and A's name for its star (no name handed in).
    let glyph = try MarkFixture.composed().glyph
    let png = try #require(MarkImage.png(glyph))
    try FrameFiles.write(png, "mark.png")
    let px = try #require(PixelGrid(png: png))
    #expect(px.width == 1080)
    #expect(px.height == 1620)
    #expect(px.sha256 == golden)
}

@Test func theMarkIsDrawnTheSameEveryTime() throws {
    let (glyph, name) = try MarkFixture.load()
    let a = try #require(MarkImage.png(glyph, starName: name))
    let b = try #require(MarkImage.png(glyph, starName: name))
    #expect(a == b)
    #expect(MarkImage.png(glyph) == a, "Rules.mansionName gives the web's name")
    let other = try #require(MarkImage.png(glyph, starName: "The Basket"))
    #expect(PixelGrid(png: other)?.sha256 != PixelGrid(png: a)?.sha256)
}

@Test func theMarkSitsWhereTheWebPutsIt() throws {
    let (glyph, name) = try MarkFixture.load()
    let png = try #require(MarkImage.png(glyph, starName: name))
    let px = try #require(PixelGrid(png: png))
    // The box at x2.7 from (135, 150): a unit point (u, v) is pixel (135 + 2.7u, 150 + 2.7v).
    func at(_ u: Double, _ v: Double) -> (r: Int, g: Int, b: Int) { px.rgb(Int(135 + 2.7 * u), Int(150 + 2.7 * v)) }
    // The moving line (the second from the bottom, whole) is cinnabar across the middle.
    #expect(glyph.moving == 2 && glyph.lines[1] == 1)
    let moving = at(150, 172 + 24 * 4 + 3.5)
    #expect(moving.r > 150 && moving.g < 90)
    // The bottom line is broken: dark at the centre, pearl at its ends.
    #expect(glyph.lines[0] == 0)
    let gap = at(150, 172 + 24 * 5 + 3.5)
    #expect(gap.r < 60)
    let end = at(150 - 50, 172 + 24 * 5 + 3.5)
    #expect(end.r > 180 && end.g > 170)
    // The seal's outer ring, cinnabar, at its rim; its centre is the syllable's, not the ground's.
    let rim = at(150 - 38, 74)
    #expect(rim.r > 120 && rim.g < 90)
    // The ground at a corner is the night lacquer.
    let corner = px.rgb(2, 2)
    #expect(corner.r < 20 && corner.g < 20 && corner.b < 24)
}
