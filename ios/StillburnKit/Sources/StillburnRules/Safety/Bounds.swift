// What the stars are not asked (A; architecture.md 3.5): bounds.js line by line. The patterns are generated
// (BoundsPatterns.generated.swift) as their JS sources and read by JSRegex. Proved by bounds.json and StillburnParity.

import Foundation

public enum Bounds {
    // js: bounds.js#hits ab491f5f
    static func hits(_ rule: Rule, _ part: String, _ whole: String) -> Bool {
        if !rule.re.test(part) { return false }
        if let u = rule.unless, u.test(part) { return false }
        if let u = rule.unlessText, u.test(whole) { return false }
        return true
    }

    // js: bounds.js#declineOf c8c3f694
    /// The first kind, in DECLINES order, with a rule that hits the whole text or one of its sentences.
    public static func declineOf(_ text: String) -> DeclineKind? {
        let t = Safety.normalised(text)
        if t.isEmpty { return nil }
        var parts = [t]
        for piece in sentences(text) {
            let s = Safety.normalised(piece)
            if !s.isEmpty && !Safety.same(s, t) { parts.append(s) }
        }
        for (k, rules) in RULES where rules.contains(where: { rule in parts.contains { hits(rule, $0, t) } }) { return k }
        return nil
    }

    /// `String(text).split(/[.?!;\n]+/)`.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var cur = String.UnicodeScalarView()
        var inSep = false
        for u in text.unicodeScalars {
            if u == "." || u == "?" || u == "!" || u == ";" || u == "\n" {
                if !inSep { out.append(String(cur)); cur = String.UnicodeScalarView(); inSep = true }
            } else {
                cur.append(u); inSep = false
            }
        }
        out.append(String(cur))
        return out
    }
}
