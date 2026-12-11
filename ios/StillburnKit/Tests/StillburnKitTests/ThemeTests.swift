// The look's constants against map-look (D; architecture.md 3.12): the palette of 1.1 to the byte, the pearl ladder,
// what Increase Contrast raises (Q31), the bundled faces and their roles (1.2), and haptics off by default (Q29).

import Testing
import SwiftUI
@testable import StillburnKit

@Suite struct ThemeTests {
    /// A colour as 0-255 sRGB channels and its alpha, rounded as the CSS writes them.
    private func rgba(_ c: Color) -> [Double] {
        let v = Palette.components(c)
        return [(v[0] * 255).rounded(), (v[1] * 255).rounded(), (v[2] * 255).rounded(), (v[3] * 1000).rounded() / 1000]
    }

    private func hex(_ h: UInt32, _ a: Double = 1) -> [Double] {
        [Double((h >> 16) & 0xFF), Double((h >> 8) & 0xFF), Double(h & 0xFF), a]
    }

    @Test func theTokensAreAppCss() {
        // app.css:9-25 (map-look 1.1): name, value.
        let tokens: [(Color, [Double])] = [
            (Palette.night, hex(0x0B0C0E)), (Palette.pearl, hex(0xEAE6DD)), (Palette.pearlDim, hex(0xEAE6DD, 0.66)),
            (Palette.pearlFaint, hex(0xEAE6DD, 0.40)), (Palette.hair, hex(0xEAE6DD, 0.16)), (Palette.mint, hex(0xC9E7E2)),
            (Palette.paper, hex(0xF3EFE6)), (Palette.cinnabar, hex(0xC8372D)), (Palette.cinnabarDeep, hex(0xB32821)),
            (Palette.ember, hex(0xD96B27)),
        ]
        for (c, want) in tokens { #expect(rgba(c) == want) }
    }

    @Test func theGroundAndTheLightsAreTheWebsLiterals() {
        // The ground (app.css:36-43) and the sheet; then the light colours the CSS and JS write inline (map-look 1.1).
        let literals: [(Color, [Double])] = [
            (Palette.groundCentre, hex(0x17181C)), (Palette.groundMiddle, hex(0x0F1013)), (Palette.groundEdge, hex(0x08090A)),
            (Palette.sheetGround, hex(0x090A0C)),
            (Palette.orbCore, hex(0xFFFBF2)), (Palette.orbCoreEdge, hex(0xF5E9D2)), (Palette.warm, [242, 226, 196, 1]),
            (Palette.star, hex(0xFFF6E4)), (Palette.starGlow, [255, 240, 210, 1]), (Palette.doorLight, [245, 231, 205, 1]),
            (Palette.doorInner, [250, 240, 220, 0.85]), (Palette.goldCore, hex(0xFFF6DC)), (Palette.gold, hex(0xF4CF7E)),
            (Palette.glint, hex(0xFFF8EA)), (Palette.glintRing, [255, 244, 220, 0.8]), (Palette.point, [255, 246, 228, 0.95]),
            (Palette.light, hex(0xF6ECD8)), (Palette.vowLight, hex(0xF6D79A)), (Palette.flare, hex(0xFFF4DE)),
            (Palette.flareGift, hex(0xF6C9A8)), (Palette.flareEye, hex(0xFF8E7E)), (Palette.ash, hex(0x6E5A4E)),
            (Palette.knotLine, hex(0xEDE3CF)), (Palette.haze, [205, 207, 205, 0.93]), (Palette.hazeLight, [240, 240, 236, 0.35]),
            (Palette.hazeDark, [150, 154, 156, 0.28]), (Palette.hazeClear, [200, 200, 200, 0]),
            (Palette.shadowCard, [255, 255, 255, 0.015]),
        ]
        for (c, want) in literals { #expect(rgba(c) == want) }
    }

    @Test func everyPearlIsOnTheLadder() {
        #expect(Palette.pearlLadder == [1, 0.8, 0.7, 0.66, 0.6, 0.55, 0.5, 0.40, 0.35, 0.32, 0.30, 0.28, 0.22, 0.20, 0.16, 0.13, 0.06,
                                        0.035, 0.03])
        // The controls' pearls (map-look 3.x), each a step.
        for c in [Palette.buttonBorder, Palette.pressFill, Palette.doorFrame, Palette.doorFoot, Palette.tickBorder, Palette.tickOn,
                  Palette.tickFill, Palette.tickRing, Palette.line30, Palette.linkLine] {
            let v = rgba(c)
            #expect(Array(v.prefix(3)) == [234, 230, 221])
            #expect(Palette.pearlLadder.contains { abs($0 - v[3]) < 0.0005 })
        }
        // An alpha off the ladder is drawn at the nearest step.
        #expect(rgba(Palette.pearl(0.41))[3] == 0.4)
        #expect(rgba(Palette.pearl(0.15))[3] == 0.16)
    }

