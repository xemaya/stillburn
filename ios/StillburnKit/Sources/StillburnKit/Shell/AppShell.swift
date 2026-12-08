import SwiftUI
import Combine
import AuthenticationServices

/// The root of the app: a book. It lies closed until its keeper signs in,
/// then opens on the first run's reveal, on the offer, or on the pages. The
/// iOS target shows this and nothing else.
public struct StillburnRoot: View {
    @State private var store: AppStore
    @State private var membership: Membership
    /// 0 lying closed on the desk, 1 raised to fill the screen.
    @State private var lift = 0.0
    /// 0 shut, 1 the front board swung open.
    @State private var swing = 0.0
    /// The pages exist under the cover.
    @State private var pagesLaid = false
    /// The cover is out of the way.
    @State private var open = false
    @State private var trouble = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    public init(store: AppStore = AppStore(), subscriptions: SubscriptionStore = AppStoreSubscriptions()) {
        _store = State(initialValue: store)
        _membership = State(initialValue: Membership(store: subscriptions))
    }

    /// What lies under the cover once it is open.
    private enum Inside { case firstRun, offer, book, waiting }

    private var inside: Inside {
        guard store.onboarded else { return .firstRun }
        switch membership.access {
        case .open: return .book
        case .closed: return .offer
        case .unknown: return .waiting
        }
    }

    public var body: some View {
        ZStack {
            LacquerBackground()
            if pagesLaid {
                ZStack {
                    switch inside {
                    case .book: AppShell(store: store).transition(.opacity)
                    case .firstRun: ZStack { PageSurface(); OnboardingFlow(store: store) }.transition(.opacity)
                    case .offer: ZStack { PageSurface(); OfferScreen(store: store, membership: membership) }.transition(.opacity)
                    // The App Store is still being asked; it answers from the device in a moment.
                    case .waiting: PageSurface()
                    }
                }
                .animation(.easeInOut(duration: 0.7), value: inside)
            }
            if !open {
                ClosedBookScreen(store: store, lift: lift, swing: swing, trouble: trouble,
                                 done: { id, name in
                                     trouble = false
                                     store.signIn(id: id, name: name)
                                     Task { await openBook() }
                                 },
                                 failed: { trouble = true })
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
        .environment(membership)
        // Listen from the start, so a renewal, a refund or an approval is never missed.
        .task { await membership.watch() }
        // A subscription may have run out, or renewed, while the app was away.
        .onChange(of: scenePhase) { _, now in if now == .active { Task { await membership.check() } } }
        .task {
            guard let id = store.keeperID else { return }
            if !id.hasPrefix("local-"),
               (try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: id)) == .revoked {
                return store.signOut()
            }
            try? await Task.sleep(for: .seconds(0.4))
            await openBook()
        }
        .onChange(of: store.signedIn) { _, signedIn in
            if !signedIn { closeBook() }
            // A closed book sends no reminders; an opened one lays them out again.
            Task { await EveningReminder.shared.reschedule(for: store) }
        }
    }

    /// Raise the book to the reader, then swing the front board open.
    @MainActor private func openBook() async {
        guard store.signedIn, !open else { return }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.6)) { pagesLaid = true; open = true }
            return
        }
        withAnimation(.timingCurve(0.5, 0, 0.2, 1, duration: 0.9)) { lift = 1 }
        try? await Task.sleep(for: .seconds(0.9))
        pagesLaid = true
        withAnimation(.timingCurve(0.45, 0, 0.3, 1, duration: 1.1)) { swing = 1 }
        try? await Task.sleep(for: .seconds(1.1))
        open = true
    }

    private func closeBook() {
        lift = 0
        swing = 0
        withAnimation(.easeInOut(duration: 0.6)) { open = false; pagesLaid = false }
    }
}

/// Everything the evening reminders depend on, so they are laid out again when any of it changes.
private struct ReminderPlanKey: Equatable {
    let revision: Int
    let kept: Bool
    let birth: CivilDate?
    let time: ReminderTime?
}

/// The leaves of the book, in the order of an evening.
public enum Screen: Int, CaseIterable, Sendable {
    case compass = 1, sanctuary, keeper

    var title: String { ["Compass", "Sanctuary", "Keeper"][rawValue - 1] }
    var previous: Screen? { Screen(rawValue: rawValue - 1) }
    var next: Screen? { Screen(rawValue: rawValue + 1) }
}

/// The open book. Pages are turned, by dragging or tapping the edge of the
/// page or the buttons at its foot; there is no tab bar. The evening runs
/// from the Compass to the Sanctuary, but nothing forces the order.
public struct AppShell: View {
    let store: AppStore
    @State private var screen: Screen
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.stillburnAtRest) private var atRest

    public init(store: AppStore, start: Screen = .compass) {
        self.store = store
        _screen = State(initialValue: start)
    }

    public var body: some View {
        leaves
            // "Tonight" is a matter of the clock, so look again whenever it may have turned.
            .onChange(of: scenePhase) { _, now in if now == .active { store.refresh() } }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                store.refresh()
            }
            // An evening reminder was opened: the evening begins at the Compass.
            .onReceive(NotificationCenter.default.publisher(for: .stillburnOpenCompass).receive(on: RunLoop.main)) { _ in
                screen = .compass
            }
            // Lay the coming evenings' reminders out again whenever what they say could change:
            // the book is opened or comes forward, tonight is kept, the birth date or the time is changed.
            .task(id: ReminderPlanKey(revision: store.revision, kept: store.keptTonight, birth: store.birth, time: store.reminder)) {
                await EveningReminder.shared.reschedule(for: store)
            }
            .task(id: store.revision) {
                let wait = store.nextRollover.timeIntervalSince(store.clock())
                try? await Task.sleep(for: .seconds(max(1, wait) + 1))
                if !Task.isCancelled { store.refresh() }
            }
    }

    @ViewBuilder private var leaves: some View {
        #if canImport(UIKit)
        if atRest {
            BookPage(screen: screen, store: store) { screen = $0 }
        } else {
            PageCurlBook(screen: $screen) { leaf in
                AnyView(BookPage(screen: leaf, store: store) { screen = $0 })
            }
            .ignoresSafeArea()
        }
        #else
        BookPage(screen: screen, store: store) { screen = $0 }
            .id(screen)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.45), value: screen)
        #endif
    }
}
