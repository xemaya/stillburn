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

/// The shrine card. Front: the Guardian's plate under settled dust.
/// Back: the five typographic layers, ending in the one current vow.
public struct ShrineCard: View {
    let guardian: Guardian
    let index: Int
    let size: CGSize
    let dustAmount: Double
    /// Changes when a new layer of dust should settle, even at the same amount.
    let dustEpoch: Int
    @Binding var cleared: Bool
    @Binding var flipped: Bool
    var vow: String = ""
    var lastSpoken: String = ""
    var onReleaseVow: (() -> Void)?

    @State private var askingRelease = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(guardian: Guardian, index: Int, size: CGSize, dustAmount: Double, dustEpoch: Int = 0,
                cleared: Binding<Bool>, flipped: Binding<Bool>,
                vow: String = "", lastSpoken: String = "", onReleaseVow: (() -> Void)? = nil) {
        self.guardian = guardian
        self.index = index
        self.size = size
        self.dustAmount = dustAmount
        self.dustEpoch = dustEpoch
        _cleared = cleared
        _flipped = flipped
        self.vow = vow
        self.lastSpoken = lastSpoken
        self.onReleaseVow = onReleaseVow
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
        .onChange(of: flipped) { _, now in if !now { askingRelease = false } }
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }

    /// Type on the back is composed for a 304 pt wide card and shrinks a little
    /// on a narrower one.
    private var k: CGFloat { min(1, max(0.8, size.width / 304)) }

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
                Text(guardian.frontDevanagari).font(SBFont.deva(12 * k)).foregroundStyle(Palette.pearl.opacity(0.7))
                    .accessibilityHidden(true)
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

    // MARK: Back — five layers

    /// How much of the back is shown. The vow and the last words spoken come
    /// first: when room runs short the medallion gives way, then the mirror,
    /// then both.
    private enum Density { case full, noMedallion, noMirror, bare }

    private var back: some View {
        ViewThatFits(in: .vertical) {
            backLayers(.full)
            backLayers(.noMedallion)
            backLayers(.noMirror)
            backLayers(.bare)
        }
        .padding(.horizontal, 22 * k)
        .padding(.top, 8)
        .padding(.bottom, 14 * k)
        .frame(width: size.width, height: size.height)
        .background(Palette.urushiRaised)
        .clipShape(cardShape)
        .overlay(cardShape.stroke(Palette.ivory.opacity(0.13), lineWidth: 1))
        .overlay(alignment: .topTrailing) { FlipButton { flipped = false } }
        .shadow(color: .black.opacity(0.55), radius: 25, y: 18)
        .contentShape(Rectangle())
        .onTapGesture { if !askingRelease { flipped = false } }
    }

    private func backLayers(_ density: Density) -> some View {
        let hasVow = !vow.isEmpty
        return VStack(spacing: 0) {
            // L1 · natal meta (the turn control sits in the corner beside it)
            Text(guardian.metaHeader).metaStyle(9.5 * k)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 26)
                .frame(height: 30)

            // L2 · bīja medallion
            if density == .full || density == .noMirror {
                let d: CGFloat = (hasVow ? 46 : 60) * k
                Text(guardian.bijaDevanagari)
                    .font(SBFont.deva((hasVow ? 20 : 26) * k))
                    .foregroundStyle(Palette.paper.opacity(0.92))
                    .frame(width: d, height: d)
                    .overlay(Circle().stroke(Palette.pearl.opacity(0.3), lineWidth: 1))
                    .padding(.top, hasVow ? 2 : 12)
                    .padding(.bottom, hasVow ? 8 : 12)
                    .accessibilityHidden(true)
            }

            // L3 · name and epithet
            Text(guardian.name).font(SBFont.display((hasVow ? 24 : 27) * k)).foregroundStyle(Palette.paper)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.top, density == .noMedallion || density == .bare ? 6 : 0)
            Text(guardian.epithet).font(SBFont.display((hasVow ? 14 : 15) * k, italic: true))
                .foregroundStyle(Palette.pearl.opacity(0.75)).padding(.top, hasVow ? 2 : 4)
                .lineLimit(1).minimumScaleFactor(0.7)

            // L4 · mirror
            if density == .full || density == .noMedallion {
                Text(guardian.psychologicalMirror)
                    .font(SBFont.body((hasVow ? 12 : 12.5) * k))
                    .lineSpacing(hasVow ? 4.5 : 6)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.paper.opacity(0.76))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, hasVow ? 8 : 12)
            }

            Spacer(minLength: 8)

            // L5 · heart mantra and the one vow
            Rectangle().fill(Palette.paper.opacity(0.1)).frame(height: 1)
            Text("Heart Mantra").metaStyle(9 * k, color: Palette.paper.opacity(0.6)).padding(.top, hasVow ? 8 : 10)
            Text(guardian.heartMantra).font(SBFont.display(14.5 * k, italic: true))
                .foregroundStyle(Palette.paper.opacity(0.82)).padding(.top, 2)
                .lineLimit(1).minimumScaleFactor(0.7)

            if askingRelease {
                releasePrompt
            } else if hasVow {
                VStack(spacing: 2) {
                    Text("Sealed Vow").metaStyle(9 * k)
                    Text("“\(vow)”").font(SBFont.display(15 * k, italic: true)).foregroundStyle(Palette.paper)
                        .multilineTextAlignment(.center).lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    if !lastSpoken.isEmpty {
                        Text("Last Spoken").metaStyle(9 * k, color: Palette.paper.opacity(0.6)).padding(.top, 5)
                        Text(lastSpoken).font(SBFont.body(11.5 * k)).foregroundStyle(Palette.paper.opacity(0.7))
                            .multilineTextAlignment(.center).lineLimit(density == .bare ? 2 : 3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onLongPressGesture(minimumDuration: 0.65) { askingRelease = true }
                .accessibilityElement(children: .combine)
                .accessibilityAction(named: "Let this vow go") { askingRelease = true }
            }
        }
    }

    /// Replacing the vow is deliberate and final, so the safe choice is the
    /// prominent one and the two are kept well apart.
    private var releasePrompt: some View {
        VStack(spacing: 2) {
            Text("Let this vow go?").font(SBFont.display(16 * k, italic: true)).foregroundStyle(Palette.paper)
            Text("It will not come back.").font(SBFont.body(11.5 * k)).foregroundStyle(Palette.paper.opacity(0.7))
            HStack(spacing: 30) {
                Button { askingRelease = false } label: {
                    Text("Keep it").font(SBFont.display(17 * k)).foregroundStyle(Palette.paper)
                        .frame(minWidth: 72, minHeight: 44).contentShape(Rectangle())
                }
                Button { askingRelease = false; onReleaseVow?() } label: {
                    Text("Let it go").font(SBFont.display(15 * k, italic: true)).foregroundStyle(Palette.pearl.opacity(0.7))
                        .frame(minWidth: 72, minHeight: 44).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }
}
