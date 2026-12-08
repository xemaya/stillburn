import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import StillburnKit

// Renders the main states of the app to PNG files, headlessly, so the UI can be
// checked without a simulator:  swift run StillburnSnapshots <output-dir>

let pro = CGSize(width: 393, height: 852)
/// The smallest phone iOS 17 runs on (iPhone SE), less its status bar.
let small = CGSize(width: 375, height: 647)

@MainActor
func render<V: View>(_ view: V, _ name: String, into dir: URL, size: CGSize = pro) {
    let framed = ZStack { LacquerBackground(); view }
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, .dark)
        .environment(\.stillburnAtRest, true)
    let renderer = ImageRenderer(content: framed)
    renderer.scale = 2
    guard let image = renderer.cgImage else { return print("failed: \(name)") }
    let url = dir.appendingPathComponent("\(name).png")
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(url.path)")
}

/// Half past nine in the evening, 7 December 2026.
let evening = CivilDate(year: 2026, month: 12, day: 7).date(in: .current).addingTimeInterval(9.5 * 3600)   // date(in:) is noon

@MainActor
func makeStore(_ configure: (AppStore) -> Void) -> AppStore {
    let name = "sb.snapshots.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    let store = AppStore(defaults: defaults)
    store.clock = { evening }
    store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
    store.setHeld(.hesitation)
    configure(store)
    return store
}

let longVow = "I will stop rehearsing every conversation before it happens and let tomorrow arrive without my help, one hour at a time."
let longWords = "Caught myself drafting the whole argument in the shower again. Stopped at the second sentence, which is a first. Still tired."

