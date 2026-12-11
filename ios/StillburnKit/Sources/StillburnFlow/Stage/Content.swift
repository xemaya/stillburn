// Every kind of thing a script puts on screen (architecture.md 3.9). Changes only through the lead.
// The payload fields are S0's first cut from the JS inventory (map-flow-front 4, map-flow-back 0.3 and 4.3), and
// so are the signatures: B, D and E refine them through the lead. S0 review B6 and A1 made one pass against the
// web's elements: the lamp is three items (orb, meta, nights) as lampView appends them; the poem and the bija mark
// are parts of their own; the guardian's name has a case; fields carry their starter and word minimum; help lines
// carry the web's triples; in-place changes go through `Stage.update(_:to:)`.
// The signature audit of 2026-12-10 checked every case against the oracle's shim (ios/tools/walk/shim.mjs sig() and
// generic()) on the real web code: SignatureTests pins each line it found.

import Foundation
import StillburnRules

/// The `say` classes: `p.voice`, `p.voice.small`, ...; `matter` is asking.js:166's `say(el, r.line, { cls: 'matter' })`,
/// a `p.matter` (S0 review B6).
nonisolated public enum Voice: String, Sendable {
    case voice, small, dim, big, quiet, matter
    /// home.js's tonight's line, `say(words, lineFor(...), { cls: 'voice small line' })`: drawn as the main screen's line,
    /// written `p.voice.small` (the oracle keeps only small, dim, big and quiet).
    case line
}

