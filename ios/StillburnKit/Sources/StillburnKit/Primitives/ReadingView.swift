// ReadingView (D; architecture.md 3.12, map-look 2.5, 2.12, 3.13): the reading's parts and the plan's rows.
//
// The reading (`screen('scroll','reading')`) is a column of parts 16 apart, each coming in over 1 s with a 6 pt rise
// (StageBody's ItemLook): the date, the lot line (the small lot beside its name, grade and clause), the poem, the
// block's name, the verdict (each sentence a block, 8 apart), what gives and when, the syllable, the guardian's word,
// what was foretold, and the last meta at 9 pt. The plan is a list 336 wide at most: rows of an icon (46) and a line
// (Cormorant 19.5 / 1.36), 20 apart, each arriving 1.56 s after the one before, as asking.js appends them.
//
// PlanRow.icon names the picture: "lot" (the small lot whole-broken-whole-whole-broken-whole), "stars", "lamp", or
// "seal:" and the guardian's seed syllable (the small stamped seal).

import SwiftUI
import StillburnRules
import StillburnFlow

struct ReadingView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.access) private var access

    var body: some View {
        switch item.content {
        case .plan(let rows): plan(rows)
        case .readingPart(let part): self.part(part)
        default: EmptyView()
        }
    }

    // MARK: The reading

    @ViewBuilder private func part(_ p: ReadingPart) -> some View {
        switch p {
        case .date(let text):
            RoleText(text: text, role: .meta, color: Palette.faint(access))
        case .lot(let number, let name, let grade, let clause, let lines, let moving):
            // `.lotline`: the small lot and a left-aligned block, 18 apart, centred as a row.
            HStack(alignment: .center, spacing: 18) {
                SmallLot(lines: lines, moving: moving, width: 46, line: 4, gap: 5)
                VStack(alignment: .leading, spacing: 0) {
                    RoleText(text: "Lot \(number) · " + name, role: .meta, color: Palette.faint(access), align: .leading)
                    RoleText(text: grade, role: .meta, color: Palette.cinnabar, align: .leading)
                    RoleText(text: clause, role: .note, color: Palette.faint(access), align: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: m.column)
            .accessibilityElement(children: .combine)
        case .poem(let lines):
            FitContent(max: TextRole.poem.maxWidth) {
                VStack(spacing: 0) {
                    ForEach(lines.indices, id: \.self) { i in RoleText(text: lines[i], role: .poem.with(maxWidth: nil)) }
                }
            }
            .accessibilityElement(children: .combine)
        case .block(let text):
            RoleText(text: text, role: .blockName(m), balanced: true)
        case .verdict(let sentences):
            let role = TextRole.verdict(m)
            FitContent(max: role.maxWidth) {
                VStack(spacing: 0) {
                    ForEach(sentences.indices, id: \.self) { i in
                        RoleText(text: sentences[i], role: role.with(maxWidth: nil)).padding(.bottom, 8)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        case .loosen(let text):
            RoleText(text: text, role: .gives(m))
        case .when(let meta, let lines):
            sub(meta, lines)
        case .between(let lines):
            sub(ReadingWords.betweenMeta, lines)
        case .special(let text):
            RoleText(text: text, role: .special, color: Palette.pearlDim)
        case .bijaMark(let text):
            RoleText(text: text, role: .bijaMark, color: Palette.cinnabar)
        case .guardian(let text):
            RoleText(text: text, role: .guardian)
        case .foretold(let text):
            RoleText(text: text, role: .foretold, color: Palette.paper)
        case .byChart(let text):
            RoleText(text: text, role: .metaSmall, color: Palette.faint(access))
        }
    }

    /// A night to act, or the current between two stars: meta, `.gives`, then `.special`, 16 apart as the reading's
    /// own parts are on the web.
    private func sub(_ meta: String, _ lines: [String]) -> some View {
        VStack(spacing: 16) {
            RoleText(text: meta, role: .meta, color: Palette.faint(access))
            if let first = lines.first { RoleText(text: first, role: .gives(m)) }
            if lines.count > 1 { RoleText(text: lines[1], role: .special, color: Palette.pearlDim) }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: The plan

    private func plan(_ rows: [PlanRow]) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(rows.indices.filter { t >= appended($0) }, id: \.self) { i in
                let k = Transition.rise(from: appended(i) + Tempo.planRowFirst, t: t, ms: Tempo.part)
                HStack(alignment: .center, spacing: 18) {
                    icon(rows[i].icon)
                        .frame(width: 46, height: 46)
                        .accessibilityHidden(true)
                    RoleText(text: rows[i].text, role: .planRow, align: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .opacity(k)
                .offset(y: Tempo.partRise * (1 - k))
            }
        }
        .frame(maxWidth: min(m.column, 21 * 16), alignment: .leading)
    }

    /// When row `i` joins the list: one every 1.56 s from the list's own arrival.
    private func appended(_ i: Int) -> StageMS { item.at + Double(i) * Tempo.planRowEvery }

    @ViewBuilder private func icon(_ name: String) -> some View {
        if name == "lot" {
            SmallLot(lines: [1, 0, 1, 1, 0, 1], moving: 0, width: 34, line: 3, gap: 4)
        } else if name == "stars" {
            ZStack {
                GlyphShape(glyph: StarsGlyph.glyph).opacity(0.55)
                Canvas { ctx, size in
                    let k = size.width / 64
                    for (x, y, r, o) in StarsGlyph.stars {
                        ctx.fill(Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k)),
                                 with: .color(Palette.pearl.opacity(o)))
                    }
                }
            }
            .frame(width: 36, height: 36)
        } else if name == "lamp" {
            GlyphShape(glyph: OBJECT_SVG[.lamp]).frame(width: 36, height: 36)
        } else if name.hasPrefix("seal:") {
            SmallSeal(bija: String(name.dropFirst(5)), size: 42, bijaSize: 15)
        }
    }
}

/// glyphs.js hexagram(small): six lines, bottom first, `width` wide, `line` tall, `gap` apart; a broken line is two
/// pieces 41 % wide; the moving line (1-based) is cinnabar; each line has a soft glow.
struct SmallLot: View {
    let lines: [Int]
    let moving: Int
    let width: Double
    let line: Double
    let gap: Double

    var body: some View {
        VStack(spacing: gap) {
            ForEach(lines.indices.reversed(), id: \.self) { i in
                let colour = i + 1 == moving ? Palette.cinnabar : Palette.pearl
                let glow = i + 1 == moving ? Palette.cinnabar.opacity(0.5) : Palette.warm.opacity(0.35)
                HStack(spacing: 0) {
                    if lines[i] != 0 {
                        RoundedRectangle(cornerRadius: 1).fill(colour)
                    } else {
                        RoundedRectangle(cornerRadius: 1).fill(colour).frame(width: width * 0.41)
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 1).fill(colour).frame(width: width * 0.41)
                    }
                }
                .frame(width: width, height: line)
                .shadow(color: glow, radius: 5)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The small stamped seal of a plan row (map-look 3.9): a cinnabar disc with a rough ring, the syllable in paper.
/// E's SealView draws the seal on its own screens; this is the 42 pt icon only.
struct SmallSeal: View {
    let bija: String
    let size: Double
    let bijaSize: Double

    var body: some View {
        ZStack {
            Circle().fill(Palette.cinnabar)
            Circle().strokeBorder(Palette.cinnabar, lineWidth: 4.5 * size / 120)
            Circle().inset(by: size * 7 / 120).strokeBorder(Palette.paper.opacity(0.7), lineWidth: 1 * size / 120)
            Text(verbatim: bija)
                .font(Faces.deva(bijaSize))
                .foregroundStyle(Palette.paper)
                .offset(y: 1)
        }
        .frame(width: size, height: size)
    }
}

/// Words the reading draws that its parts do not carry: the meta over the current between two stars. Copied from
/// web/js/copy.js BETWEEN.meta on 2026-12-10; A's generated BETWEEN replaces it.
enum ReadingWords {
    static let betweenMeta = "Between your stars"
}
