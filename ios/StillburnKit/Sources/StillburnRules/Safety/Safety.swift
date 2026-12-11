// The crisis check, on her told words, her rewording and the night's gift (A; architecture.md 3.5): safety.js line by
// line. Whole words only, on text lowercased, without apostrophes, punctuation turned to spaces. Words are compared
// exactly, unit for unit (never Swift's canonical equivalence): every list is ASCII (make-words checks it), so a word
// matches only if it is ASCII and equal. Proved by safety.json and StillburnParity.

import Foundation

public enum Safety {
    // js: safety.js#unLeet 2ed372a6
    /// 1 for i, 3 for e and so on, inside words that mix letters and digits ("su1c1dal"); plain numbers stay.
    static func unLeet(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        var word: [Unicode.Scalar] = []
        func flush() {
            let letters = word.contains { ("a"..."z").contains($0) || ("A"..."Z").contains($0) }
            let marks = word.contains { ("0"..."9").contains($0) || $0 == "@" || $0 == "$" }
            for u in word {
                if letters && marks, let r = LEET[Character(u)], let v = r.unicodeScalars.first { out.append(v) } else { out.append(u) }
            }
            word.removeAll(keepingCapacity: true)
        }
        for u in s.unicodeScalars {
            if JS.isSpace(u) { flush(); out.append(u) } else { word.append(u) }
        }
        flush()
        return String(out)
    }

    static let notLetterOrNumber: NSRegularExpression = {
        // Private use is never a letter or a number to JavaScriptCore; Apple's ICU calls 36 of its own (U+F882 ...) letters.
        let privateUse = "\\x{E000}-\\x{F8FF}\\x{F0000}-\\x{FFFFD}\\x{100000}-\\x{10FFFD}"
        do { return try NSRegularExpression(pattern: "[[^\\p{L}\\p{N}][\(privateUse)]]+") } catch { preconditionFailure("Safety: \(error)") }
    }()

    // js: safety.js#normalised 1e208267
    /// Lower-cased as JS does, apostrophes dropped, every run of what is not a letter or a number (by code point, the
    /// system ICU's Unicode, as JavaScriptCore reads \p{L}\p{N}; private use is neither) turned to one space, trimmed.
    public static func normalised(_ text: String) -> String {
        var s = JS.lower(text)
        s.unicodeScalars.removeAll { $0 == "\u{2019}" || $0 == "'" }
        s = notLetterOrNumber.stringByReplacingMatches(in: s, options: [], range: NSRange(location: 0, length: s.utf16.count),
                                                       withTemplate: " ")
        s = JS.trim(s)
        var out = String.UnicodeScalarView()
        var space = false
        for u in s.unicodeScalars {
            if JS.isSpace(u) { if !space { out.append(" ") }; space = true } else { out.append(u); space = false }
        }
        return String(out)
    }

    /// `/ \d+ kms(?= )/g`: distances ("I ran 10 kms").
    static let distances = JSRegex(" \\d+ kms(?= )", flags: "g")

    // js: safety.js#placesOf 4e130f80
    /// Each place `phrase` stands in `words`, whole words only: [from, to).
    static func placesOf(_ words: [Substring], _ phrase: String) -> [(Int, Int)] {
        let w = phrase.split(separator: " ", omittingEmptySubsequences: false)
        guard w.count <= words.count else { return [] }
        var out: [(Int, Int)] = []
        for i in 0...(words.count - w.count) where w.indices.allSatisfy({ same(words[i + $0], w[$0]) }) {
            out.append((i, i + w.count))
        }
        return out
    }

    // js: safety.js#flagsCrisis 3e581d1a
    public static func flagsCrisis(_ text: String) -> Bool {
        var cleaned = " " + normalised(unLeet(text)) + " "
        for h in HARMLESS { cleaned = replaceAll(cleaned, " \(h) ", with: " ") }
        // Distances: "I ran 10 kms".
        cleaned = distances.replacing(in: cleaned, with: " ")
        if PHRASES.contains(where: { includes(cleaned, " \($0) ") }) { return true }
        if DANGER.contains(where: { $0.test(cleaned) }) { return true }

        let words = JS.trim(cleaned)[...].split(separator: " ", omittingEmptySubsequences: false)
        func before(_ from: Int) -> ArraySlice<Substring> { words[max(0, from - 3)..<from] }
        func word(_ i: Int) -> Substring? { i < words.count ? words[i] : nil }
        for g in GUARDED {
            for (from, to) in placesOf(words, g.p) {
                let next = word(to)
                let ordinary = g.nextKey.map { ORDINARY_NEXT[$0] ?? [] } ?? g.next ?? []
                if let n = next, !n.isEmpty, isIn(n, ordinary) { continue }
                if let b = g.before, before(from).contains(where: { isIn($0, b) }) { continue }
                if let need = g.need, !before(from).contains(where: { isIn($0, need) }) { continue }
                return true
            }
        }
        for a in ABSENT {
            for (_, to) in placesOf(words, a) {
                if let n = word(to), !n.isEmpty, isIn(n, ABSENT_NEXT), !(word(to + 1).map { isIn($0, FOREVER) } ?? false) { continue }
                if ABSENT_WORSE.test(cleaned) { return true }
            }
        }
        for wish in WISHES {
            let last = String(wish.split(separator: " ", omittingEmptySubsequences: false).last ?? "")
            for (from, to) in placesOf(words, wish) {
                if !before(from).contains(where: { isIn($0, NEGATORS) }) { continue }
                if let n = word(to), !n.isEmpty, isIn(n, ORDINARY_NEXT[last] ?? []) { continue }
                return true
            }
        }
        return false
    }

    // MARK: - Exact comparison, as JS compares strings

    /// Unit for unit.
    static func same<A: StringProtocol, B: StringProtocol>(_ a: A, _ b: B) -> Bool { a.utf8.elementsEqual(b.utf8) }

    static func isASCII<S: StringProtocol>(_ s: S) -> Bool { s.utf8.allSatisfy { $0 < 0x80 } }

    /// Whether `w` is in a list of ASCII words, exactly.
    static func isIn<S: StringProtocol>(_ w: S, _ list: [String]) -> Bool { isASCII(w) && list.contains(String(w)) }
    static func isIn<S: StringProtocol>(_ w: S, _ set: Set<String>) -> Bool { isASCII(w) && set.contains(String(w)) }

    /// String.prototype.includes, unit for unit. The needle starts and ends with a space, so a byte match is a
    /// match of whole scalars.
    static func includes(_ hay: String, _ needle: String) -> Bool { find(Array(hay.utf8), Array(needle.utf8), from: 0) != nil }

    /// `s.split(needle).join(with)`: non-overlapping, left to right.
    static func replaceAll(_ s: String, _ needle: String, with: String) -> String {
        let h = Array(s.utf8), n = Array(needle.utf8), r = Array(with.utf8)
        var out: [UInt8] = []
        var at = 0
        while let i = find(h, n, from: at) {
            out += h[at..<i]; out += r; at = i + n.count
        }
        if at == 0 { return s }
        out += h[at...]
        return String(decoding: out, as: UTF8.self)
    }

    static func find(_ h: [UInt8], _ n: [UInt8], from: Int) -> Int? {
        guard !n.isEmpty, h.count >= n.count, from <= h.count - n.count else { return n.isEmpty ? from : nil }
        var i = from
        while i <= h.count - n.count {
            if h[i] == n[0] {
                var j = 1
                while j < n.count && h[i + j] == n[j] { j += 1 }
                if j == n.count { return i }
            }
            i += 1
        }
        return nil
    }
}
