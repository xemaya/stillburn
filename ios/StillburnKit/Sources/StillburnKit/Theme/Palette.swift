// The web's colours by their CSS names (D; architecture.md 3.12, map-look 1.1). S0 filled in the values (S0 review E5):
// they are app.css's tokens and the light literals the CSS and JS write inline, constants rather than design work,
// so E's scenes compile and render against the final names before D lands. Keep the literals as they are: do not
// round them into the tokens. Alphas that vary by use (the warm glow's .34, .18, .55, ...) are applied where used.

import SwiftUI

public enum Palette {
    // Tokens (app.css:9-25).
    public static let night = rgb(0x0B0C0E)
    public static let pearl = rgb(0xEAE6DD)
    public static let pearlDim = rgb(0xEAE6DD, 0.66)
    public static let pearlFaint = rgb(0xEAE6DD, 0.40)
    public static let hair = rgb(0xEAE6DD, 0.16)
    public static let mint = rgb(0xC9E7E2)
    public static let paper = rgb(0xF3EFE6)
    public static let cinnabar = rgb(0xC8372D)
    public static let cinnabarDeep = rgb(0xB32821)
    public static let ember = rgb(0xD96B27)

    // The ground: radial-gradient(130% 90% at 50% 36%, #17181C 0%, #0F1013 46%, #08090A 100%); the sheet's is flat.
    public static let groundCentre = rgb(0x17181C)
    public static let groundMiddle = rgb(0x0F1013)
    public static let groundEdge = rgb(0x08090A)
    public static let sheetGround = rgb(0x090A0C)

    // The light literals (map-look 1.1).
    /// The lit orb's core: #FFFBF2 -> #F5E9D2 -> transparent (stops 0 / 38 % / 72 %).
    public static let orbCore = rgb(0xFFFBF2)
    public static let orbCoreEdge = rgb(0xF5E9D2)
    /// rgba(242,226,196, a): every warm glow (orb .34, object .18 / lifted .55, eye ring .16, lot line .35, ...).
    public static let warm = rgb(0xF2E2C4)
    /// Tonight's star and the lit night dots; their glow is `starGlow` (.9 for the star, .7 for the dots).
    public static let star = rgb(0xFFF6E4)
    public static let starGlow = rgb(0xFFF0D2)
    /// rgba(245,231,205, a): door light (.55 spill, .9 open border, .22 open glow); the chosen card (.7, .10).
    public static let doorLight = rgb(0xF5E7CD)
    /// The open door's inner light.
    public static let doorInner = rgb(0xFAF0DC, 0.85)
    /// The gold orb: #FFF6DC -> #F4CF7E (stops 0 / 40 % / 72 %); gold dots #F4CF7E; gold glow rgba(244,207,126, a).
    public static let goldCore = rgb(0xFFF6DC)
    public static let gold = rgb(0xF4CF7E)
    /// The eye's glint and its ring.
    public static let glint = rgb(0xFFF8EA)
    public static let glintRing = rgb(0xFFF4DC, 0.8)
    /// A point of light: the mark's tracing point, the knot's heart.
    public static let point = rgb(0xFFF6E4, 0.95)
    /// Words turning to light (default), the scattered lights.
    public static let light = rgb(0xF6ECD8)
    /// The vow's words going into the gold lamp.
    public static let vowLight = rgb(0xF6D79A)
    /// Flares: the default, after a gift or a traced mark, when an eye opens.
    public static let flare = rgb(0xFFF4DE)
    public static let flareGift = rgb(0xF6C9A8)
    public static let flareEye = rgb(0xFF8E7E)
    /// An ember cools from `ember` to ash at 55 % of its life.
    public static let ash = rgb(0x6E5A4E)
    /// The knot's line.
    public static let knotLine = rgb(0xEDE3CF)
    /// The haze over the plate and its blobs (light, dark, and the clear they fade to).
    public static let haze = rgb(0xCDCFCD, 0.93)
    public static let hazeLight = rgb(0xF0F0EC, 0.35)
    public static let hazeDark = rgb(0x969A9C, 0.28)
    public static let hazeClear = rgb(0xC8C8C8, 0)
    /// The shadow cards' fill.
    public static let shadowCard = rgb(0xFFFFFF, 0.015)
    /// The card's glow is its engraving blurred and warmed (css `img.glow { filter: blur(14px) sepia(.35) }`).
    public static let glowTint = rgb(0xFFEDCC)
    /// A drop shadow (the four objects at rest, `drop-shadow(0 6px 10px rgba(0,0,0,.55))`); also the mask a layer
    /// is cut with.
    public static let shade = rgb(0x000000)
    /// fx.js PETAL: the four colours the petals fall in.
    public static let petals = [rgb(0xFFF6EC), rgb(0xFCE4E2), rgb(0xF6E9C8), rgb(0xFFFAF4)]
    /// dust.js: the film at the card's edges, rgba(150,146,138, .42 at most).
    public static let dustFilm = rgb(0x96928A)
    /// `button.lamp-row:active`.
    public static let pressed = rgb(0xEAE6DD, 0.06)

