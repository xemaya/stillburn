// Screens, regions and sheets (architecture.md 3.8).

import Foundation
import Observation

nonisolated public enum ScreenKind: String, Sendable {
    case centred, top, scroll, night, plate, help, err
    /// home.js `screen('home')` (51d7779): the main screen.
    case home

    /// The classes the web's `screen(...)` call gives the section, besides `screen` (for transcripts).
    /// `help` is the web's `screen('top', 'help')`; `plate` its `plate-screen`; `err` the boot error's plain `screen()`.
    public var webClasses: [String] {
        switch self {
        case .centred, .err: return []
        case .top: return ["top"]
        case .scroll: return ["scroll"]
        case .night: return ["night"]
        case .plate: return ["plate-screen"]
        case .home: return ["home"]
        case .help: return ["top", "help"]
        }
    }
}

/// Extra web classes, as found. `reading` and `notice` are the web's `screen('scroll', 'reading' | 'notice')` (S0).
nonisolated public enum ScreenTag: String, Sendable { case compact, wide, quiet, reading, notice }

nonisolated public enum Slot: String, Sendable { case main, slot, below, corner }

nonisolated public struct Region: Hashable, Sendable {
    /// The id of the screen.
    public let screen: Int
    public let slot: Slot
    public init(screen: Int, slot: Slot) { self.screen = screen; self.slot = slot }
}

@Observable public final class Screen: Identifiable {
    public let id: Int
    public let kind: ScreenKind
    public let tags: [ScreenTag]
    public internal(set) var enteredAt: StageMS
    public internal(set) var leftAt: StageMS?
    public internal(set) var items: [Item] = []
    /// Items get their transcript number (`#<n>`) in order of appearance on their screen.
    @ObservationIgnored var appeared = 0

    init(id: Int, kind: ScreenKind, tags: [ScreenTag], at: StageMS) {
        self.id = id
        self.kind = kind
        self.tags = tags
        self.enteredAt = at
    }

    public var main: Region { Region(screen: id, slot: .main) }
    public var slot: Region { Region(screen: id, slot: .slot) }
    public var below: Region { Region(screen: id, slot: .below) }
    public var corner: Region { Region(screen: id, slot: .corner) }

    /// `screen <classes>` as the transcript writes it: the web's classes joined by dots, `centred` when none.
    var signature: String {
        let classes = kind.webClasses + tags.map(\.rawValue)
        return classes.isEmpty ? "centred" : classes.joined(separator: ".")
    }
}

/// The sheets above the stage: Privacy & help, its notice, help and erase views, the mark again.
/// String raw values name them in transcripts (`sheet open keeping`) and in walk files (S0).
/// The sheet's look: `keeping` (keeping.js's sheet), `mark` (mark.js's `div.sheet-in.mark-again`, centred), `notice`
/// (keeping.js's noticeView adds `notice` to the open sheet while the notice shows). The oracle names every sheet
/// keeping (`sheet open keeping`) and writes nothing for a class on the sheet itself, so the look never reaches the
/// transcript (C-23, the review of 2026-12-10). `help` has no script; D's layout tests use it.
nonisolated public enum Sheet: String, Equatable, Sendable { case keeping, notice, help, mark }

/// A sheet is a screen of its own above the stage (R7).
@Observable public final class SheetStage {
    /// The look, changed in place by `Stage.setSheetLook(_:)`.
    public internal(set) var kind: Sheet
    public let screen: Screen
    init(kind: Sheet, screen: Screen) { self.kind = kind; self.screen = screen }
}
