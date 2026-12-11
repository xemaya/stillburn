// The catalogue (D; architecture.md 6, map-look Appendix A): the web's reference views, staged natively from the
// web's own rendered DOM (CatalogDOM.swift). Each element becomes the Content a script would stage for it, in the
// region the web put it in, with the classes it had (`.on`, `.stamped`, `.small` ...), so the native frame can be laid
// beside the web's (pairs) and every element's box compared with the web's (layout-diff). Until B's walks reach these
// screens this is how every screen family is seen; once they do, Catalog can point at walk prompts instead.

import Foundation
import CoreGraphics
import StillburnRules
import StillburnFlow
import StillburnKit

// MARK: - The web's DOM

struct DOMNode: Decodable {
    let e: String
    let b: [Double]
    let t: String?
    let v: String?
    let p: String?
    let m: Int?
    let x: Int?
    let h: String?
    let o: Double?
    let opts: [String]?
    let k: [DOMNode]?

    var tag: String { String(e.split(separator: ".").first ?? "") }
    var classes: Set<String> { Set(e.split(separator: ".").dropFirst().map(String.init)) }
    func has(_ c: String) -> Bool { classes.contains(c) }
    var kids: [DOMNode] { k ?? [] }
    var own: String { t ?? "" }
    var box: CGRect { CGRect(x: b[0], y: b[1], width: b[2], height: b[3]) }
    /// The text of the element and everything in it, as textContent joins it.
    var text: String { own + kids.map(\.text).joined() }
    /// The texts of its children, one per child (spans, lines, paragraphs).
    var kidTexts: [String] { kids.map(\.text).filter { !$0.isEmpty } }

    func first(_ match: (DOMNode) -> Bool) -> DOMNode? {
        if match(self) { return self }
        for k in kids { if let f = k.first(match) { return f } }
        return nil
    }

    func all(_ match: (DOMNode) -> Bool) -> [DOMNode] {
        (match(self) ? [self] : []) + kids.flatMap { $0.all(match) }
    }
}

struct DOMView: Decodable {
    let name: String
    let W: Double
    let H: Double
    let T: Double
    let B: Double
    let screen: DOMNode?
    let sheet: DOMNode?

    var metrics: Metrics { Metrics(width: W, height: H, top: T, bottom: B) }
    var size: String { name.hasPrefix("se-") ? "se" : "pro" }
    /// 49 to 52: the type, controls, lights and seals sheets.
    var specimen: Bool { ["49-type", "50-controls", "51-lights", "52-seals"].contains(name.replacingOccurrences(of: "se-", with: "")) }
}

enum CatalogData {
    static let views: [DOMView] = {
        do { return try JSONDecoder().decode([DOMView].self, from: Data(catalogDOM.utf8)) } catch {
            FileHandle.standardError.write(Data("StillburnSnapshots: CatalogDOM does not decode: \(error)\n".utf8))
            return []
        }
    }()
}

// MARK: - A catalogue view, staged

/// One native item laid against one web element.
struct Match {
    let item: Int
    let el: String
    let web: CGRect
    /// Compare the left edge too (not for elements whose web box is a full-width block around shorter text).
    let x: Bool
    /// Counts against the 2 pt limit (D's elements); E's placeholders and wrappers are reported, not judged.
    let key: Bool
    /// A part of the item (PartBoundsKey), when the web lays it out as an element of its own: the notice rest's ticks,
    /// links, row and foot.
    var part: String? = nil
}

struct Staged {
    let view: DOMView
    let stage: Stage
    let t: StageMS
    let matches: [Match]
    let drafts: Drafts
    /// Elements the translator does not know (reported in catalog-skipped.json).
    let skipped: [String]
}

final class CatalogBuilder {
    let view: DOMView
    private let driver = StageDriver()
    private var stage: Stage { driver.stage }
    private var matches: [Match] = []
    private var skipped: [String] = []
    private let drafts = Drafts()
    /// When the last hint went up, to render at the top of its breath.
    private var hintAt: StageMS?

    init(_ view: DOMView) { self.view = view }

