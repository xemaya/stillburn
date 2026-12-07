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

    let dusty = makeStore { _ in }
    render(AppShell(store: dusty, start: .sanctuary), "sanctuary-1-dust", into: dir)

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
    ready.spokenDraft = "Said no to the extra project."
    render(AppShell(store: ready, start: .sanctuary), "sanctuary-4b-ready-words", into: dir)

    let kept = makeStore {
        $0.sealVow("I release perfection and begin with what is in my hands.")
        $0.keepVow(spoken: "Said no to the extra project. It was easier than the week I spent dreading it.")
    }
    render(AppShell(store: kept, start: .sanctuary), "sanctuary-5-kept", into: dir)
    render(SanctuaryScreen(store: kept, startFlipped: true), "sanctuary-6-card-back", into: dir)

    let long = makeStore {
        $0.setBirth(CivilDate(year: 2002, month: 3, day: 15))
        $0.sealVow(longVow)
        $0.keepVow(spoken: longWords)
    }
    render(AppShell(store: long, start: .sanctuary), "small-sanctuary-5-kept-long", into: dir, size: small)
    render(SanctuaryScreen(store: long, startFlipped: true), "small-sanctuary-6-card-back-long", into: dir, size: small)
    render(SanctuaryScreen(store: long, startFlipped: true), "sanctuary-6-card-back-long", into: dir)
    let blank = makeStore { $0.markDustCleared() }
    render(SanctuaryScreen(store: blank, startFlipped: true), "small-sanctuary-6-card-back-no-vow", into: dir, size: small)

    // The Compass on the first day that shows each of the six relations.
    var seen: Set<Relation> = []
    for offset in 0..<12 {
        let moment = evening.addingTimeInterval(Double(offset) * 86400)
        let store = makeStore { $0.clock = { moment } }
        let relation = store.reading.relation
        guard seen.insert(relation).inserted else { continue }
        render(AppShell(store: store, start: .compass), "compass-\(relation.rawValue)", into: dir)
        if relation == .clash || relation == .same {
            render(AppShell(store: store, start: .compass), "small-compass-\(relation.rawValue)", into: dir, size: small)
        }
    }
    // The Ward: blank, written, part burned, and set down.
    let wardBlank = makeStore { _ in }
    render(AppShell(store: wardBlank, start: .ward), "ward-1-blank", into: dir)
    render(AppShell(store: wardBlank, start: .ward), "small-ward-1-blank", into: dir, size: small)
    let wardWritten = makeStore { $0.wardDraft = "The reply I keep rehearsing" }
    render(AppShell(store: wardWritten, start: .ward), "ward-2-written", into: dir)
    let wardLong = makeStore { $0.wardDraft = "Someone else's mood that I carried all the way home and still have not put down" }
    render(AppShell(store: wardLong, start: .ward), "small-ward-2-written-long", into: dir, size: small)
    for (name, amount) in [("a", 0.18), ("b", 0.5), ("c", 0.82)] {
        let burning = makeStore { $0.wardDraft = "The reply I keep rehearsing"; $0.burnWard(to: amount) }
        render(AppShell(store: burning, start: .ward), "ward-3\(name)-burning", into: dir)
    }
    let wardDone = makeStore { $0.wardDraft = "x"; $0.finishWard() }
    render(AppShell(store: wardDone, start: .ward), "ward-4-set-down", into: dir)

    // Midday, so the label reads "Today".
    let noon = makeStore { $0.clock = { evening.addingTimeInterval(-9 * 3600) } }
    render(AppShell(store: noon, start: .compass), "compass-midday", into: dir)
    render(OnboardingFlow(store: dusty), "onboarding-1-birth", into: dir)
    render(OnboardingFlow.reveal(store: dusty), "onboarding-3-reveal", into: dir)
    render(OnboardingFlow.reveal(store: dusty), "small-onboarding-3-reveal", into: dir, size: small)
    render(OnboardingFlow(store: dusty), "small-onboarding-1-birth", into: dir, size: small)
    render(OnboardingFlow.offer(store: dusty), "onboarding-4-offer", into: dir)
    render(OnboardingFlow.offer(store: dusty), "small-onboarding-4-offer", into: dir, size: small)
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
