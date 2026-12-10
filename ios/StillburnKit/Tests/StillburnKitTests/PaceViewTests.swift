// How the stage paces what it draws (D; architecture.md 2.2, map-look 4.2). S0 wrote the first case (S0 review SF2):
// a screen fades in and out over 550 stage ms on the CSS `ease` curve, as app.css's transition does. D adds the rest.

import Testing
@testable import StillburnKit

@Test func screensFadeOverTheWebsTimeOnItsCurve() {
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 1000) == 0)
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 1550) == 1)
    #expect(ScreenFade.opacity(enteredAt: 1000, leftAt: nil, t: 9000) == 1)
    #expect(ScreenFade.opacity(enteredAt: 0, leftAt: 2000, t: 2000) == 1)
    #expect(ScreenFade.opacity(enteredAt: 0, leftAt: 2000, t: 2550) == 0)
    // cubic-bezier(.25, .1, .25, 1) at a half and a quarter of the way.
    #expect(abs(ScreenFade.opacity(enteredAt: 0, leftAt: nil, t: 275) - 0.80240338758) < 1e-9)
    #expect(abs(Ease.css(0.25) - 0.40851059136) < 1e-9)
}
