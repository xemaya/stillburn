// The ground (E; map-look 1.7, app.css body::before): night lacquer, lighter a little above the middle:
// radial-gradient(130% 90% at 50% 36%, #17181C 0%, #0F1013 46%, #08090A 100%). Always still.

import SwiftUI
import StillburnFlow

struct Ground: View {
    let stage: Stage
    let t: StageMS

    var body: some View {
        Canvas { ctx, size in
            let rx = size.width * 1.3, ry = size.height * 0.9
            guard rx > 0, ry > 0 else { return }
            let stops = Gradient(stops: [
                .init(color: Palette.groundCentre, location: 0),
                .init(color: Palette.groundMiddle, location: 0.46),
                .init(color: Palette.groundEdge, location: 1),
            ])
            var g = ctx
            g.translateBy(x: size.width * 0.5, y: size.height * 0.36)
            g.scaleBy(x: 1, y: ry / rx)
            let big = CGRect(x: -rx * 2, y: -rx * 2, width: rx * 4, height: rx * 4)
            g.fill(Path(big), with: .radialGradient(stops, center: .zero, startRadius: 0, endRadius: rx))
        }
        .background(Palette.night)
    }
}
