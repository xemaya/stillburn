// The grain over everything (E; map-look 1.7, app.css body::after): a noise tile, repeated, drawn at .06 by
// StageFrame. Always still. The tile is the web's 180 pt fractal noise, rendered at 2x and 3x (Resources/Art).

import SwiftUI
import ImageIO
import StillburnFlow

struct Grain: View {
    let stage: Stage
    let t: StageMS
    @Environment(\.displayScale) private var scale

    var body: some View {
        if let tile = Art.image("grain-tile", scale: scale) {
            Rectangle().fill(.image(tile, scale: 1))
        }
    }
}

/// The pictures in Resources/Art, at 2x or 3x.
enum Art {
    private static var cache: [String: CGImage] = [:]

    /// `name@2x.png` or `name@3x.png`, as a SwiftUI image of the right point size.
    static func image(_ name: String, scale: CGFloat) -> Image? {
        let s = scale > 2 ? 3 : 2
        guard let cg = cgImage(name, scale: s) else { return nil }
        return Image(decorative: cg, scale: CGFloat(s))
    }

    static func cgImage(_ name: String, scale s: Int) -> CGImage? {
        let key = "\(name)@\(s)x"
        if let c = cache[key] { return c }
        guard let url = Bundle.module.url(forResource: key, withExtension: "png")
                ?? Bundle.module.url(forResource: key, withExtension: "png", subdirectory: "Art"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        cache[key] = img
        return img
    }
}