    func build() async -> Staged {
        await driver.run { [self] in
            if let sec = view.screen {
                let (kind, tags) = Self.kind(sec)
                let s = try await screen(kind, tags)
                try await fill(sec.kids, screen: s, region: s.main)
            }
            if let sh = view.sheet, let inner = sh.kids.first(where: { $0.has("sheet-in") }) {
                let kind: Sheet = inner.has("mark-again") ? .mark : (inner.first { $0.has("helpbox") } != nil ? .help : .keeping)
                let s = stage.openSheet(kind)
                try await fill(inner.kids, screen: s, region: s.main)
            }
        }
        await driver.pass(7000)
        if let h = hintAt {
            let into = (driver.clock.now - h).truncatingRemainder(dividingBy: Tempo3400.period)
            await driver.pass(into == 0 ? 0 : Tempo3400.period - into)
        }
        return Staged(view: view, stage: stage, t: driver.clock.now, matches: matches, drafts: drafts, skipped: skipped)
    }

    private func screen(_ k: ScreenKind, _ tags: [ScreenTag]) async throws -> Screen {
        switch tags.count {
        case 0: return try await stage.screen(k)
        case 1: return try await stage.screen(k, tags[0])
        default: return try await stage.screen(k, tags[0], tags[1])
        }
    }

    static func kind(_ s: DOMNode) -> (ScreenKind, [ScreenTag]) {
        var tags: [ScreenTag] = []
        if s.has("reading") { tags.append(.reading) }
        if s.has("notice") { tags.append(.notice) }
        if s.has("help") { return (.help, tags) }
        if s.has("home") { return (.home, tags) }
        if s.has("night") { return (.night, tags) }
        if s.has("plate-screen") { return (.plate, tags) }
        if s.has("top") { return (.top, tags) }
        if s.has("scroll") { return (.scroll, tags) }
        return (.centred, tags)
    }

    // MARK: Elements -> content

    private func fill(_ nodes: [DOMNode], screen s: Screen, region r: Region) async throws {
        for n in nodes { try await element(n, screen: s, region: r) }
    }