nonisolated public enum Content: Equatable, Sendable {
    /// p.voice[.small|.dim] > span.s
    case voice(Voice, sentences: [String])
    /// div.meta[.red]
    case meta(String, red: Bool)
    /// keeping.js's section headings in a sheet: h2 (D lead request 2).
    case heading(String)
    /// div.note[.plain]
    case note(String, plain: Bool)
    case hint(String)
    /// The web's own menu entry where the web places it.
    case corner(String)
    /// A plain h1: keeping.js's view titles (:62, :101, :123) and the crisis page's title (help.js:17). The web's only
    /// h1.title is the guardian's name, inside .guardianName; the gate's "Stillburn" is a `.meta`.
    case title(String)
    case buttons(ButtonGroup)
    /// The confirmed matter line.
    case anchor(String)
    /// p.matter built with h() (asking.js:208). The oracle writes any p.matter as its sentences joined by one space.
    case matter(String)
    case field(FieldSpec)
    /// lamp.js:302-309 giveToLamp's box, one item: the gift's input, the note under it, and Give / Not tonight.
    case giftBox(FieldSpec, note: String, buttons: ButtonGroup)
    case dates(DateSpec)
    case bigDate(String)
    case doors([DoorButton])
    case cards([Card])
    case objects([ObjectChoice])
    /// div.orb-hit > div.orb: the breath's light, the lamp, the acts' orbs. `vowSeal`: lamp.js:195-197 returnVow appends
    /// div.vow-seal > seal(bija, small) into the orb-hit, and the oracle writes it after the state as the orb's inside.
    case orb(OrbState, vowSeal: SealSpec? = nil)
    /// div.nights: the lamp's seven night dots, the first `lit` lit (lamp.js lampView). With the orb and a
    /// `.meta`, the three items lampView appends (S0 review B6; LampLook is gone).
    case nights(lit: Int)
    case seal(SealSpec)
    case hexagram(HexagramSpec)
    /// reading.js turnSky's captions: div.fade > div.meta + div.note (her star) or + div.meta (the lot cast)
    /// (B lead request 6).
    case caption(String, String, note: Bool)
    case plan([PlanRow])
    case ring(RingSpec)
    case plate(PlateSpec)
    case readingPart(ReadingPart)
    case paper(PaperSpec)
    case knot
    /// clearing.js:157-159, the call-back act: div.gather > div.orb. The count is the view's (its lights), not the web's.
    case lights(count: Int)
    /// canvas.mark (mark.js:205, giveMark) and canvas.mark.lit (mark.js:314, showMark). A canvas has no text, so the
    /// glyph is not in the signature; the trace's `lit` on giveMark's canvas is `Stage.set(_:.lit)`, a class line.
    case mark(MarkGlyph, traced: Bool)
    /// Staged only; never persisted, never sent. lamp.js wraps the words into lines (wrap 24 for the gift, 26 for the
    /// vow's line) as div.giftline each in div.giftwords; the vow night's are div.giftwords.fade > div.giftline.dim.
    case giftWords(lines: [String], vow: Bool)
    case packs([PackOffer])
    case notice(NoticeSpec)
    /// consent.js's `div.fade.notice-rest`: the two agreements, the links, Agree / Keep my words here, and the line
    /// under them (B lead request 7). `.notice` stays the notice body.
    case noticeRest(ticks: [String], links: [String], buttons: [String], foot: String)
    /// keeping.js:133-135 helpView: help.js helpLines(box, {body}) filled into div.help.helpbox, one item.
    case helpLines(HelpBox)
    /// One help row as its own item, as help.js crisis() appends them to the page: a [what | span who].
    case helpLine(HelpLine)
    /// help.js:22's a.more, the public page with every country's lines.
    case helpMore(String)
    case links([LinkSpec])
    case rule
    case spacer(Double)
    /// A plain `p` (the sheet's views) (R7).
    case para(String)
    /// `p.forget-status`, a live region; "" when empty (R7).
    case status(String)
    /// opening.js:312 the guardian's name and its Devanagari: div.fade > h1.title + div.deva (S0 review B6).
    case guardianName(name: String, deva: String)

    // The main screen (home.js, 51d7779). Shells for the views (ios-catch-up): the leader draws them.
    /// home.js `div.plate.home-card`: her guardian's card, with the dust on its edges (0: none; dust.js levels 1...5).
    /// The dust is cleared on the item itself, as the haze was on the plate.
    case homeCard(HomeCard)
    /// home.js `div.card-name`: the guardian's name under the card.
    case cardName(String)
    /// home.js the lamp row: `button.lamp-row.due` when due (tapping it tends), else `div.lamp-row`.
    case homeLamp(HomeLamp)
    /// home.js `button.ask.fade`: the quiet way in when no lamp burns.
    case ask(String)

    /// The web's tag.classes and text, e.g. `p.voice.small "..."`, for transcripts.
    public var signature: String {
        func q(_ s: String) -> String { "\"" + s + "\"" }
        func list(_ xs: [String]) -> String { "[" + xs.joined(separator: " | ") + "]" }
        switch self {
        case .voice(let v, let s):
            let tag = v == .voice ? "p.voice" : v == .matter ? "p.matter" : v == .line ? "p.voice.small" : "p.voice." + v.rawValue
            return tag + " " + q(s.joined(separator: " "))
        case .meta(let t, let red): return "div.meta" + (red ? ".red" : "") + " " + q(t)
        case .heading(let t): return "h2 " + q(t)
        case .note(let t, let plain): return "div.note" + (plain ? ".plain" : "") + " " + q(t)
        case .hint(let t): return "div.hint " + q(t)
        case .corner(let t): return "button.corner " + q(t)
        case .title(let t): return "h1 " + q(t)
        case .buttons(let g):
            if g.buttons.count == 1, let b = g.buttons.first { return b.signature }
            return "div." + (g.stacked ? "stack" : "row") + " " + list(g.buttons.map(\.label))
        case .anchor(let t): return "div.anchor " + q(t)
        case .matter(let t): return "p.matter " + q(Sentences.split(t).joined(separator: " "))
        case .field(let f): return (f.multiline ? "textarea.tell" : "input") + " max=\(f.maxLength)"
        case .giftBox(let f, let note, let g):
            return "div.giftbox.fade " + list([Content.field(f).signature, "div.note " + q(note), Content.buttons(g).signature])
        case .dates(let d): return "div.datebox " + list(d.labels)
        case .bigDate(let t): return "div.date-big " + q(t)
        case .doors(let d): return "div.doors [" + d.map { $0.label + ($0.lit ? "*" : "") }.joined(separator: " ") + "]"
        case .cards(let c): return "div.cards " + list(c.map(\.label))
        case .objects(let o): return "div.objects " + list(o.map(\.name))
        case .orb(let s, let seal):
            return "div.orb" + (s.rawValue.isEmpty ? "" : "." + s.rawValue) + (seal.map { " " + list([Content.seal($0).signature]) } ?? "")
        case .nights(let lit): return "div.nights lit=\(lit)"
        case .seal(let s):
            let seal = (s.vow ? "div.vow-seal" : "div.seal") + (s.small ? ".small" : "") + " " + q(s.bija)
            return s.held ? "div " + list([seal]) : seal
        case .hexagram(let h):
            return "svg.hexagram [" + h.lines.map(String.init).joined(separator: " ") + "] moving=\(h.moving)" + (h.large ? " large" : "")
        case .caption(let a, let b, let note): return "div.fade [div.meta " + q(a) + " | div." + (note ? "note " : "meta ") + q(b) + "]"
        case .plan(let rows): return "div.plan " + list(rows.map(\.text))
        case .ring(let r): return "svg.ring natal=\(r.natal)" + (r.tonight.map { " tonight=\($0)" } ?? "")
        case .plate(let p): return "div.plate " + p.guardian.rawValue + (p.haze ? " haze" : "")
        case .readingPart(let p): return p.signature
        // clearing.js builds the paper with its one line as text (`h('div.paperline', {}, line)`), as .poem and .verdict.
        // An empty line leaves the paper with no text, and the oracle writes the bare element.
        case .paper(let p):
            let t = p.lines.joined(separator: " ")
            return "div.paperline" + (Sentences.jsTrim(t).isEmpty ? "" : " " + q(t))
        case .knot: return "canvas.knot"
        case .lights: return "div.gather [div.orb]"
        case .mark(_, let traced): return "canvas.mark" + (traced ? ".lit" : "")
        case .giftWords(let lines, let vow):
            return "div.giftwords" + (vow ? ".fade" : "") + " " + list(lines.map { "div.giftline" + (vow ? ".dim" : "") + " " + q($0) })
        case .packs(let p): return "div.packs " + list(p.map(\.title))
        case .notice(let n): return "div.notice-body " + q(n.version)
        case .noticeRest(let ticks, let links, let buttons, let foot):
            return "div.fade.notice-rest " + list(ticks.map { "button.tick [span.box | span " + q($0) + "]" }
                + ["div.links " + list(links), "div.row " + list(buttons), "p.notice-foot " + q(foot)])
        case .helpLines(let b): return "div.help.helpbox " + list(b.parts.map(\.signature))
        case .helpLine(let l): return "a " + list([q(l.what), "span " + q(l.service)])
        case .helpMore(let t): return "a.more " + q(t)
        case .links(let l): return "div.links " + list(l.map(\.label))
        case .rule: return "div.rule"
        // reading.js:185, the web's only spacer: h('div', { style: { height: '20px' } }) (B lead request 8).
        case .spacer: return "div"
        case .para(let t): return "p " + q(t)
        case .status(let t): return "p.forget-status " + q(t)
        case .guardianName(let name, let deva): return "div.fade " + list(["h1.title " + q(name), "div.deva " + q(deva)])
        case .homeCard(let c): return "div.plate " + c.guardian.rawValue
        case .cardName(let t): return "div.card-name " + q(t)
        case .homeLamp(let l):
            let orb = "span.lamp-orb [div.orb." + l.orb.rawValue + "]"
            let text = "span.lamp-text " + list(["span.meta " + q(l.label)] + (l.forLine.map { ["span.lamp-for " + q($0)] } ?? []))
            return (l.due ? "button.lamp-row.due " : "div.lamp-row ") + list([orb, text])
        case .ask(let t): return "button.ask " + q(t)
        }
    }

    /// Every string this content puts on screen, for StringChecks (S0).
    public var strings: [String] {
        switch self {
        case .voice(_, let s): return s
        case .meta(let t, _), .heading(let t), .note(let t, _), .hint(let t), .corner(let t), .title(let t), .anchor(let t),
             .matter(let t), .bigDate(let t), .para(let t), .status(let t), .helpMore(let t), .cardName(let t), .ask(let t):
            return [t]
        case .homeLamp(let l): return [l.label] + (l.forLine.map { [$0] } ?? [])
        case .giftWords(let lines, _): return lines
        case .giftBox(let f, let note, let g): return [f.label, f.placeholder, note] + g.buttons.map(\.label)
        case .caption(let a, let b, _): return [a, b]
        case .buttons(let g): return g.buttons.map(\.label)
        case .field(let f): return [f.label, f.placeholder] + (f.initial.isEmpty ? [] : [f.initial])
        case .dates(let d): return d.months + d.labels
        case .doors(let d): return d.map(\.label)
        case .cards(let c): return c.map(\.label)
        case .objects(let o): return o.map(\.name)
        case .seal(let s): return [s.bija]
        case .orb(_, let seal): return seal.map { [$0.bija] } ?? []
        // The row pictures are aria-hidden, except the mark row's seal, which shows its bija (asking.js:267-269).
        case .plan(let rows): return rows.flatMap { row in (row.sealBija.map { [$0] } ?? []) + [row.text] }
        case .ring(let r): return r.labels
        case .readingPart(let p): return p.strings
        case .paper(let p): return p.lines
        // What drawMark puts on the canvas: the bija and the mansion's name in capitals (mark.js:107, :134).
        case .mark(let m, _): return [m.bija, Rules.mansionName(m.natal).uppercased()]
        case .packs(let p): return p.flatMap { [$0.title, $0.line] + ($0.displayPrice.map { [$0] } ?? []) }
        case .notice(let n): return [n.provider] + n.paragraphs + n.ticks
        case .noticeRest(let ticks, let links, let buttons, let foot): return ticks + links + buttons + [foot]
        case .helpLines(let b): return b.parts.flatMap(\.strings)
        case .helpLine(let l): return [l.what, l.service]
        case .guardianName(let name, let deva): return [name, deva]
        case .links(let l): return l.map(\.label)
        case .nights, .hexagram, .plate, .knot, .lights, .rule, .spacer, .homeCard: return []
        }
    }

    /// Guardian content, the only place Devanagari may be staged (5.5 StringChecks): the seal, the guardian's name,
    /// the reading's bija mark, the mark (its seal) (S0 review B6).
    public var allowsDevanagari: Bool {
        switch self {
        case .seal, .guardianName, .mark: return true
        case .orb(_, let seal): return seal != nil
        case .plan(let rows): return rows.contains { $0.sealBija != nil }
        case .readingPart(let p): if case .bijaMark = p { return true } else { return false }
        default: return false
        }
    }

    /// The visible text of button `i` in this item, for transcripts (`choose -> <label>`, `clicked <label>`).
    public func buttonLabel(_ i: Int) -> String? {
        func at<T>(_ xs: [T], _ f: (T) -> String) -> String? { xs.indices.contains(i) ? f(xs[i]) : nil }
        switch self {
        case .buttons(let g), .giftBox(_, _, let g): return at(g.buttons) { $0.label }
        case .doors(let d): return at(d) { $0.label }
        case .cards(let c): return at(c) { $0.label }
        case .objects(let o): return at(o) { $0.name }
        case .packs(let p): return at(p) { $0.title }
        case .links(let l): return at(l) { $0.label }
        case .corner(let t), .ask(let t): return i == 0 ? t : nil
        case .homeLamp(let l): return i == 0 && l.due ? l.label : nil
        default: return nil
        }
    }
}

