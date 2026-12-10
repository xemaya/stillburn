// keeping.js (B): the Privacy & help sheet. S0 wrote keepingEntry, which asking.js's doors needs, and a placeholder
// openKeeping (a sheet with its Close button), so walk steps that open the sheet run before B ports the module.

import Foundation
import StillburnRules

extension Flow {
    // js: keeping.js#keepingEntry b26d0c6b
    /// The corner entry. Its click (`openKeeping()` on the web) is the chrome's: StageView -> AppModel.openMenu ->
    /// FlowHost.openMenu -> openKeeping.
    @discardableResult public func keepingEntry(_ el: Screen) -> Item {
        add(el.corner, .corner(S0Keeping.entry))
    }

    /// The corner sheet: a ledger-tracked child run (FlowHost.openMenu starts it). S0 placeholder (S0 review B1): the
    /// sheet opens with one button, keeping.js's Close, and closes when it is pressed. Ended from outside (the sheet
    /// closed under it, or the run cancelled), it returns without touching the stage. B ports mainView and the rest.
    public func openKeeping() async {
        guard stage.sheet == nil else { return }
        let sheet = stage.openSheet(.keeping)
        let close = add(sheet.main, .buttons(ButtonGroup(buttons: [ButtonSpec(label: S0Keeping.close, quiet: true, left: true)])))
        do {
            try await clicked(close.button(0))
        } catch {
            return
        }
        stage.closeSheet()
    }
}

/// S0 placeholders for copy.js KEEPING.entry and KEEPING.close (2026-12-10); B uses A's generated KEEPING and deletes
/// this.
private enum S0Keeping {
    static let entry = "Privacy & help"
    static let close = "Close"
}