    private func element(_ n: DOMNode, screen s: Screen, region r: Region) async throws {
        let reading = s.tags.contains(.reading)
        let sheet = stage.sheet?.screen === s
        switch n.tag {
        case "button" where n.has("btn"):
            // A button on its own in the column, one item as the scripts add it, even beside another (tell's give and
            // "Not tonight", the sheet's): the web lays each out by itself. Rows and stacks are `div.row` and `div.stack`.
            add(n, r, .buttons(ButtonGroup(buttons: [Self.button(n)])))
        case "button" where n.has("corner"):
            let it = stage.add(s.corner, .corner(n.own))
            match(it, n.e, n.box, x: true, key: true)
        case "div" where n.has("hint"):
            let it = stage.hint(r, n.own, delay: 0)
            hintAt = driver.clock.now
            match(it, n.e, n.box, x: false, key: true)
        case "div" where n.has("slot"):
            try await fill(n.kids, screen: s, region: s.slot)
        case "div" where n.has("below"):
            try await fill(n.kids, screen: s, region: s.below)
        case "div" where n.has("giftbox"):
            // lamp.js giveToLamp's box: one item, its field, note and row judged as parts.
            let input = n.kids.first { $0.tag == "input" }, note = n.kids.first { $0.has("note") }
            let row = n.kids.first { $0.has("row") }
            let field = FieldSpec(label: input?.p ?? "", placeholder: input?.p ?? "", maxLength: input?.m ?? 90, multiline: false,
                                  initial: input?.v ?? "", kind: .gift)
            let it = add(n, r, .giftBox(field, note: note?.text ?? "",
                                        buttons: ButtonGroup(buttons: row?.kids.filter { $0.tag == "button" }.map(Self.button) ?? [])))
            for (el, part) in [(input, "field"), (note, "note"), (row, "row")] {
                if let el { match(it, el.e, el.box, x: true, key: true, part: part) }
            }
        case "p" where n.has("voice") || (n.has("matter") && !n.kids.isEmpty):
            // `p.voice.small.line` is the main screen's line (home.js), drawn as its own style.
            let style: Voice = n.has("matter") ? .matter : n.has("dim") ? .dim : n.has("big") ? .big : n.has("quiet") ? .quiet
                : n.has("line") ? .line : n.has("small") ? .small : .voice
            let line = stage.say(r, n.kidTexts.isEmpty ? n.text : n.kidTexts.joined(separator: " "), style: style)
            match(line.item, n.e, n.box, x: true, key: true)
        case "p" where n.has("matter"):
            add(n, r, .matter(n.text))
        case "div" where n.has("meta") && reading && afterButton(n, in: s):
            add(n, r, .readingPart(.byChart(n.text)))
        case "div" where n.has("meta") && reading && s.items.isEmpty:
            add(n, r, .readingPart(.date(n.text)))
        case "div" where n.has("meta"):
            add(n, r, .meta(Self.held(n), red: n.has("red")))
        case "h2":
            add(n, r, .heading(n.text))
        case "div" where n.has("note"):
            add(n, r, .note(Self.held(n), plain: n.has("plain")))
        case "div" where n.has("anchor"):
            add(n, r, .anchor(n.text))
        case "h1" where n.has("blockname"):
            add(n, r, .readingPart(.block(n.text)))
        case "h1":
            add(n, r, .title(n.text))
        case "div" where n.has("date-big"):
            add(n, r, .bigDate(n.text))
        case "div" where n.has("rule"):
            add(n, r, .rule, x: true)
        case "div" where n.has("doors"):
            let doors = n.kids.enumerated().map { i, d in
                DoorButton(door: Door.allCases[min(i, Door.allCases.count - 1)], label: d.text, lit: d.has("lit"))
            }
            let it = add(n, r, .doors(doors))
            if n.has("chosen"), let open = n.kids.firstIndex(where: { $0.has("open") }) {
                try await pick(it, open, of: doors.count)
                stage.set(it, .chosen)
            }
        case "div" where n.has("cards"):
            add(n, r, .cards(n.kids.enumerated().map { i, c in Card(key: ShadowKey.allCases[i % ShadowKey.allCases.count].rawValue, label: c.text) }))
        case "div" where n.has("objects"):
            let it = add(n, r, .objects(WarmObject.allCases.map { ObjectChoice(object: $0, name: $0.rawValue) }))
            if n.has("has-lift") {
                stage.set(it, .hasLift)
                drafts.lifted[it.id] = n.kids.firstIndex { $0.has("lifted") } ?? 2
            }
        case "div" where n.has("datebox"):
            let selects = n.kids.filter { $0.tag == "select" }
            add(n, r, .dates(DateSpec(years: Array((1926...2008).reversed()), months: Self.months,
                                      labels: selects.map { $0.opts?.first ?? "" })))
        case "input", "textarea":
            // design-script's kinds by the web's class: `textarea.tell` (the telling box, and the line said her own
            // way), `input.code` (the gate), `input.gift` (a gift's line).
            let kind: FieldSpec.Kind = n.has("tell") ? .tell : n.has("code") ? .code : .gift
            add(n, r, .field(FieldSpec(label: n.p ?? "", placeholder: n.p ?? "", maxLength: n.m ?? 120, multiline: n.tag == "textarea",
                                       initial: n.v ?? "", kind: kind)))
        case "div" where n.has("row") || n.has("stack") || n.has("answers"):
            let stacked = n.has("stack") || n.has("answers")
            add(n, r, .buttons(ButtonGroup(buttons: n.kids.filter { $0.tag == "button" }.map(Self.button), stacked: stacked)))
        case "div" where n.has("packs"):
            let packs = n.kids.enumerated().map { i, p in
                PackOffer(product: i == 0 ? .one : .three, title: p.first { $0.has("pack-name") }?.text ?? "",
                          line: p.first { $0.has("note") }?.text ?? "", displayPrice: nil)
            }
            let it = add(n, r, .packs(packs))
            // The paywall's buy prompt, open as long as the packs are shown (never answered here).
            let stage = self.stage
            _ = stage.spawn { _ = try await stage.ask(.buy(packs: it.id)) }
        case "div" where n.has("notice-body"):
            add(n, r, .notice(NoticeSpec(provider: "", version: "", paragraphs: n.kidTexts, ticks: [])))
        case "div" where n.has("notice-rest"):
            // consent.js's rest: one item, its parts judged one by one.
            let links = n.kids.first { $0.has("links") }, row = n.kids.first { $0.has("row") }
            let foot = n.kids.first { $0.has("notice-foot") }
            let it = ticks(n, n.kids.filter { $0.has("tick") }, r, links: links?.kids.map(\.text) ?? [],
                           buttons: row?.kids.filter { $0.tag == "button" }.map(\.text) ?? [], foot: foot?.text ?? "")
            for (el, part) in [(links, "links"), (row, "row"), (foot, "foot")] {
                if let el { match(it, el.e, el.box, x: true, key: true, part: part) }
            }
        case "div" where !n.kids.isEmpty && n.kids.allSatisfy({ $0.has("tick") }):
            // The controls sheet's two ticks, off and on: the rest with its agreements alone.
            ticks(n, n.kids, r, links: [], buttons: [], foot: "")
        case "div" where n.has("helpbox"):
            // keeping.js's help view: one item, each of its parts judged where the web lays it.
            let it = add(n, r, .helpLines(Self.helpBox(n.kids)))
            for (i, k) in n.kids.enumerated() { match(it, k.e, k.box, x: true, key: true, part: "part\(i)") }
        case "div" where n.has("links"):
            add(n, r, .links(n.kids.map { LinkSpec(label: $0.text, target: Self.target($0.h)) }))
        case "p" where n.has("forget-status"):
            add(n, r, .status(n.text))
        case "p" where (sheet || s.kind == .help) && n.classes.isEmpty:
            add(n, r, .para(n.text))
        case "a" where s.kind == .help && n.has("more"):
            add(n, r, .helpMore(n.text))
        case "a" where s.kind == .help:
            add(n, r, .helpLine(Self.helpLine(n)))
        case "div" where n.has("plan"):
            add(n, r, .plan(n.kids.map { PlanRow(icon: Self.icon($0), text: $0.first { $0.tag == "p" }?.text ?? "") }))
        case "div" where n.has("lotline"):
            add(n, r, .readingPart(lot(n)))
        case "p" where n.has("poem"):
            add(n, r, .readingPart(.poem(Self.lines(n.own))))
        case "p" where n.has("verdict"):
            add(n, r, .readingPart(.verdict(n.kidTexts.isEmpty ? [n.text] : n.kidTexts)))
        case "p" where n.has("gives"):
            add(n, r, .readingPart(.loosen(n.text)))
        case "p" where n.has("special"):
            add(n, r, .readingPart(.special(n.text)))
        case "div" where n.has("bija-mark"):
            add(n, r, .readingPart(.bijaMark(n.text)))
        case "p" where n.has("guardian"):
            add(n, r, .readingPart(.guardian(n.text)))
        case "p" where n.has("foretold"):
            add(n, r, .readingPart(.foretold(n.text)))
        // E's content: staged for its footprint, so what lies around it lands where it does on the web.
        case "div" where n.has("orb-hit"):
            let orb = n.kids.first { $0.has("orb") }
            // A bare `div.orb` is held: opening.js's breath takes `idle` off at the press.
            let state: OrbState = orb.map { o in
                o.has("gold") ? .gold : o.has("flicker") ? .flicker : o.has("out") ? .out : o.has("idle") ? .idle : .held
            } ?? .idle
            // lamp.js returnVow appends div.vow-seal > seal(bija, small) into the orb-hit: the orb's inside.
            let vowSeal = n.kids.first { $0.has("vow-seal") }.flatMap { v in v.first { $0.has("seal") } }.map { seal in
                SealSpec(bija: seal.text, small: seal.has("small"), vow: true, stamped: seal.has("stamped"))
            }
            let it = add(n, r, .orb(state, vowSeal: vowSeal), key: false)
            if orb?.has("away") == true { stage.set(it, .away) }
        case "div" where n.has("nights"):
            let it = add(n, r, .nights(lit: n.kids.filter { $0.has("lit") }.count), key: false)
            if n.has("gold") { stage.set(it, .gold) }
        case "div" where n.has("seal") || n.has("vow-seal") || (n.classes.isEmpty && n.b[2] == 134 && n.b[3] == 134):
            // clearing.js's seal act holds the seal in a bare div (`held`): the item is the holder.
            let seal = n.has("seal") ? n : n.first { $0.has("seal") } ?? n
            let it = add(n, r, .seal(SealSpec(bija: n.text, small: seal.has("small"), vow: n.has("vow-seal"), held: n.classes.isEmpty,
                                              stamped: seal.has("stamped"))), key: false)
            if seal.has("stamped") { stage.set(it, .stamped) }
        // home.js, the main screen (51d7779): the card and its name, tonight's words (the screen's slot, as the flow
        // keeps them), the lamp row and the way in. The card is drawn for its footprint, as the plate is.
        case "div" where n.has("home-card"):
            add(n, r, .homeCard(HomeCard(guardian: .akasagarbha, dust: 0)), key: false)
        case "div" where n.has("card-name"):
            add(n, r, .cardName(n.text))
        case "div" where n.has("home-words"):
            try await fill(n.kids, screen: s, region: s.slot)
        case _ where n.has("lamp-row"):
            // span.lamp-orb > div.orb, then span.lamp-text > span.meta (LAMP.meta "Night 1 of 7", or what is due) and,
            // when not due, span.lamp-for.
            let label = n.first { $0.tag == "span" && $0.has("meta") }?.text ?? ""
            let night = Int(label.split(separator: " ").dropFirst().first ?? "") ?? 0
            let orb: OrbState = n.first { $0.has("orb") }?.has("out") == true ? .out : .flicker
            add(n, r, .homeLamp(HomeLamp(night: night, due: n.has("due"), label: label, forLine: n.first { $0.has("lamp-for") }?.text,
                                         orb: orb)))
        case "button" where n.has("ask"):
            add(n, r, .ask(n.text))
        case "div" where n.has("plate"):
            // opening.js inviteGuardian's card: `.unseen` until `.appearing`, then `.awake`, then `.small` under the name.
            let it = add(n, r, .plate(PlateSpec(guardian: .akasagarbha)), key: false)
            for f in [Flag.small, .awake, .appearing] where n.has(f.rawValue) { stage.set(it, f) }
        case "div" where n.has("ring-wrap"):
            // The mansions' names in index order; her star is `text.natal`, tonight's `text.tonight` (none before the turn).
            let names = n.all { $0.tag == "text" }
            let natal = names.firstIndex { $0.has("natal") } ?? 0
            let tonight = names.firstIndex { $0.has("tonight") }
            add(n, r, .ring(RingSpec(natal: natal, tonight: tonight, labels: names.map(\.text))), key: false)
            // The big lot in the ring's centre (`.ring-center > .hex`): its lines bottom first, as the DOM lists them.
            // Where it sits is D's (StageBody's onRing); what it looks like is E's.
            if let hex = n.first({ $0.has("hex") }) {
                let lines = hex.kids.filter { $0.has("ln") }
                let moving = (lines.firstIndex { $0.has("moving") } ?? 0) + 1
                add(hex, r, .hexagram(HexagramSpec(lines: lines.map { $0.has("whole") ? 1 : 0 }, moving: moving, large: true)))
            }
        case "div" where n.has("paperline"):
            add(n, r, .paper(PaperSpec(lines: [n.text])), key: false)
        case "canvas" where n.has("knot"):
            add(n, r, .knot, key: false)
        case "div" where n.has("gather"):
            add(n, r, .lights(count: 5), key: false)
        case "canvas" where n.has("mark"):
            let mark = MarkGlyph(bija: "", lines: [1, 0, 1, 1, 0, 1], moving: 1, natal: 0, label: "", day: nil, stamp: "")
            add(n, r, .mark(mark, traced: n.has("lit")), key: false)
        case "div" where n.has("giftwords") || n.has("giftline"):
            // lamp.js's div.giftline each in div.giftwords; the vow night's are div.giftwords.fade > div.giftline.dim.
            let vow = n.has("fade") || n.has("dim") || n.kids.contains { $0.has("dim") }
            add(n, r, .giftWords(lines: n.kidTexts.isEmpty ? [n.text] : n.kidTexts, vow: vow), key: false)
        case "div" where n.kids.count == 2 && n.kids[1].has("deva"):
            add(n, r, .guardianName(name: n.kids[0].text, deva: n.kids[1].text))
        case "div" where n.kids.count == 2 && n.kids[0].has("meta") && (n.kids[1].has("meta") || n.kids[1].has("note")):
            add(n, r, .caption(n.kids[0].text, n.kids[1].text, note: n.kids[1].has("note")))
        case _ where n.b[2] == 0 && n.b[3] == 0 && n.text.isEmpty && n.kids.isEmpty:
            break   // an empty, sizeless element (the reading's closing div)
        case "div" where view.specimen && !n.kids.isEmpty:
            try await fill(n.kids, screen: s, region: r)   // a specimen sheet's own grouping: its pieces, stacked
        default:
            skipped.append(n.e)
        }
    }

