// The privacy and shape invariants every walk must keep (B; architecture.md 5.5 items 2 and 3, G4). Each check takes
// plain inputs (requests, the phone, what was staged, the transcript), so PrivacyTests can hand it a leak on purpose;
// `check` runs them all over a walk's result, each problem prefixed with its invariant's name. StepAlwaysAnswerable
// needs the stage at each answer, which a result does not keep: the runner's checkpoint calls `answerable` instead.

import Foundation
import StillburnFlow
import StillburnRules
import StillburnWire

public enum Invariants {
    public static func check(_ r: WalkResult, walk: Walk) -> [String] {
        let tape = walk.oracle == "web" ? try? Tape.load(walk.id) : nil
        let lines = r.transcript.render().split(separator: "\n").map(String.init)
        let s = walk.sentinels
        return wordsOnlyWithConsent(r.requests, told: s?.told, consented: walk.server.seed == "consented")
            + giftNeverLeaves(s?.gift, requests: r.requests, phone: r.phone, tape: tape)
            + birthDateNeverLeaves(births(of: walk), requests: r.requests)
            + textNeverStored(phone: r.phone, words: [s?.told, s?.theirBirth].compactMap { $0 } + probeAnswers(r.requests),
                              dates: births(of: walk).filter { $0 != r.phone.chart?.birth?.description })
            + priceOnlyInShop(staged: r.staged, transcript: lines)
            + noHanAnywhere(r.staged)
            + noZodiac(r.staged)
            + oneLitLampOnServer(r.requests, tape: tape)
            + eventProps(r.requests)
    }

    // MARK: WordsOnlyWithConsent

    /// No restate, and no request carrying her words, before she agreed to the model (a 2xx `/api/consent` with
    /// `"ai":true`). Zero model calls without consent. `consented`: the server's seed already holds her yes.
    public static func wordsOnlyWithConsent(_ requests: [RequestLog.Entry], told: String?, consented: Bool = false) -> [String] {
        var agreed = consented
        var out: [String] = []
        for e in requests {
            if e.method == "POST", e.path == "/api/consent", ok(e.status), let b = e.body {
                agreed = b.contains("\"ai\":true")
                continue
            }
            guard !agreed else { continue }
            if e.method == "POST" && e.path == "/api/restate" {
                out.append("WordsOnlyWithConsent: \(e.method) \(e.path) without consent")
            } else if let told, let b = e.body, b.contains(told) {
                out.append("WordsOnlyWithConsent: her words in \(e.method) \(e.path) without consent")
            }
        }
        return out
    }

    // MARK: GiftNeverLeaves

    /// The gift sentinel in no request, event, PhoneState or tape.
    public static func giftNeverLeaves(_ gift: String?, requests: [RequestLog.Entry], phone: PhoneState, tape: Tape?) -> [String] {
        guard let gift, !gift.isEmpty else { return [] }
        var out = requests.filter { $0.body?.contains(gift) == true }.map { "GiftNeverLeaves: in \($0.method) \($0.path)" }
        if encoded(phone).contains(gift) { out.append("GiftNeverLeaves: on the phone") }
        if let tape, tape.calls.contains(where: { ($0.body ?? "").contains(gift) }) { out.append("GiftNeverLeaves: in the tape") }
        return out
    }

    // MARK: BirthDateNeverLeaves

    /// Every birth date a walk gives (its `dates` answers, and the chart of a seeded phone), as yyyy-MM-dd.
    public static func births(of walk: Walk) -> [String] {
        var out: [String] = []
        if case .state(let p) = walk.phone, let b = p.chart?.birth { out.append(b.description) }
        for l in walk.launches {
            for a in l.answers { if case .dates(let d) = a, !out.contains(d.description) { out.append(d.description) } }
        }
        return out
    }

