import SwiftUI
import ImageIO

/// The rubbings the wheel is built from: twelve animal roundels, the ring they
/// sit on and the star disc inside it. Each is paper-coloured with the
/// rubbing's brightness as its alpha, so it lies on lacquer like chalk on stone.
enum CompassArt {
    /// Decoded once: the wheel redraws while the sky turns.
    private static let images: [String: CGImage] = {
        var found: [String: CGImage] = [:]
        let names = Branch.allCases.map { "zodiac-" + $0.name.lowercased() } + ["star-disc", "wheel-band"]
        for name in names {
            if let url = Bundle.module.url(forResource: name, withExtension: "png"),
               let source = CGImageSourceCreateWithURL(url as CFURL, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                found[name] = image
            }
        }
        return found
    }()

    static func roundel(_ branch: Branch) -> CGImage? { images["zodiac-" + branch.name.lowercased()] }
    static var disc: CGImage? { images["star-disc"] }
    static var band: CGImage? { images["wheel-band"] }
}

public extension EnvironmentValues {
    /// True when motion should be shown at rest in its end state (headless snapshots).
    @Entry var stillburnAtRest = false
}

/// The twelve signs on a stone ring, the user's own at the top. A pearl bead
/// on the rim marks the sign whose day it is; the sky inside turns slowly.
struct ZodiacWheel: View {
    let natal: Branch
    let day: Branch
    let diameter: CGFloat

    @State private var spin: Double = 0
    @State private var settled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.stillburnAtRest) private var atRest

    // Measured from the band image, as fractions of the wheel's radius.
    private static let innerRim: CGFloat = 0.579
    private static let bandMid: CGFloat = 0.775
    private static let outerRim: CGFloat = 0.965
    private static let roundel: CGFloat = 0.315

    /// Steps clockwise from the top to a sign.
    private func steps(to branch: Branch) -> Int { (branch.rawValue - natal.rawValue + 12) % 12 }

    /// Where the bead rests. On the user's own day it sits just beside the
    /// cinnabar mark instead of covering it.
    private var beadAngle: Double { day == natal ? 13 : Double(steps(to: day)) * 30 }

    var body: some View {
        let r = diameter / 2
        ZStack {
            if let disc = CompassArt.disc {
                Image(decorative: disc, scale: 1).resizable()
                    .frame(width: diameter * Self.innerRim * 1.02, height: diameter * Self.innerRim * 1.02)
                    .rotationEffect(.degrees(spin))
            }
            if let band = CompassArt.band {
                Image(decorative: band, scale: 1).resizable()
                    .frame(width: diameter, height: diameter)
            } else {
                Circle().stroke(Palette.paper.opacity(0.5), lineWidth: 1).padding(r * (1 - Self.outerRim))
                Circle().stroke(Palette.paper.opacity(0.5), lineWidth: 1).padding(r * (1 - Self.innerRim))
            }

            ForEach(Branch.allCases, id: \.self) { branch in
                let own = branch == natal
                let angle = Double(steps(to: branch)) * 30 - 90
                let d = r * Self.roundel * (own ? 1.34 : 1)
                roundel(branch, diameter: d, strength: own ? 1 : (branch == day ? 0.82 : 0.5))
                    .offset(x: r * Self.bandMid * CGFloat(cos(angle * .pi / 180)),
                            y: r * Self.bandMid * CGFloat(sin(angle * .pi / 180)))
                    .zIndex(own ? 1 : 0)
            }

            // The user's mark: a dot of cinnabar on the rim above their sign.
            Circle().fill(Palette.cinnabar)
                .frame(width: max(7, r * 0.045), height: max(7, r * 0.045))
                .offset(y: -r * 0.992)
                .zIndex(2)

            // Today's bead. It slides round the rim to the sign whose day it is.
            bead(max(11, r * 0.07))
                .offset(y: -r * 0.975)
                .rotationEffect(.degrees(settled || atRest ? beadAngle : beadAngle - 42))
                .opacity(settled || atRest ? 1 : 0)
                .zIndex(3)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day == natal
            ? "The wheel of twelve signs. Yours, the \(natal.name), is at the top, and today is its day."
            : "The wheel of twelve signs. Yours, the \(natal.name), is at the top. Today is the day of the \(day.name).")
        .onAppear {
            if reduceMotion {
                settled = true
            } else {
                withAnimation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 1.8).delay(0.35)) { settled = true }
                withAnimation(.linear(duration: 420).repeatForever(autoreverses: false)) { spin = 360 }
            }
        }
    }

    private func roundel(_ branch: Branch, diameter d: CGFloat, strength: Double) -> some View {
        ZStack {
            // Lacquer under the rubbing, so the ring's grain does not show through it.
            Circle().fill(Palette.urushi).padding(d * 0.012)
            if let image = CompassArt.roundel(branch) {
                Image(decorative: image, scale: 1).resizable().opacity(strength)
            } else {
                Circle().stroke(Palette.paper.opacity(0.5 * strength), lineWidth: 1)
                Text(branch.name.prefix(2)).font(SBFont.display(d * 0.36)).foregroundStyle(Palette.paper.opacity(strength))
            }
        }
        .frame(width: d, height: d)
    }

    private func bead(_ d: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Palette.pearl, Color(hex: 0x6F8583)],
                                 center: UnitPoint(x: 0.36, y: 0.3), startRadius: 0, endRadius: d * 0.62))
            .frame(width: d, height: d)
            .shadow(color: Palette.pearl.opacity(0.55), radius: d * 0.45)
            .shadow(color: .black.opacity(0.6), radius: 2, y: 1)
    }
}

/// Screen I. One wheel and one reading: your sign, and what today holds for it.
public struct CompassScreen: View {
    let store: AppStore
    let onward: () -> Void

    public init(store: AppStore, onward: @escaping () -> Void) {
        self.store = store
        self.onward = onward
    }

    /// Room kept below the wheel for the reading.
    private static let textHeight: CGFloat = 232

    public var body: some View {
        let today = store.reading
        let reading = today.reading
        GeometryReader { geo in
            let diameter = max(180, min(geo.size.width - 20, geo.size.height - 36 - Self.textHeight))
            // Height the wheel and the reading do not need: a little goes above
            // the wheel, a little between the two, the rest to the foot.
            let spare = max(0, geo.size.height - 36 - diameter - Self.textHeight)
            VStack(spacing: 0) {
                Text(stillburnDateLine(store.clock())).metaStyle()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .frame(height: 36)

                ZodiacWheel(natal: today.natal, day: today.day, diameter: diameter)
                    .id("\(today.natal.rawValue)/\(today.day.rawValue)")
                    .padding(.top, spare * 0.14)
                    .padding(.bottom, 16 + min(22, spare * 0.2))

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text("\(today.natal.name) · \(store.isEvening ? "Tonight" : "Today")").metaStyle(10)
                        Spacer(minLength: 12)
                        Circle().fill(Palette.pearl).frame(width: 5, height: 5).padding(.trailing, 7)
                            .accessibilityHidden(true)
                        Text("Day of the \(today.day.name)").metaStyle(9, color: Palette.paper.opacity(0.55))
                    }
                    Text(reading.title).font(SBFont.display(44)).foregroundStyle(Palette.paper)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.top, 6)
                        .accessibilityAddTraits(.isHeader)
                    Text(reading.text).font(SBFont.body(15)).lineSpacing(5.5)
                        .foregroundStyle(Palette.paper.opacity(0.74))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                    QuietLink("Set it down", action: onward)
                        .padding(.leading, -4)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}
