// The controls every D view shares (D; map-look 3.1, 3.2): the `.btn` face and its press, the wrapping `.row`, and
// how a button with no prompt of its own gives what the screen's form holds (the submit convention, below).

import SwiftUI
import StillburnRules
import StillburnFlow

/// `.btn`: Inter 500 11.5, .22em, uppercase; a capsule with a 1 pt pearl .32 border, padding 14 x 26, at least 48
/// tall. `.quiet`: no border, pearl-dim; `.quiet.left`: no side padding; `.danger`: pearl with a 1 pt cinnabar
/// underline 6 below; disabled: .22. Pressed: scale .97 and a .06 fill.
struct BtnStyle: ButtonStyle {
    var quiet = false
    var left = false
    var danger = false
    var stretch = false

    @Environment(\.access) private var access
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .role(.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(quiet && !danger ? Palette.pearlDim : Palette.pearl)
            .overlay(alignment: .bottom) {
                if danger {
                    Rectangle().fill(Palette.cinnabar).frame(height: 1).offset(y: 6)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, quiet && left ? 0 : 26)
            .frame(maxWidth: stretch ? .infinity : nil, minHeight: 48)
            .background {
                Capsule().fill(configuration.isPressed ? Palette.pressFill : Color.clear)
                if !quiet { Capsule().strokeBorder(Palette.buttonBorder, lineWidth: 1) }
            }
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(enabled ? 1 : 0.22)
    }
}

/// A `.btn` with its label as the web shows it.
struct Btn: View {
    let spec: ButtonSpec
    var stretch = false
    var disabled: Bool? = nil
    /// No side padding on a quiet button, as `.quiet.left` and the notice's row have it.
    var flush = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: TextRole.button.shown(spec.label))
        }
        .buttonStyle(BtnStyle(quiet: spec.quiet, left: spec.left || flush, danger: spec.danger, stretch: stretch))
        .disabled(disabled ?? spec.disabled)
        .accessibilityLabel(Text(verbatim: spec.label))
    }
}

/// `.row`: wraps, 10 apart both ways, each line centred (`justify-content: center; flex-wrap: wrap`).
struct RowFlow: Layout {
    var spacing: Double = 10
    var centred = true

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = BalancedText.finite(proposal.width) ?? .infinity
        let lines = Self.lines(subviews.map { $0.sizeThatFits(.unspecified) }, width: width, spacing: spacing)
        // fit-content, as the web's flex row is boxed: one line is as wide as it is; a row that wraps takes the room.
        let w = lines.count > 1 && width.isFinite ? width : lines.map(\.width).max() ?? 0
        let h = lines.map(\.height).reduce(0, +) + spacing * Double(max(0, lines.count - 1))
        return CGSize(width: w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = Double(bounds.minY)
        for line in Self.lines(sizes, width: Double(bounds.width), spacing: spacing) {
            var x = centred ? Double(bounds.midX) - line.width / 2 : Double(bounds.minX)
            for i in line.items {
                subviews[i].place(at: CGPoint(x: x, y: y + (line.height - sizes[i].height) / 2), anchor: .topLeading,
                                  proposal: ProposedViewSize(sizes[i]))
                x += sizes[i].width + spacing
            }
            y += line.height + spacing
        }
    }

    struct Run { var items: [Int]; var width: Double; var height: Double }

    static func lines(_ sizes: [CGSize], width: Double, spacing: Double) -> [Run] {
        var out: [Run] = []
        var cur = Run(items: [], width: 0, height: 0)
        for (i, s) in sizes.enumerated() {
            let w = Double(s.width), h = Double(s.height)
            if !cur.items.isEmpty && cur.width + spacing + w > width + 0.01 {
                out.append(cur)
                cur = Run(items: [], width: 0, height: 0)
            }
            cur.width += (cur.items.isEmpty ? 0 : spacing) + w
            cur.height = max(cur.height, h)
            cur.items.append(i)
        }
        if !cur.items.isEmpty { out.append(cur) }
        return out
    }
}