    /// The press a script's `choose` waits for, answered at once: the item records it as `picked` (`door.open`).
    private func pick(_ it: Item, _ index: Int, of count: Int) async throws {
        let stage = self.stage
        stage.onPrompt = { p in Task { @MainActor in stage.answer(p.id, .index(index)) } }
        defer { stage.onPrompt = nil }
        _ = try await stage.choose((0..<count).map { (ButtonRef(item: it.id, index: $0), $0) })
    }

    @discardableResult private func add(_ n: DOMNode, _ r: Region, _ c: Content, x: Bool = true, key: Bool = true) -> Item {
        let it = stage.add(r, c, fades: n.has("fade"))
        on(it, n)
        match(it, n.e, n.box, x: x, key: key)
        return it
    }

    /// The web's `.fade` without `.on` is not shown yet (04-take's "Take it"); everything else is. The reading's parts
    /// rise in from `.on` whatever their class.
    private func on(_ it: Item, _ n: DOMNode) {
        if !n.has("fade") || n.has("on") || stage.screens.last?.tags.contains(.reading) == true { stage.set(it, .on) }
    }

    private func match(_ it: Item, _ el: String, _ box: CGRect, x: Bool, key: Bool, part: String? = nil) {
        // The specimen sheets (49 to 52) are the gallery's own pages, spaced as it spaces them: drawn, not judged.
        matches.append(Match(item: it.id, el: el, web: box, x: x, key: key && !view.specimen, part: part))
    }

