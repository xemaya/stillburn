import SwiftUI
import AuthenticationServices

/// The chart of the moon's mansions as gold tooling, for the cover.
struct GiltWheel: View {
    /// The mansion at the head of the chart.
    let head: Mansion

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                if let disc = CompassArt.disc {
                    Image(decorative: disc, scale: 1).resizable()
                        .frame(width: d * SkyChart.innerRim, height: d * SkyChart.innerRim)
                        .opacity(0.9)
                }
                if let band = CompassArt.band {
                    Image(decorative: band, scale: 1).resizable().frame(width: d, height: d).opacity(0.3)
                }
                MansionRing(head: head)
            }
            .frame(width: d, height: d)
            .colorMultiply(Palette.gilt)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// The front board of the book: leather, the chart in gold in its lacquer
/// circle, and the title above it.
struct FrontBoard: View {
    let head: Mansion

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                if let cover = BookArt.cover {
                    Image(decorative: cover, scale: 1).resizable()
                } else {
                    Palette.cinnabarDeep
                }
                GiltWheel(head: head)
                    .frame(width: w * BookArt.circleRadius * 1.86, height: w * BookArt.circleRadius * 1.86)
                    .position(x: w * BookArt.circleCentre.x, y: h * BookArt.circleCentre.y)
                Text("STILLBURN")
                    .font(SBFont.display(w * 0.092)).tracking(w * 0.03)
                    .foregroundStyle(Palette.foil)
                    .shadow(color: .black.opacity(0.7), radius: 0.5, y: 1)
                    .position(x: w * 0.505, y: h * 0.122)
            }
            .clipShape(RoundedRectangle(cornerRadius: w * 0.014))
        }
    }
}

/// What lies under the front board: the block of leaves and the back board,
/// seen as a sliver along the fore-edge and the foot.
struct BookBlock: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.018).fill(Color(hex: 0x0A0B0E))
                    .offset(x: w * 0.034, y: w * 0.036)
                    .shadow(color: .black.opacity(0.7), radius: w * 0.09, x: w * 0.04, y: w * 0.08)
                RoundedRectangle(cornerRadius: w * 0.008)
                    .fill(LinearGradient(colors: [Color(hex: 0xD8C9A2), Color(hex: 0x9A8558), Color(hex: 0xCDBB8E)],
                                         startPoint: .top, endPoint: .bottom))
                    .padding(w * 0.012)
                    .offset(x: w * 0.022, y: w * 0.022)
            }
        }
    }
}

/// The book as an object on the desk.
///
/// `lift` raises it from lying askew (0) to square to the reader and larger
/// than the screen (1); `swing` then opens the front board on its spine.
struct BookObject: View {
    let head: Mansion
    let lift: Double
    let swing: Double

    /// Where the closed book rests, as a fraction of the height.
    static let rest: CGFloat = 0.385

    static func size(in space: CGSize) -> CGSize {
        let h = min(space.height * 0.5, space.width * 0.7 / BookArt.coverAspect)
        return CGSize(width: h * BookArt.coverAspect, height: h)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let book = Self.size(in: geo.size)
            let fill = max(w / book.width, h / book.height) * 1.03
            ZStack {
                BookBlock().opacity(1 - lift)
                FrontBoard(head: head)
                    .rotation3DEffect(.degrees(-swing * 96), axis: (x: 0, y: 1, z: 0),
                                      anchor: .leading, perspective: 0.42)
            }
            .frame(width: book.width, height: book.height)
            .scaleEffect(1 + (fill - 1) * lift)
            .rotationEffect(.degrees(-6 * (1 - lift)))
            .position(x: w / 2, y: h * Self.rest + (h / 2 - h * Self.rest) * lift)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Sign in with Apple. Only a first name is asked for, and only to write it
/// on the keeper's page.
struct AppleSignIn: View {
    let done: (_ id: String, _ name: String?) -> Void
    let failed: () -> Void
    @Environment(\.stillburnAtRest) private var atRest

    var body: some View {
        if atRest {
            // The system button does not draw in a headless render.
            RoundedRectangle(cornerRadius: 8).fill(.white)
                .overlay {
                    HStack(spacing: 6) {
                        Image(systemName: "apple.logo")
                        Text("Sign in with Apple")
                    }
                    .font(.system(size: 18, weight: .medium)).foregroundStyle(.black)
                }
        } else {
            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName]
            } onCompletion: { result in
                if case .success(let authorization) = result,
                   let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
                    return done(credential.user, credential.fullName?.givenName)
                }
                #if DEBUG && targetEnvironment(simulator)
                // A simulator has no Apple Account to sign in with. So that the
                // book can still be opened there, a debug build falls back to a
                // stand-in keeper. This never happens on a device or in release.
                done("local-simulator", nil)
                #else
                if case .failure(let error) = result, (error as? ASAuthorizationError)?.code == .canceled { return }
                failed()
                #endif
            }
            .signInWithAppleButtonStyle(.white)
        }
    }
}

/// The closed book and the one thing to do with it.
struct ClosedBookScreen: View {
    let store: AppStore
    let lift: Double
    let swing: Double
    let trouble: Bool
    let done: (_ id: String, _ name: String?) -> Void
    let failed: () -> Void

    var body: some View {
        GeometryReader { geo in
            let book = BookObject.size(in: geo.size)
            let foot = geo.size.height * BookObject.rest + book.height / 2
            ZStack {
                BookObject(head: store.birth == nil ? .horn : store.mansion, lift: lift, swing: swing)

                if !store.signedIn {
                    VStack(spacing: 0) {
                        Text("The book of your sign\nand its Guardian")
                            .font(SBFont.display(22, italic: true)).lineSpacing(2)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.paper.opacity(0.82))
                        AppleSignIn(done: done, failed: failed)
                            .frame(width: min(280, geo.size.width - 80), height: 50)
                            .padding(.top, 26)
                        Text(trouble ? "That did not go through. Try once more." : " ")
                            .font(SBFont.body(12)).foregroundStyle(Palette.paper.opacity(0.6))
                            .padding(.top, 12)
                    }
                    .frame(width: geo.size.width)
                    .position(x: geo.size.width / 2,
                              y: foot + (geo.size.height - foot) * 0.5)
                    .opacity(max(0, 1 - lift * 3))
                }
            }
        }
        .ignoresSafeArea()
    }
}

/// The closed book frozen at a point of its opening, for snapshots and previews.
public struct BookPreview: View {
    let store: AppStore
    let lift: Double
    let swing: Double

    public init(store: AppStore, lift: Double = 0, swing: Double = 0) {
        self.store = store
        self.lift = lift
        self.swing = swing
    }

    public var body: some View {
        ZStack {
            if lift >= 1 { BookPage(screen: .compass, store: store) { _ in } }
            ClosedBookScreen(store: store, lift: lift, swing: swing, trouble: false, done: { _, _ in }, failed: {})
        }
    }
}
