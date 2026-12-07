import SwiftUI
import Combine
import AuthenticationServices

/// The root of the app: a book. It lies closed until its keeper signs in,
/// then opens on the first run's reveal or on the pages. The iOS target shows
/// this and nothing else.
public struct StillburnRoot: View {
    @State private var store: AppStore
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

    public init(store: AppStore = AppStore()) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        ZStack {
            LacquerBackground()
            if pagesLaid {
                ZStack {
                    if store.onboarded {
                        AppShell(store: store).transition(.opacity)
                    } else {
                        ZStack { PageSurface(); OnboardingFlow(store: store) }.transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.7), value: store.onboarded)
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