// MARK: - The submit convention

/// A button with no prompt of its own gives what the screen's open form holds: the telling field, the date fields,
/// the notice's ticks, the lifted object. The bordered button gives the value, and is enabled only while there is one
/// to give; the quiet one gives nothing (`.text(nil)`, `.notice(false, false)`). The web wires each button to its form
/// in the screen's script; here the form's prompt says what to send. A keep prompt is no form: its answer is the share
/// sheet's alone (KeepShare), so no button can say "not kept" while the sheet opens.
struct Submit {
    let stage: Stage
    let drafts: Drafts
    let prompt: Prompt

    /// The open form prompt on the button's screen, when the button has no prompt of its own.
    static func bound(_ item: Item, _ stage: Stage, drafts: Drafts) -> Submit? {
        let p = stage.prompts.last { p in
            switch p.ask {
            case .field, .dates, .notice, .take: break
            default: return false
            }
            guard let target = p.ask.item, let it = stage.item(target) else { return false }
            return it.region.screen == item.region.screen
        }
        return p.map { Submit(stage: stage, drafts: drafts, prompt: $0) }
    }

    /// The form's item.
    var target: Item? { prompt.ask.item.flatMap { stage.item($0) } }

    /// What the bordered button gives now, or nil while it has nothing to give (and is disabled).
    func value(t: StageMS) -> Reply? {
        guard let it = target else { return nil }
        switch prompt.ask {
        case .field:
            let spec: FieldSpec
            switch it.content {
            case .field(let f), .giftBox(let f, _, _): spec = f
            default: return nil
            }
            let text = (drafts.text[it.id] ?? spec.initial).trimmingCharacters(in: .whitespacesAndNewlines)
            let enough = spec.minWords > 0 ? Self.words(text) >= spec.minWords : !text.isEmpty
            return enough ? .text(text) : nil
        case .dates:
            return drafts.dates[it.id]?.key.map { .dates($0) }
        case .notice:
            guard let ticks = Self.ticks(it, stage) else { return nil }
            let on = drafts.ticks[ticks.item] ?? []
            return on.count >= ticks.count ? .notice(ai: on.contains(0), health: on.contains(1)) : nil
        case .take:
            guard case .objects(let objects) = it.content, let k = drafts.lifted[it.id], objects.indices.contains(k) else { return nil }
            let first = drafts.firstLift[it.id]
            let from = it.flags[.on] ?? it.at
            let ms = first.map { ($0.at - from) * stage.clock.pace.factor } ?? 0
            return .take(object: objects[k].object, first: first.flatMap { objects.indices.contains($0.index) ? objects[$0.index].object : nil },
                         ms: max(0, ms.rounded()))
        default:
            return nil
        }
    }

    /// Where the notice's agreements are, for a notice prompt asked of `it`: the rest itself, or the rest on the body's
    /// screen (consent.js's `div.notice-rest` after its `div.notice-body`). Drafts keep the ticks under the rest's id.
    static func ticks(_ it: Item, _ stage: Stage) -> (item: Int, count: Int)? {
        func rest(_ i: Item) -> (item: Int, count: Int)? {
            if case .noticeRest(let ticks, _, _, _) = i.content { return (i.id, ticks.count) }
            return nil
        }
        if let r = rest(it) { return r }
        let screen = stage.screens.first { $0.id == it.region.screen }
            ?? stage.sheet.flatMap { $0.screen.id == it.region.screen ? $0.screen : nil }
        return screen?.items.lazy.compactMap(rest).first
    }

    /// What the quiet button gives.
    var nothing: Reply? {
        switch prompt.ask {
        case .field: return .text(nil)
        case .notice: return .notice(ai: false, health: false)
        default: return nil
        }
    }

    /// The web's words(): runs of non-space.
    static func words(_ s: String) -> Int {
        s.split(whereSeparator: { $0.isWhitespace }).count
    }
}