    /// The notice's rest (`.notice-rest`), or the controls sheet's ticks alone: one item, each tick judged as a part, and
    /// the lit ones (`.tick.on`) on in the drafts.
    @discardableResult private func ticks(_ n: DOMNode, _ ticks: [DOMNode], _ r: Region, links: [String], buttons: [String],
                                          foot: String) -> Item {
        let it = add(n, r, .noticeRest(ticks: ticks.map { $0.kids.last?.text ?? "" }, links: links, buttons: buttons, foot: foot))
        let lit = Set(ticks.indices.filter { ticks[$0].has("on") })
        if !lit.isEmpty { drafts.ticks[it.id] = lit }
        for (i, t) in ticks.enumerated() { match(it, t.e, t.box, x: true, key: true, part: "tick\(i)") }
        return it
    }

    private func afterButton(_ n: DOMNode, in s: Screen) -> Bool {
        s.items.contains { if case .buttons = $0.content { return true } else { return false } }
    }

    /// help.js helpLines, from the web's elements in its order: the title, the word, the country's lines, the danger
    /// line, the emergency line when there is a number, and the page link.
    static func helpBox(_ kids: [DOMNode]) -> HelpBox {
        let paras = kids.indices.filter { kids[$0].tag == "p" }
        let danger = paras.count > 1 ? paras[1] : kids.count
        let rows = kids.enumerated().filter { $0.element.tag == "a" && !$0.element.has("more") }
        return HelpBox(title: kids.first { $0.tag == "h1" }?.text ?? "", body: paras.first.map { kids[$0].text } ?? "",
                       lines: rows.filter { $0.offset < danger }.map { helpLine($0.element) },
                       danger: paras.count > 1 ? kids[danger].text : "",
                       call: rows.first { $0.offset > danger }.map { helpLine($0.element) },
                       more: kids.first { $0.has("more") }?.text ?? "")
    }

