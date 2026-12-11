// KeepingSheet (D; architecture.md 3.12, map-look 2.9; R7): the Privacy & help sheet's paragraphs (Inter 300 14.5 /
// 1.55, pearl, at the left) and its status line (pearl, at least 1.5em, saying what failed). The web's status is
// `role: 'status'`, which a screen reader reads out when it changes: here VoiceOver is told the words (the review of
// 2026-12-10, item 9: with focus on the button, an erase that failed was never said). On the crisis page a paragraph
// is `.help p` (Inter 15 / 1.55): its word and the danger line (HelpBox.parts).

import SwiftUI
import StillburnFlow

struct KeepingSheet: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.place) private var place
    @Environment(\.renderMode) private var mode

    var body: some View {
        switch item.content {
        case .para(let text):
            RoleText(text: text, role: Self.para(place), align: place.family.left ? .leading : .center)
                .frame(maxWidth: .infinity, alignment: place.family.left ? .leading : .center)
        case .status(let text):
            RoleText(text: text, role: .sheetPara, align: .leading)
                .frame(maxWidth: .infinity, minHeight: 14.5 * 1.5, alignment: .topLeading)
                .onChange(of: text) { _, now in
                    guard mode == .live, !now.isEmpty else { return }
                    Self.announce(now)
                }
        default:
            EmptyView()
        }
    }

    /// Says the words to VoiceOver, ahead of what it reads next (the buttons coming back on), as `role: 'status'` does.
    static func announce(_ text: String) {
        var said = AttributedString(text)
        said.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(said).post()
    }

    /// `.help p` on the crisis page, `.sheet p` on a sheet (the help view's box included: `.sheet p` comes later).
    static func para(_ place: Place) -> TextRole {
        place.sheet == nil && place.kind == .help ? .helpPara : .sheetPara
    }
}
