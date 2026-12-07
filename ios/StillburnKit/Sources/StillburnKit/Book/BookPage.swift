import SwiftUI
import ImageIO

/// The book's own materials: the front board and the dyed paper of its pages.
enum BookArt {
    private static func load(_ name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    static let cover = load("book-cover")
    static let paper = load("page-paper")

    // Measured from the cover image by assets/book/process_book.py.
    static let coverAspect: CGFloat = 0.808
    /// Centre of the empty lacquer circle, as fractions of the cover.
    static let circleCentre = UnitPoint(x: 0.4956, y: 0.5157)
    /// Its radius, as a fraction of the cover's width.
    static let circleRadius: CGFloat = 0.352
}

/// One page of the open book: blue-black paper, the gutter's shadow down the
/// spine side and the edges of the leaves still to come on the other.
public struct PageSurface: View {
    public init() {}

    public var body: some View {
        Color(hex: 0x070A12)
            .overlay {
                if let paper = BookArt.paper {
                    Image(decorative: paper, scale: 1).resizable().scaledToFill().opacity(0.6)
                }
            }
            .overlay {
                RadialGradient(colors: [Color.white.opacity(0.05), .clear],
                               center: UnitPoint(x: 0.62, y: 0), startRadius: 0, endRadius: 540)
            }
            .overlay(alignment: .leading) {
                LinearGradient(colors: [.black.opacity(0.78), .black.opacity(0.3), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 34)
            }
            .overlay(alignment: .trailing) {
                HStack(spacing: 1.5) {
                    ForEach(0..<2, id: \.self) { leaf in
                        Rectangle().fill(Palette.gilt.opacity(0.16 + Double(leaf) * 0.1)).frame(width: 0.75)
                    }
                }
                .padding(.trailing, 1.5)
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// The only marks on a page that are not its content: a gilt-rimmed arrow in
/// each lower corner that turns the leaf, plain to see beside the edge
/// gestures. They sit low in the corners, where no page has content.
struct TurnMarks: View {
    let screen: Screen
    let turn: (Screen) -> Void

    /// The buttons are plain to see: a gilt ring with an arrow in it.
    private static let size: CGFloat = 40
    /// Their centres sit this far in from the side and up from the screen's
    /// bottom edge, which keeps the ring inside a phone's rounded corner.
    private static let fromSide: CGFloat = 40
    private static let fromBottom: CGFloat = 48

    /// The strip at the foot of a page that the buttons stand in. A page keeps
    /// its own words and objects above it, so nothing is ever covered.
    static func foot(in geo: GeometryProxy) -> CGFloat {
        max(24, fromBottom + size / 2 + 6 - geo.safeAreaInsets.bottom)
    }

    /// The height of the buttons' centres, for a page's own action between them.
    static func centreY(in geo: GeometryProxy) -> CGFloat {
        geo.size.height + geo.safeAreaInsets.bottom - fromBottom
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                mark("chevron.left", to: screen.previous, says: "Turn back to")
                Spacer(minLength: 0)
                mark("chevron.right", to: screen.next, says: "Turn to")
            }
            .padding(.horizontal, Self.fromSide - 22)
            .frame(width: geo.size.width, height: 44)
            .position(x: geo.size.width / 2,
                      y: Self.centreY(in: geo))
        }
    }

    @ViewBuilder private func mark(_ symbol: String, to target: Screen?, says: String) -> some View {
        if let target {
            Button { turn(target) } label: {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.giltLight.opacity(0.95))
                    .frame(width: Self.size, height: Self.size)
                    .background(Circle().fill(Color.black.opacity(0.35)))
                    .overlay(GiltRim(weight: 1.2, gap: 3))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(says) \(target.title)")
        } else {
            Color.clear.frame(width: 44, height: 44)
        }
    }
}

/// A leaf of the book: one screen laid on the page.
struct BookPage: View {
    let screen: Screen
    let store: AppStore
    let turn: (Screen) -> Void

    var body: some View {
        ZStack {
            PageSurface()
            Group {
                switch screen {
                case .compass: CompassScreen(store: store)
                case .sanctuary: SanctuaryScreen(store: store)
                case .keeper: KeeperScreen(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay { TurnMarks(screen: screen, turn: turn) }
        }
        // Writing never moves the page: the layout stays put under a keyboard.
        .ignoresSafeArea(.keyboard)
    }
}