/// What a button opens from the chrome when no prompt owns it: the resting lamp's "See your mark again" (lamp.js:64,
/// `again.addEventListener('click', () => showMark(mark))`), which the views send to StageActions.openMark ->
/// FlowHost.openMark, as the corner word goes to openMenu (the review of 2026-12-10: the button did nothing).
nonisolated public enum Opens: String, Sendable, Hashable { case mark }

nonisolated public struct ButtonSpec: Equatable, Sendable {
    public var label: String
    public var quiet: Bool
    public var disabled: Bool
    /// `.left`, `.danger` (the sheet's buttons) (R7).
    public var left: Bool
    public var danger: Bool
    /// The sheet the chrome opens when it is pressed and no prompt owns it. Not in the signature: the oracle sees a
    /// plain button, and the sheet's own lines follow.
    public var opens: Opens?
    public init(label: String, quiet: Bool = false, disabled: Bool = false, left: Bool = false, danger: Bool = false,
                opens: Opens? = nil) {
        self.label = label; self.quiet = quiet; self.disabled = disabled; self.left = left; self.danger = danger
        self.opens = opens
    }
    var signature: String {
        "button.btn" + (quiet ? ".quiet" : "") + (left ? ".left" : "") + (danger ? ".danger" : "") + " \"" + label + "\""
    }
}

