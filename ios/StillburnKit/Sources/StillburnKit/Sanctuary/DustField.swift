import SwiftUI
import CoreGraphics

/// The settled dust on a shrine card: a bitmap that the finger erases.
/// Pure CoreGraphics, so the wiping and "is it clear yet" logic can be tested
/// without a screen.
public final class DustField {
    public let size: CGSize
    private let scale: CGFloat
    private let ctx: CGContext
    private let eraser: CGGradient
    /// How much dust lay on the card before anything was wiped.
    private var settled = 0.0

    /// Share of the dust that must be wiped before the rest lifts away: a
    /// couple of passes of the hand, not a scrubbing.
    public static let clearThreshold = 0.3

    public init?(size: CGSize, scale: CGFloat = 2, amount: Double, seed: UInt64 = 7) {
        let w = max(1, Int(size.width * scale)), h = max(1, Int(size.height * scale))
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let eraser = CGGradient(colorsSpace: space,
                                      colors: [CGColor(red: 0, green: 0, blue: 0, alpha: 0.85),
                                               CGColor(red: 0, green: 0, blue: 0, alpha: 0)] as CFArray,
                                      locations: [0, 1]) else { return nil }
        self.size = size
        self.scale = scale
        self.ctx = ctx
        self.eraser = eraser
        paint(amount: amount, seed: seed)
    }

