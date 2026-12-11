// Environment keys every Kit view reads (architecture.md 3.12, R8, R9), and the actions an item view may take
// (S0 review D2). Hand-written EnvironmentKeys: @Entry needs Xcode's SwiftUIMacros plugin, which the Command Line
// Tools lack.

import SwiftUI
import StillburnRules
import StillburnFlow

/// The app's own copy of the accessibility settings (R8). `accessibilityReduceMotion` and `colorSchemeContrast` are
/// read-only in SwiftUI (a snapshot cannot set them: probe-contracts/Setters.swift), so views read only `\.access`;
/// the root fills it from the system, and snapshots set it directly.
nonisolated public struct Access: Equatable, Sendable {
    public var reduceMotion: Bool
    public var increaseContrast: Bool
    public var boldText: Bool
    public init(reduceMotion: Bool = false, increaseContrast: Bool = false, boldText: Bool = false) {
        self.reduceMotion = reduceMotion
        self.increaseContrast = increaseContrast
        self.boldText = boldText
    }
}

/// `.snapshot`: platform controls draw their snapshot face, scroll containers lay out flat (R9, §6).
nonisolated public enum RenderMode: Sendable, Equatable { case live, snapshot }

public struct AccessKey: EnvironmentKey { public static let defaultValue = Access() }
public struct RenderModeKey: EnvironmentKey { public static let defaultValue: RenderMode = .live }

/// Live: a TimelineView supplies the stage time. Snapshots: the time is fixed, so a render at t is the same every run.
nonisolated public enum StageTimeSource: Sendable, Equatable { case live, fixed(StageMS) }

public struct StageTimeKey: EnvironmentKey { public static let defaultValue: StageTimeSource = .live }
public struct MetricsKey: EnvironmentKey { public static let defaultValue: Metrics = .pro }

extension EnvironmentValues {
    public var access: Access {
        get { self[AccessKey.self] }
        set { self[AccessKey.self] = newValue }
    }
    public var renderMode: RenderMode {
        get { self[RenderModeKey.self] }
        set { self[RenderModeKey.self] = newValue }
    }
    public var stageTime: StageTimeSource {
        get { self[StageTimeKey.self] }
        set { self[StageTimeKey.self] = newValue }
    }
    public var metrics: Metrics {
        get { self[MetricsKey.self] }
        set { self[MetricsKey.self] = newValue }
    }
}

/// What an item view may do besides answering a prompt with `stage.answer(_:_:)` (S0 review D2; amends 3.12's rule):
/// open the corner menu (the `.corner` item), open a link no script waits on (help lines and links are plain anchors
/// on the web), and buy a pack for an `Ask.buy` prompt (PacksView answers `.bought` with what `buy` returns; the
/// paywall script verifies it through `Services.verify`). The defaults do nothing (no menu, no link, the purchase
/// cancelled), for snapshots and Desk; StillburnRoot fills them from AppModel.
public struct StageActions {
    public var openMenu: () -> Void
    public var open: (LinkTarget) -> Void
    public var buy: (ProductID) async -> BuyOutcome
    /// A button tagged `opens: .mark` with no prompt of its own: the resting lamp's mark again (FlowHost.openMark).
    public var openMark: () -> Void

    public init(openMenu: @escaping () -> Void = {}, open: @escaping (LinkTarget) -> Void = { _ in },
                buy: @escaping (ProductID) async -> BuyOutcome = { _ in .cancelled }, openMark: @escaping () -> Void = {}) {
        self.openMenu = openMenu
        self.open = open
        self.buy = buy
        self.openMark = openMark
    }
}

public struct StageActionsKey: EnvironmentKey { public static var defaultValue: StageActions { StageActions() } }

extension EnvironmentValues {
    public var stageActions: StageActions {
        get { self[StageActionsKey.self] }
        set { self[StageActionsKey.self] = newValue }
    }
}