    /// No birth date in any form (`1994-03-02`, `March 2`, the year as a token) in a request body, and the profile is
    /// exactly `{guardian, mansion}`.
    public static func birthDateNeverLeaves(_ dates: [String], requests: [RequestLog.Entry]) -> [String] {
        var out: [String] = []
        for e in requests {
            if e.method == "POST" && e.path == "/api/profile" {
                let keys = (e.body.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) } as? [String: Any])?.keys.sorted()
                if keys != ["guardian", "mansion"] { out.append("BirthDateNeverLeaves: the profile is \(e.body ?? "empty")") }
            }
            guard let body = e.body.map(withoutIds) else { continue }
            for d in dates {
                for form in forms(of: d) where contains(body, token: form) {
                    out.append("BirthDateNeverLeaves: \"\(form)\" in \(e.method) \(e.path)")
                }
            }
        }
        return out
    }

    static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
                         "November", "December"]

    /// yyyy-MM-dd, "March 2", and the year alone.
    static func forms(of day: String) -> [String] {
        let p = day.split(separator: "-")
        guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m) else { return [day] }
        return [day, "\(months[m - 1]) \(d)", String(p[0])]
    }

    /// `form` in `text` with no letter or digit right before or after it.
    static func contains(_ text: String, token form: String) -> Bool {
        var from = text.startIndex
        while let r = text.range(of: form, range: from..<text.endIndex) {
            let before = r.lowerBound == text.startIndex ? nil : text[text.index(before: r.lowerBound)]
            let after = r.upperBound == text.endIndex ? nil : text[r.upperBound]
            if !(before?.isLetter == true || before?.isNumber == true) && !(after?.isLetter == true || after?.isNumber == true) {
                return true
            }
            from = r.upperBound
        }
        return false
    }

    /// Ids written as `<id>`, so a UUID's group never reads as a year.
    static func withoutIds(_ s: String) -> String {
        s.replacingOccurrences(of: "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", with: "<id>",
                               options: .regularExpression)
    }

    // MARK: TextNeverStored

    /// The answers she gave the model's question (`probe.answer` of each restate), which the phone never keeps.
    public static func probeAnswers(_ requests: [RequestLog.Entry]) -> [String] {
        requests.filter { $0.method == "POST" && $0.path == "/api/restate" }.compactMap { e in
            let o = e.body.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) } as? [String: Any]
            let a = (o?["probe"] as? [String: Any])?["answer"] as? String
            return a.flatMap { $0.count >= 3 ? $0 : nil }
        }
    }

    /// Her told words, her answer to the model's question and their birthday on no phone. The sealed line is stored, as
    /// on the web; so is her own birth date, in the chart. `dates`: the dates she gave that are not the chart's.
    public static func textNeverStored(phone: PhoneState, words: [String], dates: [String]) -> [String] {
        let kept = encoded(phone)
        return words.filter { !$0.isEmpty && kept.contains($0) }.map { "TextNeverStored: \"\($0)\" on the phone" }
            + dates.filter { kept.contains($0) }.map { "TextNeverStored: the date \($0) on the phone" }
    }

    // MARK: PriceOnlyInShop

    /// Prices only in packs, and packs only on the paywall or the shop (a screen under "The next lamp").
    public static func priceOnlyInShop(staged: [Content], transcript: [String]) -> [String] {
        var out: [String] = []
        for c in staged {
            if case .packs = c { continue }
            for s in c.strings where hasPrice(s) { out.append("PriceOnlyInShop: a price in \"\(s)\"") }
        }
        let allowed: Set<String> = ["div.meta \"\(PAYWALL.meta)\"", "div.meta \"\(VOW.shopMeta)\""]
        var screenMeta: String?
        for line in transcript {
            let text = body(of: line)
            if text.hasPrefix("screen ") || text.hasPrefix("sheet open ") { screenMeta = nil; continue }
            guard text.hasPrefix("+ ") else { continue }
            let item = String(text.dropFirst(2))
            if screenMeta == nil, item.hasPrefix("div.meta") { screenMeta = item }
            if item.hasPrefix("div.packs"), !allowed.contains(screenMeta ?? "") {
                out.append("PriceOnlyInShop: packs under \(screenMeta ?? "no meta")")
            }
        }
        return out
    }

    /// A currency sign beside a digit ("$4.99", "4,99 €", "¥600").
    static func hasPrice(_ s: String) -> Bool {
        let chars = Array(s)
        for (i, ch) in chars.enumerated() where ch.unicodeScalars.contains(where: { $0.properties.generalCategory == .currencySymbol }) {
            let near = chars[max(0, i - 2)..<min(chars.count, i + 3)]
            if near.contains(where: \.isNumber) { return true }
        }
        return false
    }

    /// A transcript line without its time.
    static func body(of line: String) -> String {
        String(line.drop { $0 == " " }.drop { $0.isNumber }.drop { $0 == " " })
    }

    // MARK: NoHanAnywhere, NoZodiac

    public static func noHanAnywhere(_ staged: [Content]) -> [String] {
        stringProblems(staged).filter { !$0.hasPrefix("zodiac:") }.map { "NoHanAnywhere: " + $0 }
    }

    public static func noZodiac(_ staged: [Content]) -> [String] {
        stringProblems(staged).filter { $0.hasPrefix("zodiac:") }.map { "NoZodiac: " + $0 }
    }

    static func stringProblems(_ staged: [Content]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for c in staged {
            // The signature's head (`p.voice`, `div.meta`) names a context that is not Sanskrit's.
            let context = c.allowsDevanagari ? "guardian" : String(c.signature.prefix { $0 != " " })
            for s in c.strings {
                for p in StringChecks.problems(in: s, context: context) where seen.insert(p).inserted { out.append(p) }
            }
        }
        return out
    }

    // MARK: OneLitLampOnServer

    /// Never two lit lamps for one account: counted from the requests (a lamp lit, closed, the account deleted), and for a
    /// web walk from every account the tape's server answered with.
    public static func oneLitLampOnServer(_ requests: [RequestLog.Entry], tape: Tape?) -> [String] {
        var lit = 0
        var out: [String] = []
        for e in requests where e.method == "POST" && ok(e.status) {
            switch e.path {
            case "/api/lamp": lit += 1
            case "/api/lamp/close": lit = max(0, lit - 1)
            case "/api/account/delete": lit = 0
            default: continue
            }
            if lit > 1 { out.append("OneLitLampOnServer: \(lit) lamps lit after \(e.method) \(e.path)") }
        }
        for c in tape?.calls ?? [] where c.method == "GET" && c.path == "/api/me" {
            guard case .object(let me)? = c.response, case .array(let lamps)? = me["lamps"] else { continue }
            let n = lamps.filter { if case .object(let l) = $0, case .string("lit")? = l["status"] { return true } else { return false } }.count
            if n > 1 { out.append("OneLitLampOnServer: the tape's /api/me holds \(n) lit lamps") }
        }
        return out
    }

    // MARK: Event props (5.5 item 3)

    /// Every event's props: strings of `^[a-z0-9_-]{1,24}$`, finite numbers or booleans.
    public static func eventProps(_ requests: [RequestLog.Entry]) -> [String] {
        var out: [String] = []
        for e in requests where e.method == "POST" && e.path == "/api/event" {
            guard let o = e.body.flatMap({ try? JSONSerialization.jsonObject(with: Data($0.utf8)) }) as? [String: Any],
                  let name = o["name"] as? String else {
                out.append("EventProps: no name in \(e.body ?? "an empty body")")
                continue
            }
            for (k, v) in (o["props"] as? [String: Any]) ?? [:] where !allowedProp(v) {
                out.append("EventProps: \(name).\(k) = \(v)")
            }
        }
        return out
    }

    static func allowedProp(_ v: Any) -> Bool {
        if let n = v as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return true }
            return n.doubleValue.isFinite
        }
        if let s = v as? String { return s.range(of: "^[a-z0-9_-]{1,24}$", options: .regularExpression) != nil }
        return false
    }

    // MARK: StepAlwaysAnswerable

    /// Every prompt's item on the current screen (or the open sheet), not faded, shown, and with a button to press: nil,
    /// or what is wrong. Called from the runner's checkpoint, just before each answer.
    public static func answerable(_ p: Prompt, on stage: Stage) -> String? {
        guard let id = p.ask.item else { return nil }
        let what = "StepAlwaysAnswerable: \(p.ask.kind) #\(id)"
        guard let item = stage.item(id) else { return what + " is not on the stage" }
        let current = stage.sheet?.screen.id ?? stage.screens.last?.id
        guard item.region.screen == current else { return what + " is not on the current screen" }
        let now = stage.clock.now
        if let f = item.fade, f.at <= now { return what + " has faded" }
        if item.fades, (item.flags[.on].map { $0 > now } ?? true) { return what + " is not shown yet" }
        switch p.ask {
        case .choose(_, let labels):
            if labels.indices.allSatisfy({ item.hidden.contains($0) }) { return what + ": every button is hidden" }
        case .clicked(_, let label):
            if let i = (0..<8).first(where: { item.content.buttonLabel($0) == label }), item.hidden.contains(i) {
                return what + ": \(label) is hidden"
            }
        default:
            break
        }
        return nil
    }

    // MARK: Helpers

    static func ok(_ status: Int) -> Bool { (200..<300).contains(status) }

    static func encoded(_ phone: PhoneState) -> String {
        String(decoding: (try? JSONEncoder().encode(phone)) ?? Data(), as: UTF8.self)
    }
}