    /// `a [what | span who]` with its href.
    static func helpLine(_ n: DOMNode) -> HelpLine {
        HelpLine(what: n.own, service: n.kids.last?.text ?? "", href: n.h ?? "")
    }

    private func lot(_ n: DOMNode) -> ReadingPart {
        let hex = n.first { $0.has("hex") }
        let rows = hex?.kids ?? []
        let lines = rows.map { $0.has("whole") ? 1 : 0 }
        let moving = (rows.firstIndex { $0.has("moving") }).map { $0 + 1 } ?? 0
        let block = n.kids.last?.kids ?? []
        let head = block.first?.text ?? ""
        let parts = head.components(separatedBy: " · ")
        let number = Int(parts.first?.replacingOccurrences(of: "Lot ", with: "") ?? "") ?? 0
        return .lot(number: number, name: parts.dropFirst().joined(separator: " · "), gradeName: block.count > 1 ? block[1].text : "",
                    clause: block.count > 2 ? block[2].text : "", lines: lines, moving: moving)
    }

    /// A line the web holds open with a no-break space until it has words (the gate's message, the take screen's
    /// label: opening.js `h('div.note', {}, '\u00a0')`). The DOM dump trimmed it; a box with width and no text had it.
    static func held(_ n: DOMNode) -> String {
        n.text.isEmpty && n.b[2] > 0 ? "\u{00A0}" : n.text
    }

