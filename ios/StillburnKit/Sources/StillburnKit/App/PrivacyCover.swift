// The privacy cover (D; deviation privacy-cover, E3): while the app is not active, the night covers the stage, so the
// app switcher's picture holds none of her words. AppModel.covered mirrors FlowHost.covered (S0 review D7).

import SwiftUI

struct PrivacyCover: View {
    var body: some View {
        GeometryReader { g in
            // map-look 1.1's ground, the same radial fall-off as the stage's, without its life.
            RadialGradient(colors: [Palette.groundCentre, Palette.groundMiddle, Palette.groundEdge], center: UnitPoint(x: 0.5, y: 0.3),
                           startRadius: 0, endRadius: max(g.size.width, g.size.height) * 0.75)
                .background(Palette.cover)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(true)
    }
}
