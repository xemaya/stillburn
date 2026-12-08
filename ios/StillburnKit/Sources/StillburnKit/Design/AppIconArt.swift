import SwiftUI

/// The app's icon, drawn from the Compass: a gilt ring over the turning
/// stars, the keeper's cinnabar mark at its head and the pearl of the moon
/// partway round. Three shapes, so it still reads at the size of a fingertip.
/// Rendered to PNG by `StillburnSnapshots`; `ios/make-icon.sh` flattens it
/// into the asset catalog (an icon has no transparency).
public struct AppIconArt: View {
    public init() {}

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let d = side * 0.64, weight = side * 0.026
            let radius = d / 2 - weight / 2
            let angle = Angle.degrees(0.64 * 360 - 90).radians
            let moon = CGSize(width: radius * cos(angle), height: radius * sin(angle))
            ZStack {
                RadialGradient(colors: [Color(hex: 0x1B1D22), Color(hex: 0x0A0B0D)],
                               center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: side * 0.7)
                if let disc = CompassArt.disc {
                    Image(decorative: disc, scale: 1).resizable().scaledToFit()
                        .frame(width: d * 0.9, height: d * 0.9).opacity(0.5)
                }
                Circle().strokeBorder(Palette.foil, lineWidth: weight)   // checker: the icon's one ring, gilt itself
                    .frame(width: d, height: d)
                Circle().fill(RadialGradient(colors: [Palette.cinnabar, Palette.cinnabarDeep], center: UnitPoint(x: 0.4, y: 0.35),
                                             startRadius: 0, endRadius: side * 0.05))
                    .frame(width: side * 0.082, height: side * 0.082)
                    .offset(y: -radius)
                Circle().fill(Palette.pearl.opacity(0.3))
                    .frame(width: side * 0.15, height: side * 0.15).blur(radius: side * 0.025)
                    .offset(moon)
                Circle().fill(RadialGradient(colors: [.white, Palette.pearl], center: UnitPoint(x: 0.38, y: 0.35),
                                             startRadius: 0, endRadius: side * 0.045))
                    .frame(width: side * 0.068, height: side * 0.068)
                    .offset(moon)
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