    @Test func increaseContrastRaisesWhatIsFaint() {
        // Q31: faint text goes to .66 and hairlines to .32 when the system asks for more contrast.
        #expect(Palette.faint(Access()) == Palette.pearlFaint)
        #expect(Palette.faint(Access(increaseContrast: true)) == Palette.pearlDim)
        #expect(Palette.hairline(Access()) == Palette.hair)
        #expect(Palette.hairline(Access(increaseContrast: true)) == Palette.buttonBorder)
    }

    @Test func coreGraphicsAndBlendsKeepThePalette() {
        // Palette.cg: the same sRGB channels, at the colour's own alpha or the one asked for.
        let ember = Palette.cg(Palette.ember)
        #expect(ember.colorSpace?.name == CGColorSpace.sRGB)
        #expect((ember.components ?? []).map { ($0 * 255).rounded() } == [0xD9, 0x6B, 0x27, 255])
        #expect(abs((Palette.cg(Palette.pearl, opacity: 0.55).components ?? [])[3] - 0.55) < 1e-6)
        // Palette.mix: in sRGB, as CSS and canvas mix, so an ember cools to ash as fx.js draws it.
        #expect(rgba(Palette.mix(Palette.ember, Palette.ash, 0)) == hex(0xD96B27))
        #expect(rgba(Palette.mix(Palette.ember, Palette.ash, 1)) == hex(0x6E5A4E))
        let mid = Palette.components(Palette.mix(Palette.ember, Palette.ash, 0.5))
        #expect(abs(mid[0] - (0xD9 + 0x6E) / 2 / 255.0) < 1e-6)
        #expect(abs(mid[1] - (0x6B + 0x5A) / 2 / 255.0) < 1e-6)
        #expect(abs(mid[2] - (0x27 + 0x4E) / 2 / 255.0) < 1e-6)
        #expect(rgba(Palette.mix(Palette.ember, Palette.ash, 2)) == hex(0x6E5A4E))
        #expect(rgba(Palette.mix(Palette.pearl, Palette.pearl, 0.3, opacity: 0.2))[3] == 0.2)
    }

    @Test func theFacesAreTheBundledOnes() {
        // map-look 1.2: the five files in Resources/Fonts register, and every family resolves to its own face, not
        // the fallback.
        #expect(Faces.register())
        for family in [Faces.Family.cormorant, .cormorantItalic, .inter, .mono, .deva] {
            #expect(Faces.has(Faces.instance(family, .regular)), "\(family)")
        }
    }

    @Test func theRolesAreTheCss() {
        // A few of 1.2's roles: the voice follows the viewport within its clamp, the meta is the mono label.
        #expect(abs(TextRole.voiceSmall(.pro).size - 22.512) < 1e-9)
        #expect(TextRole.voiceSmall(.se).size == 21)
        #expect(abs(TextRole.voiceSmall(.max).size - 24.64) < 1e-9)
        let meta = TextRole.meta
        #expect(meta.family == .mono && meta.size == 10.5 && meta.uppercase && meta.tracking == 0.22 && meta.lineHeight == 1.7)
        #expect(TextRole.code.family == .mono && TextRole.code.uppercase)
        // Bold Text draws one weight heavier.
        #expect(meta.drawnWeight(bold: true) == Faces.bolder(meta.weight))
    }

    @Test func hapticsAreOffUntilAskedFor() {
        // Q29: off by default; when on, each moment has its strength.
        #expect(!SystemHaptics.defaultEnabled)
        #expect(!SystemHaptics().enabled)
        #expect(SystemHaptics.intensity(.stamp) == 0.9)
        #expect(SystemHaptics.intensity(.tick) == 0.35)
    }
}
