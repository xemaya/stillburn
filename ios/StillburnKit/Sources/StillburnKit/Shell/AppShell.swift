import SwiftUI
import Combine

/// The root of the app: first run goes through the reveal, after that the
/// three screens. The iOS target shows this and nothing else.
public struct StillburnRoot: View {
    @State private var store: AppStore

    public init(store: AppStore = AppStore()) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        ZStack {
            LacquerBackground()
            if store.onboarded {
                AppShell(store: store).transition(.opacity)
            } else {
                OnboardingFlow(store: store).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: store.onboarded)
        .preferredColorScheme(.dark)
    }
}

public enum Screen: Int, CaseIterable, Sendable {
    case compass = 1, ward, sanctuary

    var numeral: String { ["I", "II", "III"][rawValue - 1] }
    var title: String { ["Compass", "Ward", "Sanctuary"][rawValue - 1] }
}

/// Three screens and a hairline index. The evening path runs I -> II -> III,
/// but any screen can be opened directly; the order is never forced.
public struct AppShell: View {
    let store: AppStore
    @State private var screen: Screen
    @Environment(\.scenePhase) private var scenePhase

    public init(store: AppStore, start: Screen = .compass) {
        self.store = store
        _screen = State(initialValue: start)
    }

    public var body: some View {
        VStack(spacing: 0) {
            Group {
                switch screen {
                case .compass:
                    CompassScreen(store: store) { screen = .ward }
                case .ward:
                    WardScreen(store: store) { screen = .sanctuary }
                case .sanctuary:
                    SanctuaryScreen(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(screen)
            .transition(.opacity)

            IndexBar(screen: $screen)
        }
        .animation(.easeInOut(duration: 0.45), value: screen)
        // Writing happens in a sheet; the layout underneath never moves for a keyboard.
        .ignoresSafeArea(.keyboard)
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
}

struct IndexBar: View {
    @Binding var screen: Screen

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Screen.allCases, id: \.self) { item in
                Button { screen = item } label: {
                    VStack(spacing: 3) {
                        Text(item.numeral).font(SBFont.display(16))
                            .foregroundStyle(item == screen ? Palette.paper : Palette.paper.opacity(0.55))
                            .accessibilityHidden(true)
                        Text(item.title).metaStyle(9, color: item == screen ? Palette.pearl : Palette.paper.opacity(0.55))
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == screen ? .isSelected : [])
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(Palette.paper.opacity(0.07)).frame(height: 1) }
        .background(Palette.urushi)
    }
}
