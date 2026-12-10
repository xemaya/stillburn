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

    /// An sRGB colour from 0xRRGGBB and an alpha.
    static func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}