@MainActor
func run() {
    let dir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "snapshots")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

    // The page as an iPhone 17 Pro gives it: 402 wide, 778 between the status
    // bar and the home indicator.
    let page = CGSize(width: 402, height: 778)

    // The app icon, 1024 px square; `ios/make-icon.sh` flattens it into the asset catalog.
    render(AppIconArt(), "app-icon", into: dir, size: CGSize(width: 512, height: 512))
    // As the home screen shows it, to see that it still reads at that size.
    render(AppIconArt().frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 13.5, style: .continuous)),
           "app-icon-small", into: dir, size: CGSize(width: 60, height: 60))
    render(KeeperPreview.reminder(store: makeStore { $0.setReminder(.usual) }), "keeper-reminder", into: dir, size: page)
    render(KeeperPreview.about, "keeper-about", into: dir, size: page)
    render(KeeperPreview.privacy, "offer-privacy", into: dir, size: page)

    // The book: closed and unsigned, part-way open, and the keeper's page.
    let stranger = makeStore { _ in }
    render(BookPreview(store: stranger), "book-1-closed", into: dir)
    render(BookPreview(store: stranger), "small-book-1-closed", into: dir, size: small)
    let keeper = makeStore { $0.signIn(id: "snapshot", name: "Maya") }
    render(BookPreview(store: keeper, lift: 0.5), "book-2-lifting", into: dir)
    render(BookPreview(store: keeper, lift: 1, swing: 0.35), "book-3a-opening", into: dir)
    render(BookPreview(store: keeper, lift: 1, swing: 0.7), "book-3b-opening", into: dir)
    render(AppShell(store: keeper, start: .keeper), "keeper-named", into: dir, size: page)
    render(AppShell(store: stranger, start: .keeper), "small-keeper-unnamed", into: dir, size: small)

    // Dust is a mark of absence: three days away it is a light veil, after
    // ten it is as deep as it gets, and the Guardian still shows through.
    func away(_ days: Double) -> AppStore {
        makeStore {
            $0.clock = { evening.addingTimeInterval(-days * 86400) }
            $0.sealVow("I release perfection and begin with what is in my hands.")
            $0.clock = { evening }
        }
    }
    render(AppShell(store: away(3), start: .sanctuary), "page-sanctuary-1-dust-3-days", into: dir,
           size: CGSize(width: 402, height: 778))
    render(AppShell(store: away(10), start: .sanctuary), "page-sanctuary-1-dust-10-days", into: dir,
           size: CGSize(width: 402, height: 778))

    // The page as an iPhone 17 Pro gives it: 402 wide, 778 between the status
    // bar and the home indicator. The Guardian must take two thirds of 874.
    let pageFresh = makeStore { $0.markDustCleared() }
    render(AppShell(store: pageFresh, start: .sanctuary), "page-sanctuary-2-no-vow", into: dir, size: page)
    let pageDraft = makeStore { $0.markDustCleared(); $0.draft = "I release perfection and begin with what is in my hands." }
    render(AppShell(store: pageDraft, start: .sanctuary), "page-sanctuary-3-draft", into: dir, size: page)
    let pageReady = makeStore {
        $0.clock = { evening.addingTimeInterval(-86400) }
        $0.sealVow("I release perfection and begin with what is in my hands.")
        $0.clock = { evening }
        $0.markDustCleared()
    }
    render(AppShell(store: pageReady, start: .sanctuary), "page-sanctuary-4-ready", into: dir, size: page)
    let pageKept = makeStore { $0.sealVow(longVow) }
    render(AppShell(store: pageKept, start: .sanctuary), "page-sanctuary-5-kept-long", into: dir, size: page)

    let fresh = makeStore { $0.markDustCleared() }
    render(AppShell(store: fresh, start: .sanctuary), "sanctuary-2-no-vow", into: dir)
    render(AppShell(store: fresh, start: .sanctuary), "small-sanctuary-2-no-vow", into: dir, size: small)

    let drafted = makeStore { $0.markDustCleared(); $0.draft = "I release perfection and begin with what is in my hands." }
    render(AppShell(store: drafted, start: .sanctuary), "sanctuary-3-draft", into: dir)

    // Sealed last night; tonight the dust is wiped and a few words are written.
    let ready = makeStore {
        $0.clock = { evening.addingTimeInterval(-86400) }
        $0.sealVow("I release perfection and begin with what is in my hands.")
        $0.clock = { evening }
        $0.markDustCleared()
    }
    render(AppShell(store: ready, start: .sanctuary), "sanctuary-4-ready", into: dir)

    let kept = makeStore {
        $0.sealVow("I release perfection and begin with what is in my hands.")
        $0.keepVow(spoken: "Said no to the extra project. It was easier than the week I spent dreading it.")
    }
    render(AppShell(store: kept, start: .sanctuary), "sanctuary-5-kept", into: dir)
    render(SanctuaryScreen(store: kept, startFlipped: true), "page-sanctuary-6-back", into: dir, size: page)

    let long = makeStore {
        $0.setBirth(CivilDate(year: 2002, month: 3, day: 15))
        $0.sealVow(longVow)
        $0.keepVow(spoken: longWords)
    }
    render(AppShell(store: long, start: .sanctuary), "small-sanctuary-5-kept-long", into: dir, size: small)
    render(SanctuaryScreen(store: long, startFlipped: true), "small-sanctuary-6-back", into: dir, size: small)

    // The Compass. First the reader's own sign, which is what a new keeper
    // is shown; then the first day that falls on each of the eleven kinds.
    render(AppShell(store: makeStore { _ in }, start: .compass), "compass-0-sign", into: dir, size: page)
    render(AppShell(store: makeStore { _ in }, start: .compass), "small-compass-0-sign", into: dir, size: small)
    for (year, month, day) in [(2002, 3, 15), (1995, 11, 2), (2000, 7, 30)] {
        let other = makeStore { $0.setBirth(CivilDate(year: year, month: month, day: day)) }
        render(AppShell(store: other, start: .compass), "compass-0-sign-\(year)", into: dir, size: page)
    }
    var seen: Set<DayKind> = []
    for offset in 0..<60 {
        let moment = evening.addingTimeInterval(Double(offset) * 86400)
        let store = makeStore { $0.clock = { moment }; $0.meetSign() }
        let kind = store.reading.kind
        guard seen.insert(kind).inserted else { continue }
        render(AppShell(store: store, start: .compass), "compass-\(kind.rawValue)", into: dir, size: page)
        if kind == .origin || kind == .bloom {
            render(AppShell(store: store, start: .compass), "small-compass-\(kind.rawValue)", into: dir, size: small)
        }
    }
    // Midday, so the key reads "Today".
    let noon = makeStore { $0.clock = { evening.addingTimeInterval(-9 * 3600) }; $0.meetSign() }
    render(AppShell(store: noon, start: .compass), "compass-midday", into: dir, size: page)

    // The Ward, as it lies over the Compass: blank, written, part burned, and set down.
    let wardBlank = makeStore { _ in }
    render(WardScreen(store: wardBlank), "ward-1-blank", into: dir, size: page)
    render(WardScreen(store: wardBlank), "small-ward-1-blank", into: dir, size: small)
    let wardWritten = makeStore { $0.wardDraft = "The reply I keep rehearsing" }
    render(WardScreen(store: wardWritten), "ward-2-written", into: dir, size: page)
    let wardLong = makeStore { $0.wardDraft = "Someone else's mood that I carried all the way home and still have not put down" }
    render(WardScreen(store: wardLong), "small-ward-2-written-long", into: dir, size: small)
    for (name, amount) in [("a", 0.18), ("b", 0.5), ("c", 0.82)] {
        let burning = makeStore { $0.wardDraft = "The reply I keep rehearsing"; $0.burnWard(to: amount) }
        render(WardScreen(store: burning), "ward-3\(name)-burning", into: dir, size: page)
    }
    let wardDone = makeStore { $0.wardDraft = "x"; $0.finishWard() }
    render(WardScreen(store: wardDone), "ward-4-set-down", into: dir, size: page)

    let newcomer = makeStore { _ in }
    render(OnboardingFlow(store: newcomer), "onboarding-1-birth", into: dir)
    render(OnboardingFlow.reveal(store: newcomer), "onboarding-3-reveal", into: dir)
    render(OnboardingFlow.reveal(store: newcomer), "small-onboarding-3-reveal", into: dir, size: small)
    render(OnboardingFlow(store: newcomer), "small-onboarding-1-birth", into: dir, size: small)
    render(ZStack { PageSurface(); OfferScreen(store: newcomer, membership: .sample()) }, "onboarding-4-offer", into: dir)
    render(ZStack { PageSurface(); OfferScreen(store: newcomer, membership: .sample()) }, "small-onboarding-4-offer", into: dir, size: small)
    render(ZStack { PageSurface(); OfferScreen(store: newcomer, membership: .sample(trial: false)) }, "offer-no-trial", into: dir)
    render(ZStack { PageSurface(); OfferScreen(store: newcomer, membership: .sample(unreachable: true)) }, "offer-unreachable", into: dir)
    render(GroundingView {}, "grounding", into: dir)
    render(GroundingView {}, "small-grounding", into: dir, size: small)
    render(PlateSheet(), "plates-all", into: dir)
}

/// All eight plates with the Guardian each file is filed under, to check by eye
/// that every image sits under the right key.
struct PlateSheet: View {
    var body: some View {
        let library = GuardianLibrary.shared
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 8) {
            ForEach(library.guardians) { guardian in
                VStack(spacing: 4) {
                    if let plate = library.plate(for: guardian) {
                        Image(decorative: plate, scale: 1).resizable().scaledToFit().frame(height: 168)
                    } else {
                        Text("no plate").metaStyle().frame(height: 168)
                    }
                    Text("\(guardian.name) · \(guardian.signsLabel)").metaStyle(7.5)
                }
            }
        }
        .padding(16)
    }
}

MainActor.assumeIsolated { run() }