    /// The main screen's `button.mark-again` opens the mark, as home.js's does: the card gives up room for it
    /// (HomeLook.more finds it by that).
    static func button(_ b: DOMNode) -> ButtonSpec {
        ButtonSpec(label: b.text, quiet: b.has("quiet"), disabled: b.x == 1, left: b.has("left"), danger: b.has("danger"),
                   opens: b.has("mark-again") ? .mark : nil)
    }

    static func target(_ h: String?) -> LinkTarget {
        switch h ?? "" {
        case "privacy": return .privacy
        case "terms": return .terms
        case "healthData": return .healthData
        case "crisisPage": return .crisisPage
        case let s where s.hasPrefix("tel:") || s.hasPrefix("sms:"): return .href(s)    // as written, as HelpView opens a row
        default: return .helpDirectory
        }
    }

    /// The plan row's picture, by what the web drew in it (ReadingView's PlanRow.icon convention).
    static func icon(_ row: DOMNode) -> String {
        if row.first({ $0.has("hex") }) != nil { return "lot" }
        if let seal = row.first({ $0.has("seal") }) { return "seal:" + (seal.first { $0.has("bija") }?.text ?? "") }
        if row.first({ $0.tag == "circle" }) != nil { return "stars" }
        return "lamp"
    }

    /// The poem's lines: its text nodes run together where the web breaks the line.
    static func lines(_ s: String) -> [String] {
        let ns = s as NSString
        let re = try? NSRegularExpression(pattern: "(?<=[.!?,;])(?=[A-Z])")
        var out: [String] = []
        var start = 0
        for m in re?.matches(in: s, range: NSRange(location: 0, length: ns.length)) ?? [] {
            out.append(ns.substring(with: NSRange(location: start, length: m.range.location - start)))
            start = m.range.location
        }
        out.append(ns.substring(from: start))
        return out.filter { !$0.isEmpty }
    }

    static let months: [String] = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.monthSymbols
    }()
}

/// The hint's breath (HintView): a frame at a whole number of breaths after it went up shows it at full strength.
enum Tempo3400 {
    static let period: StageMS = 3400
}
