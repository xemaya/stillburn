// The Reply an accessibility action sends for each gesture Ask (E; architecture.md 3.12, deviation hold-a11y, R10).
// Pure, unit-tested. S0 stub: declarations only.

import Foundation
import StillburnFlow

public enum A11yReplies {
    public static func reply(for ask: Ask, at t: StageMS) -> Reply? { fatalError("stream E") }
    /// The action's English name; nil for asks with a plain button.
    public static func actionName(for ask: Ask) -> String? { fatalError("stream E") }
}