    /// dust.js: a speck, rgb(tone, tone - 4, tone - 10), tone 136 to 175.
    public static func dustSpeck(_ tone: Double) -> Color {
        Color(.sRGB, red: tone / 255, green: (tone - 4) / 255, blue: (tone - 10) / 255)
    }

    /// An sRGB colour from 0xRRGGBB and an alpha.
    static func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

// D: the names the controls use, and the pearl ladder (map-look 1.1, 3.x). Every pearl alpha on screen is one of the
// ladder's steps; rules-look.mjs holds the literal alphas in Kit code to it.
extension Palette {
    /// The pearl opacities the web uses, and no others (map-look 1.1).
    public static let pearlLadder: [Double] = [1, 0.8, 0.7, 0.66, 0.6, 0.55, 0.5, 0.40, 0.35, 0.32, 0.30, 0.28, 0.22, 0.20, 0.16,
                                               0.13, 0.06, 0.035, 0.03]

    /// Pearl at one of the ladder's steps (`pearlLadder`); any other alpha is drawn at the nearest step.
    public static func pearl(_ alpha: Double) -> Color {
        let step = pearlLadder.min { abs($0 - alpha) < abs($1 - alpha) } ?? alpha
        return rgb(0xEAE6DD, step)
    }

    /// Faint text (pearl .40), or .66 under Increase Contrast (Q31: nothing a reader needs is drawn faint then).
    public static func faint(_ access: Access) -> Color { access.increaseContrast ? pearlDim : pearlFaint }

    /// The hairline (pearl .16), or .32 under Increase Contrast, so borders and underlines stay visible.
    public static func hairline(_ access: Access) -> Color { access.increaseContrast ? buttonBorder : hair }

    /// `.btn`'s border: 1 pt, pearl .32.
    public static let buttonBorder = rgb(0xEAE6DD, 0.32)
    /// `.btn:active`'s fill.
    public static let pressFill = rgb(0xEAE6DD, 0.06)
    /// The door's frame (.28) and the light rising in it (.035 at its foot).
    public static let doorFrame = rgb(0xEAE6DD, 0.28)
    public static let doorFoot = rgb(0xEAE6DD, 0.035)
    /// The chosen card: border rgba(245,231,205,.7), glow .10.
    public static let cardChosen = rgb(0xF5E7CD, 0.7)
    public static let cardGlow = rgb(0xF5E7CD, 0.10)
    /// The notice's ticks: border .22, on .5 with a .03 fill, the box's ring .6.
    public static let tickBorder = rgb(0xEAE6DD, 0.22)
    public static let tickOn = rgb(0xEAE6DD, 0.5)
    public static let tickFill = rgb(0xEAE6DD, 0.03)
    public static let tickRing = rgb(0xEAE6DD, 0.6)
    /// The date selects' underline and the help lines' borders (.3).
    public static let line30 = rgb(0xEAE6DD, 0.30)
    /// The links' underline (.35).
    public static let linkLine = rgb(0xEAE6DD, 0.35)
    /// The paper line on the clearing: border paper .3, fill paper .045.
    public static let paperBorder = rgb(0xF3EFE6, 0.3)
    public static let paperFill = rgb(0xF3EFE6, 0.045)
    /// The privacy cover's ground: the night, opaque.
    public static let cover = rgb(0x0B0C0E)
}

// D: the palette outside SwiftUI and between two names. What is drawn into a bitmap (the kept mark's picture) takes
// its colours through `cg`, and a colour on its way from one name to another (an ember cooling to ash) through `mix`,
// so every colour literal stays in this file (rules-look.mjs).
extension Palette {
    private static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    /// A palette colour as a Core Graphics colour in sRGB, at its own alpha or at `opacity`.
    public static func cg(_ color: Color, opacity: Double? = nil) -> CGColor {
        let resolved = color.resolve(in: EnvironmentValues()).cgColor
        let c = resolved.converted(to: srgb, intent: .defaultIntent, options: nil) ?? resolved
        guard let opacity else { return c }
        return c.copy(alpha: opacity) ?? c
    }

    /// The colour `k` (0...1) of the way from `a` to `b`, mixed in sRGB as the web's CSS and canvas mix (Color.mix is
    /// iOS 18). The alpha is mixed too, unless `opacity` is given.
    public static func mix(_ a: Color, _ b: Color, _ k: Double, opacity: Double? = nil) -> Color {
        let x = components(a), y = components(b), k = min(1, max(0, k))
        func at(_ i: Int) -> Double { x[i] + (y[i] - x[i]) * k }
        return Color(.sRGB, red: at(0), green: at(1), blue: at(2), opacity: opacity ?? at(3))
    }

    /// Red, green, blue and alpha in sRGB, 0...1.
    public static func components(_ color: Color) -> [Double] {
        let c = (cg(color).components ?? []).map(Double.init)
        return c.count >= 4 ? Array(c.prefix(4)) : [0, 0, 0, 1]
    }
}