nonisolated public struct ButtonGroup: Equatable, Sendable {
    public var buttons: [ButtonSpec]
    public var stacked: Bool
    public init(buttons: [ButtonSpec], stacked: Bool = false) { self.buttons = buttons; self.stacked = stacked }
}

nonisolated public struct ButtonRef: Equatable, Sendable {
    /// The item's id.
    public let item: Int
    /// The button's index within the item.
    public let index: Int
    public init(item: Int, index: Int) { self.item = item; self.index = index }
}

nonisolated public struct DoorButton: Equatable, Sendable {
    public var door: Door
    public var label: String
    public var lit: Bool
    public init(door: Door, label: String, lit: Bool) { self.door = door; self.label = label; self.lit = lit }
}

nonisolated public struct Card: Equatable, Sendable {
    public var key: String
    public var label: String
    public init(key: String, label: String) { self.key = key; self.label = label }
}

nonisolated public struct ObjectChoice: Equatable, Sendable {
    public var object: WarmObject
    public var name: String
    public init(object: WarmObject, name: String) { self.object = object; self.name = name }
}

nonisolated public struct FieldSpec: Equatable, Sendable {
    /// design-script's field kinds: the telling box, the line said her own way, a gift's line, the gate's code
    /// (D lead request 6). asking.js's sayItYourWay is a `textarea.tell` too.
    public enum Kind: String, Sendable { case tell, yourWay, gift, code }
    public var kind: Kind
    public var label: String
    public var placeholder: String
    public var maxLength: Int
    public var multiline: Bool
    /// The text the field starts with: tell's starter (asking.js:91-103), the line to say her own way (asking.js:194).
    public var initial: String
    /// Give is enabled only from this many words (tell: words(starter) + 2); 0: any text (S0 review B6).
    public var minWords: Int
    public init(label: String, placeholder: String, maxLength: Int, multiline: Bool, initial: String = "", minWords: Int = 0,
                kind: Kind = .gift) {
        self.label = label; self.placeholder = placeholder; self.maxLength = maxLength; self.multiline = multiline
        self.initial = initial; self.minWords = minWords; self.kind = kind
    }
}

