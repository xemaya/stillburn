// MetaView (D; architecture.md 3.12, map-look 3.3, 3.5): the plain lines: meta, note, title, anchor, the matter line,
// the big date, the sky's caption, the rule, the guardian's name and its Devanagari. Each is a role of Theme/Roles
// set in its colour; where it sits changes a few (a sheet's title and its later metas, which are its `h2`s; the notice's
// foot; the resting lamp's note, 18em at most).

import SwiftUI
import StillburnRules
import StillburnFlow

struct MetaView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.place) private var place
    @Environment(\.access) private var access

    var body: some View {
        let align: TextAlignment = place.family.left && !centredOnNotice ? .leading : .center
        switch item.content {
        case .meta(let text, let red):
            if place.sheet != nil, !place.first, place.sheet != .mark {
                // `.sheet h2`: mono 10.5, .22em, uppercase, pearl-dim (keeping.js's section headings).
                RoleText(text: text, role: .sheetHeading, color: Palette.pearlDim, align: align)
            } else {
                RoleText(text: text, role: .meta, color: red ? Palette.cinnabar : Palette.faint(access), align: align)
            }
        case .note(let text, let plain):
            if place.noticeRest {
                RoleText(text: text, role: .noticeFoot, color: Palette.pearlDim, align: .leading)
            } else {
                RoleText(text: text, role: restingNote ? TextRole.note.with(maxWidth: 18 * 12.5) : .note,
                         color: plain ? Palette.pearlDim : Palette.faint(access), align: align)
            }
        case .title(let text):
            if place.sheet != nil || place.kind == .help {
                RoleText(text: text, role: .sheetTitle, align: .leading)
            } else {
                RoleText(text: text, role: .title(m), align: align)
            }
        case .anchor(let text):
            RoleText(text: text, role: .anchor, color: Palette.pearlDim, align: align)
        case .matter(let text):
            // Her matter, in her words (E3).
            RoleText(text: text, role: .matter(m), align: align, balanced: true)
                .privacySensitive()
        case .bigDate(let text):
            RoleText(text: text, role: .dateBig, align: align)
        case .caption(let text):
            caption(text)
        case .rule:
            // `.rule`: 46 wide and 0 tall on the web; Q37 draws its hairline without moving anything.
            Color.clear
                .frame(width: 46, height: 0)
                .overlay(Rectangle().fill(Palette.hairline(access)).frame(width: 46, height: 1))
                .accessibilityHidden(true)
        case .guardianName(let name, let deva):
            VStack(spacing: 0) {
                RoleText(text: name, role: .title(m))
                RoleText(text: deva, role: .deva, color: Palette.pearlDim)
            }
            .accessibilityElement(children: .combine)
        default:
            EmptyView()
        }
    }

    /// The notice keeps its meta centred (`.notice > .meta`).
    private var centredOnNotice: Bool {
        if case .meta = item.content, place.notice { return true }
        return false
    }

    /// The resting lamp's line under the dots: a note at most 18em (lamp.js resting), in the screen itself (the gift's
    /// note under its field is a plain one).
    private var restingNote: Bool {
        guard item.region.slot == .main, let s = stage.screens.first(where: { $0.id == item.region.screen }) else { return false }
        return s.items.contains { if case .nights = $0.content { return true } else { return false } }
    }

    /// The sky's caption (`div.fade`): its first line a meta, the next a note ("the scales of Libra") or, when it
    /// starts in capitals, a second meta ("Cast from the night, ...").
    @ViewBuilder private func caption(_ text: String) -> some View {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        VStack(spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                if i == 0 || lines[i].first?.isUppercase == true {
                    RoleText(text: lines[i], role: .meta, color: Palette.faint(access))
                } else {
                    RoleText(text: lines[i], role: .note, color: Palette.faint(access))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
