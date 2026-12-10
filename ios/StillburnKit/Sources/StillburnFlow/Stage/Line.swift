// What say() and holdHint() hand back (architecture.md 3.8).

import Foundation

/// A line that comes in sentence by sentence. `try await line.done` is the JS `await el.done`.
public struct Line {
    public let item: Item
    public let doneAt: StageMS
    let clock: StageClock
    public var done: Void {
        get async throws { try await clock.sleep(until: doneAt) }
    }
}

/// ui.js holdHint (lines 94-101): the instruction under a hold, gone while she holds, back 1400 ms after an early
/// release. A class, because `up()` puts a new hint item in the old one's place, as the web makes a new element
/// (S0 review SF1, B5). Pass `down` and `up` to `hold` as onDown and onUp; call `clear()` once the hold is done.
public final class HoldHint {
    /// The hint on screen now (a removed one after `down()` or `clear()`).
    public private(set) var item: Item
    private let stage: Stage
    private let region: Region
    private let text: String

    init(stage: Stage, region: Region, text: String, item: Item) {
        self.stage = stage
        self.region = region
        self.text = text
        self.item = item
    }

    /// `down: () => hl.clear()`: removed at the press.
    public func down() { stage.remove(item) }

    /// `up: () => { hl.clear(); hl = hint(parent, text, 1400); }`: removed, then a new hint shown 1400 ms later.
    public func up() {
        stage.remove(item)
        item = stage.hint(region, text, delay: 1400)
    }

    /// `clear: () => hl.clear()`: whatever hint is current goes (nothing is logged if it is gone already).
    public func clear() { stage.remove(item) }
}