nonisolated public struct DateSpec: Equatable, Sendable {
    public var years: [Int]
    public var months: [String]
    public var labels: [String]
    public init(years: [Int], months: [String], labels: [String]) { self.years = years; self.months = months; self.labels = labels }
}

/// `held`: opening.js's breath takes `idle` off at the press, so the orb has no state class (`div.orb`)
/// (B lead request 3).
nonisolated public enum OrbState: String, Sendable { case idle, flicker, out, gold, held = "" }

nonisolated public struct SealSpec: Equatable, Sendable {
    public var bija: String
    public var small: Bool
    /// lamp.js's vow seal (div.vow-seal); glyphs.js seal() is div.seal (the opening, the matter's stamp)
    /// (B lead request 4).
    public var vow: Bool
    /// clearing.js:67-69's seal act puts the seal in a bare holder, `h('div', {}, s)`: the item is the holder.
    public var held: Bool
    /// The seal is stamped (glyphs.js's `stamped`): the view's state only. The oracle never writes it, so it is not in
    /// the signature, and turning it on with `Stage.update` writes nothing.
    public var stamped: Bool
    public init(bija: String, small: Bool = false, vow: Bool = false, held: Bool = false, stamped: Bool = false) {
        self.bija = bija; self.small = small; self.vow = vow; self.held = held; self.stamped = stamped
    }
}

nonisolated public struct HexagramSpec: Equatable, Sendable {
    public var lines: [Int]
    public var moving: Int
    public var large: Bool
    public init(lines: [Int], moving: Int, large: Bool = false) { self.lines = lines; self.moving = moving; self.large = large }
}

nonisolated public struct PlanRow: Equatable, Sendable {
    /// "lot", "stars", "lamp", or "seal:" + the bija for the mark row (asking.js:267-269).
    public var icon: String
    public var text: String
    public init(icon: String, text: String) { self.icon = icon; self.text = text }
    /// The mark row's bija, the one picture that shows text.
    public var sealBija: String? { icon.hasPrefix("seal:") ? String(icon.dropFirst(5)) : nil }
}

