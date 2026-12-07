import SwiftUI
import ImageIO

/// The two objects that stand before the Guardian: the incense burner and the
/// cinnabar seal. Both are cut-outs with their own alpha.
enum ShrineArt {
    private static func load(_ name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    static let censer = load("censer")
    static let seal = load("seal")

    /// Width over height of the censer image (assets/shrine/process_shrine.py).
    /// The stick stands in the middle and its tip is the top of the image.
    static let censerAspect: CGFloat = 300.0 / 431.0
}

/// The burner with its stick of incense. The ember at the tip is drawn here
/// so it can glow.
struct CenserView: View {
    let width: CGFloat
    /// The ember brightens while incense is burning.
    let lit: Bool

    var height: CGFloat { width / ShrineArt.censerAspect }

    var body: some View {
        ZStack(alignment: .top) {
            if let censer = ShrineArt.censer {
                Image(decorative: censer, scale: 1).resizable()
            } else {
                Censer().stroke(Palette.ivory.opacity(0.62), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                    .padding(.top, height * 0.5)
            }
            Circle().fill(Palette.ember)
                .frame(width: 3, height: 3)
                .shadow(color: Palette.ember.opacity(lit ? 0.95 : 0.5), radius: lit ? 5 : 2)
                .opacity(lit ? 1 : 0.75)
                .offset(y: -1)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