    /// Dust is not a grey sheet. A thin veil lies everywhere, it gathers in
    /// drifts and along the edges, and here and there the plate still shows
    /// through. Only the untouched card of the first unveiling (amount above
    /// 0.8) is close to opaque.
    private func paint(amount: Double, seed: UInt64) {
        var rng = SeededGenerator(seed: seed)
        let w = CGFloat(ctx.width), h = CGFloat(ctx.height)
        let space = CGColorSpaceCreateDeviceRGB()
        let dust: (CGFloat) -> CGColor = { CGColor(red: 158 / 255, green: 153 / 255, blue: 142 / 255, alpha: $0) }
        let veil = min(0.97, 0.14 + amount * 0.42 + max(0, amount - 0.8) * 3.4)
        ctx.setFillColor(dust(veil))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // drifts: two in three lie against an edge
        for i in 0..<24 {
            let r = CGFloat.random(in: 50...150, using: &rng) * scale
            var x = CGFloat.random(in: 0...w, using: &rng), y = CGFloat.random(in: 0...h, using: &rng)
            switch i % 6 {
            case 0: x = .random(in: 0...(w * 0.1), using: &rng)
            case 1: x = w - .random(in: 0...(w * 0.1), using: &rng)
            case 2: y = .random(in: 0...(h * 0.08), using: &rng)
            case 3: y = h - .random(in: 0...(h * 0.08), using: &rng)
            default: break
            }
            let depth = CGFloat(0.1 + amount * 0.34) * .random(in: 0.5...1, using: &rng)
            if let drift = CGGradient(colorsSpace: space, colors: [dust(depth), dust(0)] as CFArray, locations: [0, 1]) {
                let c = CGPoint(x: x, y: y)
                ctx.drawRadialGradient(drift, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
            }
        }

        // thin places toward the middle, where the Guardian shows through
        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        for _ in 0..<8 {
            let r = CGFloat.random(in: 45...115, using: &rng) * scale
            let c = CGPoint(x: w * .random(in: 0.2...0.8, using: &rng), y: h * .random(in: 0.18...0.82, using: &rng))
            let thin = CGFloat(max(0, 1.1 - amount)) * .random(in: 0.3...0.6, using: &rng)
            if let gap = CGGradient(colorsSpace: space, colors: [CGColor(red: 0, green: 0, blue: 0, alpha: thin),
                                                                  CGColor(red: 0, green: 0, blue: 0, alpha: 0)] as CFArray,
                                    locations: [0, 1]) {
                ctx.drawRadialGradient(gap, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
            }
        }
        ctx.restoreGState()

        // soft mottling
        for _ in 0..<260 {
            ctx.setFillColor(red: .random(in: 200...230, using: &rng) / 255, green: .random(in: 196...220, using: &rng) / 255,
                             blue: .random(in: 182...202, using: &rng) / 255, alpha: .random(in: 0...0.03, using: &rng))
            let r = CGFloat.random(in: 4...50, using: &rng) * scale
            let x = CGFloat.random(in: 0...w, using: &rng), y = CGFloat.random(in: 0...h, using: &rng)
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        // grain
        for i in 0..<Int(1600 + amount * 4000) {
            if i % 2 == 0 { ctx.setFillColor(red: 0.94, green: 0.925, blue: 0.886, alpha: 0.16) }
            else { ctx.setFillColor(red: 0.235, green: 0.227, blue: 0.212, alpha: 0.14) }
            ctx.fill(CGRect(x: CGFloat.random(in: 0...w, using: &rng), y: CGFloat.random(in: 0...h, using: &rng), width: scale, height: scale))
        }
        settled = mass()
    }

    /// Wipe along a stroke. Points are in view coordinates (origin top-left).
    public func wipe(from a: CGPoint, to b: CGPoint, radius: CGFloat = 34) {
        let dist = hypot(b.x - a.x, b.y - a.y), step: CGFloat = 9
        var t: CGFloat = 0
        repeat {
            let k = dist > 0 ? t / dist : 0
            dab(CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k), radius: radius)
            t += step
        } while t < dist
        dab(b, radius: radius)
    }

    private func dab(_ p: CGPoint, radius: CGFloat) {
        let c = CGPoint(x: p.x * scale, y: CGFloat(ctx.height) - p.y * scale)
        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        ctx.drawRadialGradient(eraser, startCenter: c, startRadius: 0, endCenter: c, endRadius: radius * scale, options: [])
        ctx.restoreGState()
    }

    /// The dust still lying on the card: its opacity, sampled across the bitmap.
    private func mass() -> Double {
        guard let data = ctx.data else { return 0 }
        let pixels = data.bindMemory(to: UInt8.self, capacity: ctx.bytesPerRow * ctx.height)
        var sum = 0
        var i = 3
        let end = ctx.bytesPerRow * ctx.height
        while i < end {
            sum += Int(pixels[i])
            i += 4 * 23
        }
        return Double(sum)
    }

    /// Share of the dust that has been wiped away, 0...1. It is measured
    /// against what lay there to begin with, so thin dust needs as much of a
    /// wipe as thick dust does.
    public func clarity() -> Double {
        guard settled > 0 else { return 1 }
        return max(0, 1 - mass() / settled)
    }

    public var isClear: Bool { clarity() >= Self.clearThreshold }

    public func makeImage() -> CGImage? { ctx.makeImage() }
}

/// Small deterministic generator so the dust looks the same on every launch.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

/// The untouched dust for a given card size and depth. Painting it is the
/// expensive part (thousands of specks), and a view's initialiser runs on every
/// update of its parent, so it is painted once and reused.
@MainActor
private enum DustCache {
    private static var images: [String: CGImage] = [:]

    static func image(size: CGSize, amount: Double) -> CGImage? {
        let key = "\(Int(size.width))x\(Int(size.height))@\(Int(amount * 1000))"
        if let hit = images[key] { return hit }
        let made = DustField(size: size, amount: amount)?.makeImage()
        if images.count > 6 { images.removeAll() }
        images[key] = made
        return made
    }
}

/// The dust as a view: drag to wipe. Once enough is gone the rest lifts away.
struct DustLayer: View {
    let size: CGSize
    let amount: Double
    let onClear: () -> Void

    @State private var field: DustField?
    @State private var image: CGImage?
    @State private var last: CGPoint?
    @State private var lifted: Bool
    @State private var strokes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(size: CGSize, amount: Double, onClear: @escaping () -> Void) {
        self.size = size
        self.amount = amount
        self.onClear = onClear
        _image = State(initialValue: amount > 0 ? DustCache.image(size: size, amount: amount) : nil)
        _lifted = State(initialValue: amount <= 0)
    }

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().frame(width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .opacity(lifted ? 0 : 1)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard !lifted else { return }
                // The bitmap that takes the wiping is made on the first touch;
                // it starts out identical to the cached image shown until then.
                if field == nil { field = DustField(size: size, amount: amount) }
                guard let field else { return }
                // A hand's width on any card: the plate is far larger than it once was.
                field.wipe(from: last ?? value.location, to: value.location, radius: max(34, size.width * 0.13))
                last = value.location
                image = field.makeImage()
                strokes += 1
                if strokes % 6 == 0 { check() }
            }
            .onEnded { _ in
                last = nil
                check()
            })
        .allowsHitTesting(!lifted)
        // Wiping is a drag, which VoiceOver and Switch Control cannot perform:
        // for them the dust is one element that clears when activated.
        .accessibilityElement()
        .accessibilityLabel("Dust on the card")
        .accessibilityHint("Clears the dust")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { lift() }
        .accessibilityHidden(lifted)
    }

    private func check() {
        guard let field, !lifted, field.isClear else { return }
        lift()
    }

    private func lift() {
        guard !lifted else { return }
        Haptics.tap()
        withAnimation(.easeOut(duration: reduceMotion ? 0.3 : 1.4)) { lifted = true }
        onClear()
    }
}