nonisolated public struct RingSpec: Equatable, Sendable {
    public var natal: Int
    /// nil until the turn: reading.js turnSky puts the ring up with only her star, and lights tonight's after the
    /// turn (B lead request 2).
    public var tonight: Int?
    public var labels: [String]
    public init(natal: Int, tonight: Int?, labels: [String]) { self.natal = natal; self.tonight = tonight; self.labels = labels }
}

nonisolated public struct PlateSpec: Equatable, Sendable {
    public var guardian: GuardianKey
    public var eyes: [Point2]
    public var haze: Bool
    /// opening.js 51d7779: the card is `div.plate.unseen` until its light seeps out, `.appearing` while it does,
    /// `.awake` once it is there. Plates elsewhere are awake. (The haze and the eyes are the 10ea427 opening's.)
    public var shown: PlateShown
    public init(guardian: GuardianKey, eyes: [Point2], haze: Bool, shown: PlateShown = .awake) {
        self.guardian = guardian; self.eyes = eyes; self.haze = haze; self.shown = shown
    }
}

/// The plate's classes in opening.js inviteGuardian: unseen, then appearing (900 ms into the light), then awake.
nonisolated public enum PlateShown: String, Sendable { case unseen, appearing, awake }

/// home.js's card: her guardian, and how thick the dust lies on it tonight.
nonisolated public struct HomeCard: Equatable, Sendable {
    public var guardian: GuardianKey
    /// dust.js dustLevel: 0 none, 1 a few specks (they drift off on their own), 2 and up she clears with her finger.
    public var dust: Int
    public init(guardian: GuardianKey, dust: Int) { self.guardian = guardian; self.dust = dust }
}

/// home.js's lamp row: where the lamp stands tonight, never what it is for.
nonisolated public struct HomeLamp: Equatable, Sendable {
    /// Nights lit so far (1...7).
    public var night: Int
    /// A night has passed since it was last tended: the row is a button that tends it.
    public var due: Bool
    /// `span.meta`: HOME.returnVow, HOME.seventh, HOME.tend, or LAMP.meta(night).
    public var label: String
    /// `span.lamp-for` (HOME.lit) when not due.
    public var forLine: String?
    /// The small orb: `.out` when due (and not returning the vow), else `.flicker`.
    public var orb: OrbState
    public init(night: Int, due: Bool, label: String, forLine: String?, orb: OrbState) {
        self.night = night; self.due = due; self.label = label; self.forLine = forLine; self.orb = orb
    }
}

/// reading.js showReading's parts, one item each. `poem` (p.poem) and `bijaMark` (div.bija-mark) are their own items,
/// as on the web (S0 review B6).
nonisolated public enum ReadingPart: Equatable, Sendable {
    case date(String), lot(number: Int, name: String, gradeName: String, clause: String, lines: [Int], moving: Int), poem([String])
    case block(String), verdict([String]), loosen(String)
    case foretold(String), bijaMark(String), guardian(String), byChart(String), special(String)
    // reading.js:172-177 stages rd.when and rd.between as three items each: .meta(part.meta), .loosen(lines[0]), and
    // .special(lines[1]) when there is one (signature audit, 2026-12-10).

    var strings: [String] {
        switch self {
        case .date(let t), .block(let t), .loosen(let t), .foretold(let t), .byChart(let t), .special(let t), .bijaMark(let t),
             .guardian(let t):
            return [t]
        case .lot(let number, let name, let gradeName, let clause, _, _): return ["Lot \(number) · " + name, gradeName, clause]
        case .poem(let lines), .verdict(let lines): return lines
        }
    }

    var signature: String {
        func q(_ s: String) -> String { "\"" + s + "\"" }
        func list(_ xs: [String]) -> String { "[" + xs.joined(separator: " | ") + "]" }
        switch self {
        case .date(let t): return "div.meta " + q(t)
        // The web's composite lot line: the small lot, then its name, grade and clause (B lead request 5).
        case .lot(let number, let name, let gradeName, let clause, let lines, let moving):
            return "div.lotline [svg.hexagram [" + lines.map(String.init).joined(separator: " ") + "] moving=\(moving) | div ["
                + "div.meta " + q("Lot \(number) · " + name) + " | div.meta.red " + q(gradeName) + " | div.note " + q(clause) + "]]"
        case .poem(let lines): return "p.poem " + q(lines.joined(separator: " "))
        case .block(let t): return "h1.blockname " + q(t)
        case .verdict(let lines): return "p.verdict " + q(lines.joined(separator: " "))
        // reading.js writes the loosening as p.gives (B lead request 5).
        case .loosen(let t): return "p.gives " + q(t)
        case .foretold(let t): return "p.foretold " + q(t)
        case .bijaMark(let t): return "div.bija-mark " + q(t)
        case .guardian(let t): return "p.guardian " + q(t)
        // reading.js:184 builds the chart line as a div.meta (with a smaller inline style the oracle does not write).
        case .byChart(let t): return "div.meta " + q(t)
        case .special(let t): return "p.special " + q(t)
        }
    }
}

