import SwiftUI

/// One face of a card that turns about its vertical axis. The front shows for
/// the first half of the turn, the back for the second. With Reduce Motion on
/// the faces simply cross-fade.
private struct FlipFace: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool
    let still: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        if still {
            content.opacity(isBack ? angle / 180 : 1 - angle / 180)
        } else {
            content
                .opacity((angle < 90) != isBack ? 1 : 0)
                .rotation3DEffect(.degrees(isBack ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        }
    }
}

/// The corner control that turns the card. Tapping the card itself does the
/// same; this is the visible, labelled, full-size target.
private struct FlipButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(Palette.pearl.opacity(0.75))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Turn the card")
    }
}

/// The shrine card. Front: the Guardian's plate, under dust if it has been
/// left for days. Back: who the Guardian is, and nothing else. The vow is the
/// user's, and lives under the card, not on it.
public struct ShrineCard: View {
    let guardian: Guardian
    let index: Int
    let size: CGSize
    let dustAmount: Double
    /// Changes when a new layer of dust should settle, even at the same amount.
    let dustEpoch: Int
    @Binding var cleared: Bool
    @Binding var flipped: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(guardian: Guardian, index: Int, size: CGSize, dustAmount: Double, dustEpoch: Int = 0,
                cleared: Binding<Bool>, flipped: Binding<Bool>) {
        self.guardian = guardian
        self.index = index
        self.size = size
        self.dustAmount = dustAmount
        self.dustEpoch = dustEpoch
        _cleared = cleared
        _flipped = flipped
    }

    public var body: some View {
        let angle: Double = flipped ? 180 : 0
        ZStack {
            front.modifier(FlipFace(angle: angle, isBack: false, still: reduceMotion))
                .accessibilityHidden(flipped)
            back.modifier(FlipFace(angle: angle, isBack: true, still: reduceMotion))
                .accessibilityHidden(!flipped)
        }
        .frame(width: size.width, height: size.height)
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .timingCurve(0.3, 0.7, 0.2, 1, duration: 1), value: flipped)
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }

    /// Type on the front is composed for a 304 pt wide card and shrinks a
    /// little on a narrower one.
    private var k: CGFloat { min(1, max(0.8, size.width / 304)) }

    /// The back is all type, so it grows with the card: composed for 304 by
    /// 470 pt, and scaled to whichever of the two the card has less of.
    private var kb: CGFloat { min(1.25, max(0.8, min(size.width / 304, size.height / 470))) }

    // MARK: Front

    private var front: some View {
        ZStack {
            GuardianPlate(guardian: guardian, index: index)
                .frame(width: size.width, height: size.height)
            // The plate runs to the card's edge, so the name sits on a fade into
            // lacquer rather than on the engraving itself.
            LinearGradient(stops: [.init(color: Palette.urushi.opacity(0), location: 0),
                                   .init(color: Palette.urushi.opacity(0.9), location: 0.62),
                                   .init(color: Palette.urushi.opacity(0.96), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: size.height * 0.3)
                .frame(maxHeight: .infinity, alignment: .bottom)
            VStack(spacing: 2) {
                Spacer()
                Text("Your Guardian").metaStyle(8.5 * k, color: Palette.pearl.opacity(0.75))
                Text(guardian.name).font(SBFont.display(23 * k)).foregroundStyle(Palette.paper)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, size.height * 0.045)
            DustLayer(size: size, amount: dustAmount) { cleared = true }
                .id("\(dustEpoch)/\(dustAmount)")
            if cleared {
                FlipButton { flipped = true }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(cardShape)
        .overlay(cardShape.stroke(Palette.ivory.opacity(0.13), lineWidth: 1))
        .shadow(color: .black.opacity(0.55), radius: 25, y: 18)
        .contentShape(Rectangle())
        .onTapGesture { if cleared { flipped = true } }
    }

    // MARK: Back — who the Guardian is

    /// When room runs short the medallion gives way, then the mirror.
    private enum Density { case full, noMedallion, bare }

    private var back: some View {
        ViewThatFits(in: .vertical) {
            backLayers(.full)
            backLayers(.noMedallion)
            backLayers(.bare)
        }
        .padding(.horizontal, 22 * kb)
        .padding(.top, 8)
        .padding(.bottom, 16 * kb)
        .frame(width: size.width, height: size.height)
        .background(Palette.urushiRaised)
        .clipShape(cardShape)
        .overlay(cardShape.stroke(Palette.ivory.opacity(0.13), lineWidth: 1))
        .overlay(alignment: .topTrailing) { FlipButton { flipped = false } }
        .shadow(color: .black.opacity(0.55), radius: 25, y: 18)
        .contentShape(Rectangle())
        .onTapGesture { flipped = false }
    }

    private func backLayers(_ density: Density) -> some View {
        VStack(spacing: 0) {
            // Clear of the turn control; the rest sits in the middle of the card.
            Spacer(minLength: 30)

            // the Guardian's seed syllable
            if density == .full {
                BijaMedallion(syllable: guardian.bijaDevanagari, diameter: 72 * kb)
                    .padding(.bottom, 14 * kb)
            }

            // name and epithet
            Text(guardian.name).font(SBFont.display(28 * kb)).foregroundStyle(Palette.paper)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(guardian.epithet).font(SBFont.display(15.5 * kb, italic: true))
                .foregroundStyle(Palette.pearl.opacity(0.78)).padding(.top, 4)
                .lineLimit(1).minimumScaleFactor(0.7)

            // what this Guardian sees in you, and does about it
            if density != .bare {
                Text(guardian.psychologicalMirror)
                    .font(SBFont.body(12.5 * kb))
                    .lineSpacing(6 * kb)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.paper.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14 * kb)
            }

            Spacer(minLength: 12)

            // the Guardian's own words. The rule is short, so it stays clear of
            // the censers that stand at the card's lower corners.
            Rectangle().fill(Palette.paper.opacity(0.16)).frame(width: 44 * kb, height: 1)
            Text("Heart Mantra").metaStyle(8.5 * kb, color: Palette.paper.opacity(0.75)).padding(.top, 12 * kb)
            Text(guardian.heartMantra).font(SBFont.display(15 * kb, italic: true))
                .foregroundStyle(Palette.paper.opacity(0.86)).padding(.top, 3)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 44 * kb)
        }
    }
}
