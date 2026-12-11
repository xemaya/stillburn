// Rendering (D; architecture.md 6): StageView under ImageRenderer at a fixed stage time, a phone size and a variant,
// with `\.renderMode = .snapshot` (platform controls draw their faces, scroll containers lie flat). Every item's frame
// is read back through ItemBoundsKey, for the layout and overflow checks. PNG in and out, and the pixel count of the
// unsupported-view yellow.

import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import StillburnFlow
import StillburnKit

/// A phone size (§6 Sizes).
struct PhoneSize: Hashable {
    let name: String
    let metrics: Metrics

    static let all: [PhoneSize] = [PhoneSize(name: "pro", metrics: .pro), PhoneSize(name: "se", metrics: .se),
                                   PhoneSize(name: "max", metrics: .max)]
    static func named(_ n: String) -> PhoneSize? { all.first { $0.name == n } }

    static func == (a: PhoneSize, b: PhoneSize) -> Bool { a.name == b.name }
    func hash(into h: inout Hasher) { h.combine(name) }
}

/// A rendering variant (§6 Variants): the app's own copy of the accessibility settings (R8).
struct Variant: Hashable {
    let name: String
    let access: Access

    static let base = Variant(name: "base", access: Access())
    static let reduce = Variant(name: "reduce", access: Access(reduceMotion: true))
    static let contrast = Variant(name: "contrast", access: Access(increaseContrast: true))
    static let bold = Variant(name: "bold", access: Access(boldText: true))
    static let all = [base, reduce, contrast, bold]
    static func named(_ n: String) -> Variant? { all.first { $0.name == n } }

    /// The file-name suffix: none for base.
    var suffix: String { self == .base ? "" : "-" + name }

    static func == (a: Variant, b: Variant) -> Bool { a.name == b.name }
    func hash(into h: inout Hasher) { h.combine(name) }
}

/// One rendered frame: the image, each item's frame in points, its parts' frames ("<item>.<part>"), the strings on
/// screen, the pixels per point, and where the line drawings and the Devanagari are, in points (Art: the OCR leaves
/// them unread).
struct Frame {
    let image: CGImage
    let boxes: [Int: CGRect]
    var parts: [String: CGRect] = [:]
    let texts: [String]
    var scale: Double = 1
    var art: [CGRect] = []
}

/// Collects the item and part frames during the render (ImageRenderer lays out once, synchronously).
final class BoxProbe {
    var boxes: [Int: CGRect] = [:]
    var parts: [String: CGRect] = [:]
    func take(_ b: [Int: CGRect]) -> Bool {
        boxes = b
        return true
    }
    func take(parts p: [String: CGRect]) -> Bool {
        parts = p
        return true
    }
}

enum Renderer {
    /// `canvas`, when given, is a height taller than the phone: the stage keeps the phone's metrics and its screens
    /// lie flat from their tops, so the whole of a scroll screen shows, as the web's full-page captures show it.
    static func render(_ stage: Stage, at t: StageMS, size: Metrics, variant: Variant, scale: Double, drafts: Drafts? = nil,
                       canvas: Double? = nil) -> Frame? {
        let probe = BoxProbe()
        let height = max(canvas ?? size.height, size.height)
        let view = StageView(stage: stage)
            .environment(\.stageTime, .fixed(t))
            .environment(\.metrics, size)
            .environment(\.renderMode, .snapshot)
            .environment(\.access, variant.access)
            .environment(\.legibilityWeight, variant.access.boldText ? .bold : .regular)
            .environment(\.drafts, drafts)
            .environment(\.pageHeight, canvas)
            .overlayPreferenceValue(ItemBoundsKey.self) { anchors in
                GeometryReader { g in
                    let _ = probe.take(anchors.mapValues { g[$0] })
                    Color.clear
                }
            }
            .overlayPreferenceValue(PartBoundsKey.self) { anchors in
                GeometryReader { g in
                    let _ = probe.take(parts: anchors.mapValues { g[$0] })
                    Color.clear
                }
            }
            .frame(width: size.width, height: size.height)
            .frame(width: size.width, height: height, alignment: .top)
            .background(Palette.night)
        let r = ImageRenderer(content: view)
        r.scale = scale
        r.proposedSize = ProposedViewSize(width: size.width, height: height)
        guard let image = r.cgImage else { return nil }
        return Frame(image: image, boxes: probe.boxes, parts: probe.parts, texts: Texts.visible(stage, at: t), scale: scale,
                     art: Art.regions(stage, boxes: probe.boxes, parts: probe.parts))
    }

    /// Any SwiftUI view, at a size (sheets, pairs, the icon). `opaque` drops the alpha channel (the App Store refuses
    /// an icon with one).
    static func image<V: View>(_ view: V, width: Double, height: Double, scale: Double, opaque: Bool = false) -> CGImage? {
        let r = ImageRenderer(content: view.frame(width: width, height: height))
        r.scale = scale
        r.isOpaque = opaque
        r.proposedSize = ProposedViewSize(width: width, height: height)
        return r.cgImage
    }
}

/// The strings on screen at `t`: every item of the live screens and the sheet that has arrived and not vanished.
enum Texts {
    static func visible(_ stage: Stage, at t: StageMS) -> [String] {
        var screens = stage.screens.filter { $0.leftAt == nil }
        if let s = stage.sheet { screens.append(s.screen) }
        var out: [String] = []
        for s in screens {
            for it in s.items where it.at <= t && it.fade == nil && (it.showAt ?? it.at) <= t {
                out += it.content.strings
            }
        }
        return out.filter { !$0.isEmpty }
    }
}

enum PNG {
    static func write(_ image: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw HarnessError("cannot write \(url.lastPathComponent)")
        }
        CGImageDestinationAddImage(d, image, nil)
        guard CGImageDestinationFinalize(d) else { throw HarnessError("cannot write \(url.lastPathComponent)") }
    }

    static func read(_ url: URL) -> CGImage? {
        guard let s = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(s, 0, nil)
    }

    /// The image as RGBA8 bytes (sRGB, premultiplied).
    static func pixels(_ image: CGImage) -> (bytes: [UInt8], width: Int, height: Int) {
        let w = image.width, h = image.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (px, w, h)
    }

    /// Pixels of ImageRenderer's unsupported-view placeholder (#FFCC00, measured on this Mac with a TextField, a
    /// Toggle and a Picker): R9's check. No colour of the palette comes near it.
    static func yellow(_ image: CGImage) -> Int {
        let (px, _, _) = pixels(image)
        var n = 0
        var i = 0
        while i < px.count {
            if px[i] >= 250 && px[i + 1] >= 196 && px[i + 1] <= 212 && px[i + 2] <= 12 && px[i + 3] >= 250 { n += 1 }
            i += 4
        }
        return n
    }
}

struct HarnessError: Error, CustomStringConvertible {
    let description: String
    init(_ s: String) { description = s }
}
