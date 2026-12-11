// FieldsView (D; architecture.md 3.12, map-look 2.11, deviation privacy-cover): her words. `textarea.tell` (no box:
// Cormorant 23 / 1.38, a hair underline, 150 tall, the caret cinnabar), and the lamp room's one-line gift
// field (`input.gift`: Cormorant 21, centred, 320 wide at most, an italic faint placeholder), and the gate's invitation
// code (`input.code`: mono 20, .3em, uppercase, centred, 12em wide). The text lives in the
// stage's Drafts until a button gives it; Return in the gift field gives it too. Every field is privacySensitive.
// lamp.js giveToLamp's box (`.giftBox`, one item): the gift's field, the note under it and Give it / Not tonight in a
// `.row`, centred and 12 apart; Give stays off until there are words (`give.disabled = !input.value.trim()`).
// In a snapshot the platform field is drawn as its face (ImageRenderer draws TextField and TextEditor as a yellow box).

import SwiftUI
import StillburnRules
import StillburnFlow

struct FieldsView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.renderMode) private var mode
    @Environment(\.drafts) private var drafts
    @Environment(\.access) private var access
    @FocusState private var focused: Bool

    var body: some View {
        switch item.content {
        case .field(let spec):
            Group {
                switch Self.face(spec) {
                case .tell: tell(spec)
                case .code: code(spec)
                case .gift: gift(spec)
                }
            }
            .privacySensitive()
            .accessibilityLabel(Text(verbatim: spec.label))
        case .giftBox(let spec, let note, let buttons):
            VStack(spacing: 12) {
                gift(spec)
                    .privacySensitive()
                    .accessibilityLabel(Text(verbatim: spec.label.isEmpty ? spec.placeholder : spec.label))
                    .part(item.id, "field")
                RoleText(text: note, role: .note, color: Palette.faint(access))
                    .part(item.id, "note")
                RowFlow {
                    ForEach(buttons.buttons.indices, id: \.self) { i in
                        let b = buttons.buttons[i]
                        Btn(spec: b, disabled: b.disabled && !Self.hasWords(text(spec).wrappedValue)) { press(i, b) }
                    }
                }
                .part(item.id, "row")
            }
            .frame(maxWidth: .infinity)
        default:
            EmptyView()
        }
    }

    /// The web's `input.value.trim()`: anything but spaces.
    static func hasWords(_ s: String) -> Bool {
        !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    enum Face { case tell, gift, code }

    /// Which field this is, from the script's kind (design-script): the telling box and the line said her own way are
    /// both asking.js's `textarea.tell`; a gift's line; the gate's code.
    static func face(_ spec: FieldSpec) -> Face {
        switch spec.kind {
        case .tell, .yourWay: return .tell
        case .gift: return .gift
        case .code: return .code
        }
    }

    private func text(_ spec: FieldSpec) -> Binding<String> {
        Binding(get: { drafts?.text[item.id] ?? spec.initial },
                set: { drafts?.text[item.id] = String($0.prefix(spec.maxLength)) })
    }

    /// `textarea.tell`'s height: `min-height: 150px` on four rows, and a textarea does not grow; the words scroll inside.
    static let tellHeight: Double = 150

    // `textarea.tell`: width 100 %, 150 tall whatever she writes, padding 6 0 12, the underline at its foot. Uncapped,
    // the live editor took the whole column and pushed the note and Give under the keyboard (the review of 2026-12-10,
    // item 3); the snapshot face is cut at the same box.
    @ViewBuilder private func tell(_ spec: FieldSpec) -> some View {
        let role = TextRole.tell
        Group {
            if mode == .snapshot {
                Text(verbatim: text(spec).wrappedValue)
                    .role(role)
                    .foregroundStyle(Palette.pearl)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: Self.tellHeight - 18, alignment: .top)
                    .clipped()
            } else {
                TextEditor(text: text(spec))
                    .font(role.font(bold: access.boldText))
                    .lineSpacing(max(0, role.leading(bold: access.boldText)))
                    .foregroundStyle(Palette.pearl)
                    .multilineTextAlignment(.leading)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .tint(Palette.cinnabar)
                    .autocorrectionDisabled(false)
                    .fieldTraits(multiline: true)
                    .focused($focused)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, minHeight: Self.tellHeight, maxHeight: Self.tellHeight, alignment: .topLeading)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline(access)).frame(height: 1) }
    }

    // `input.gift`: min(100 %, 320) wide, padding 8 0 10, centred; the placeholder italic and faint.
    @ViewBuilder private func gift(_ spec: FieldSpec) -> some View {
        let role = TextRole.gift
        let value = text(spec)
        Group {
            if mode == .snapshot {
                if value.wrappedValue.isEmpty {
                    // The role's font is the one nearest the text, so the placeholder's italic is a role of its own.
                    Text(verbatim: spec.placeholder).role(.giftPlaceholder).foregroundStyle(Palette.faint(access))
                } else {
                    Text(verbatim: value.wrappedValue).role(role).foregroundStyle(Palette.pearl)
                }
            } else {
                TextField(text: value, prompt: Text(verbatim: spec.placeholder).font(Faces.cormorant(21, italic: true))
                    .foregroundStyle(Palette.faint(access))) { Text(verbatim: spec.label) }
                    .textFieldStyle(.plain)
                    .font(role.font(bold: access.boldText))
                    .foregroundStyle(Palette.pearl)
                    .multilineTextAlignment(.center)
                    .tint(Palette.cinnabar)
                    .fieldTraits(multiline: false)
                    .focused($focused)
                    .onSubmit(give)
            }
        }
        .lineLimit(1)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .frame(maxWidth: 320)
        .frame(height: 44 - 1, alignment: .center)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline(access)).frame(height: 1).offset(y: 1) }
        .padding(.bottom, 1)
    }

    // `input.code`: 12em (240) wide, padding 10 0, mono 20 with .3em after each letter, uppercase, centred, a hair
    // underline; 47 tall. Its placeholder is the browser's own grey, drawn faint.
    @ViewBuilder private func code(_ spec: FieldSpec) -> some View {
        let role = TextRole.code
        let value = text(spec)
        Group {
            if mode == .snapshot {
                Text(verbatim: role.shown(value.wrappedValue.isEmpty ? spec.placeholder : value.wrappedValue))
                    .role(role)
                    .foregroundStyle(value.wrappedValue.isEmpty ? Palette.faint(access) : Palette.pearl)
            } else {
                TextField(text: value, prompt: Text(verbatim: role.shown(spec.placeholder)).foregroundStyle(Palette.faint(access))) {
                    Text(verbatim: spec.label)
                }
                .textFieldStyle(.plain)
                .font(role.font(bold: access.boldText))
                .tracking(role.kerning)
                .foregroundStyle(Palette.pearl)
                .multilineTextAlignment(.center)
                .tint(Palette.cinnabar)
                .codeTraits()
                .focused($focused)
                .onSubmit(give)
            }
        }
        .lineLimit(1)
        .padding(.vertical, 10)
        .frame(width: 240, height: 47 - 1, alignment: .center)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline(access)).frame(height: 1).offset(y: 1) }
        .padding(.bottom, 1)
    }

    /// Return gives the words, as the gift's Give button does (lamp.js: Enter clicks give, once there are words).
    private func give() {
        if case .giftBox(let spec, _, let g) = item.content, let first = g.buttons.first {
            if Self.hasWords(text(spec).wrappedValue) { press(0, first) }
            return
        }
        guard let p = stage.prompt(for: item), let d = drafts else { return }
        let s = Submit(stage: stage, drafts: d, prompt: p)
        if let r = s.value(t: t) { stage.answer(p.id, r) }
    }

    /// A gift box's button: the choice it is offered as (`choose` names it; a `clicked` is done), or, with the box's
    /// field asked for, the words (Give) or nothing (the quiet Not tonight), by the submit convention.
    private func press(_ i: Int, _ b: ButtonSpec) {
        let ref = ButtonRef(item: item.id, index: i)
        if let p = stage.prompts.last(where: { $0.buttons.contains(ref) }) {
            switch p.ask {
            case .clicked: stage.answer(p.id, .done)
            default: stage.answer(p.id, .index(p.buttons.firstIndex(of: ref) ?? 0))
            }
            return
        }
        guard let d = drafts, let s = Submit.bound(item, stage, drafts: d) else { return }
        if b.quiet {
            if let r = s.nothing { stage.answer(s.prompt.id, r) }
        } else if let r = s.value(t: t) {
            stage.answer(s.prompt.id, r)
        }
    }
}
