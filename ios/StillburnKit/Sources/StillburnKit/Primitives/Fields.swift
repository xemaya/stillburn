// FieldsView (D; architecture.md 3.12, map-look 2.11, deviation privacy-cover): her words. `textarea.tell` (no box:
// Cormorant 23 / 1.38, a hair underline, at least 150 tall, the caret cinnabar), and the lamp room's one-line gift
// field (`input.gift`: Cormorant 21, centred, 320 wide at most, an italic faint placeholder), and the gate's invitation
// code (`input.code`: mono 20, .3em, uppercase, centred, 12em wide). The text lives in the
// stage's Drafts until a button gives it; Return in the gift field gives it too. Every field is privacySensitive.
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
        if case .field(let spec) = item.content {
            Group {
                switch Self.face(spec) {
                case .tell: tell(spec)
                case .code: code(spec)
                case .gift: gift(spec)
                }
            }
            .privacySensitive()
            .accessibilityLabel(Text(verbatim: spec.label))
        }
    }

    enum Face { case tell, gift, code }

    /// Which field this is. S0's FieldSpec has no kind (design-script's `kind: .tell/.yourWay/.gift/.code` is a LEAD
    /// REQUEST), so: several lines is the telling field, one line of at most 12 characters the gate's code (its web
    /// `maxlength`), any other line the gift.
    static func face(_ spec: FieldSpec) -> Face {
        if spec.multiline { return .tell }
        return spec.maxLength <= 12 ? .code : .gift
    }

    private func text(_ spec: FieldSpec) -> Binding<String> {
        Binding(get: { drafts?.text[item.id] ?? spec.initial },
                set: { drafts?.text[item.id] = String($0.prefix(spec.maxLength)) })
    }

    // `textarea.tell`: width 100 %, min-height 150, padding 6 0 12, the underline at its foot.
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
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline(access)).frame(height: 1) }
    }

    // `input.gift`: min(100 %, 320) wide, padding 8 0 10, centred; the placeholder italic and faint.
    @ViewBuilder private func gift(_ spec: FieldSpec) -> some View {
        let role = TextRole.gift
        let value = text(spec)
        Group {
            if mode == .snapshot {
                if value.wrappedValue.isEmpty {
                    Text(verbatim: spec.placeholder).role(role.with(size: role.size)).font(Faces.cormorant(21, italic: true))
                        .foregroundStyle(Palette.faint(access))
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

    /// Return gives the words, as the gift's Give button does (lamp.js: Enter clicks give).
    private func give() {
        guard let p = stage.prompt(for: item), let d = drafts else { return }
        let s = Submit(stage: stage, drafts: d, prompt: p)
        if let r = s.value(t: t) { stage.answer(p.id, r) }
    }
}