nonisolated public struct PaperSpec: Equatable, Sendable {
    public var lines: [String]
    public init(lines: [String]) { self.lines = lines }
}

/// help.js helpLines(el, {body}): a title, a word, the lines where she is, what to do in danger, and the page with every
/// country's lines. `danger` is CRISIS.danger with `call` (the "Call 911" row and CRISIS.emergencyName) when the country
/// has a number, CRISIS.dangerElsewhere and no `call` when it has none.
nonisolated public struct HelpBox: Equatable, Sendable {
    public var title: String
    public var body: String
    public var lines: [HelpLine]
    public var danger: String
    public var call: HelpLine?
    public var more: String
    public init(title: String, body: String, lines: [HelpLine], danger: String, call: HelpLine?, more: String) {
        self.title = title; self.body = body; self.lines = lines; self.danger = danger; self.call = call; self.more = more
    }
    /// help.js:15-23 for these lines and emergency numbers: CRISIS.danger and the call row (`Call 112 or 999`, dialling
    /// the first) when there is a number; CRISIS.dangerElsewhere and no call row when there is none. The crisis page
    /// passes CRISIS.body, the keeping sheet's help view KEEPING.helpBody (keeping.js:133-135).
    public static func lines(_ lines: [HelpLine], emergency sos: [String], body: String = CRISIS.body) -> HelpBox {
        HelpBox(title: CRISIS.title, body: body, lines: lines, danger: sos.isEmpty ? CRISIS.dangerElsewhere : CRISIS.danger,
                call: sos.first.map { HelpLine(what: "Call " + sos.joined(separator: " or "), service: CRISIS.emergencyName, href: "tel:" + $0) },
                more: CRISIS.everywhere)
    }
    /// The box for country `c`, as the web builds it from countryOf().
    public static func at(_ c: HelpCountry, body: String = CRISIS.body) -> HelpBox {
        lines(Where.lines(for: c), emergency: Where.emergency(for: c), body: body)
    }
    /// The elements in the web's order, each as the item it is on the crisis page.
    public var parts: [Content] {
        [.title(title), .para(body)] + lines.map(Content.helpLine) + [.para(danger)] + (call.map { [.helpLine($0)] } ?? [])
            + [.helpMore(more)]
    }
}

nonisolated public struct PackOffer: Equatable, Sendable {
    public var product: ProductID
    public var title: String
    public var line: String
    public var displayPrice: String?
    public init(product: ProductID, title: String, line: String, displayPrice: String?) {
        self.product = product; self.title = title; self.line = line; self.displayPrice = displayPrice
    }
}

nonisolated public struct NoticeSpec: Equatable, Sendable {
    public var provider: String
    public var version: String
    public var paragraphs: [String]
    public var ticks: [String]
    public init(provider: String, version: String, paragraphs: [String], ticks: [String]) {
        self.provider = provider; self.version = version; self.paragraphs = paragraphs; self.ticks = ticks
    }
}

/// Where a link goes. `href` is a help line's own link as the web writes it (tel:, sms: with its body, https:)
/// (S0 review A1).
nonisolated public enum LinkTarget: Equatable, Sendable {
    case privacy, terms, healthData, crisisPage, helpDirectory, refund, call(String), text(String), href(String)
}

nonisolated public struct LinkSpec: Equatable, Sendable {
    public var label: String
    public var target: LinkTarget
    public init(label: String, target: LinkTarget) { self.label = label; self.target = target }
}
