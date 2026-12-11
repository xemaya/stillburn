// What no staged string may contain (B; architecture.md 5.5 item 4): Han, kana and CJK punctuation; Devanagari outside
// seal and guardian content; tone-marked pinyin vowels; an unfilled provider name; a zodiac animal word outside the
// user's allowlist of set phrases (Q-zodiac-idioms). Each problem starts with its kind (`han:`, `devanagari:`,
// `pinyin:`, `provider:`, `zodiac:`), so Invariants can tell NoHanAnywhere from NoZodiac.

import Foundation

public enum StringChecks {
    /// The contexts where Sanskrit may be staged: a seal, and the guardian's own content (its name, the bija mark, the
    /// mark), as Content.allowsDevanagari says. IAST's long vowels (ā ī ū ē ō) go with them.
    public static let sanskritContexts: Set<String> = ["seal", "guardian"]

    /// The set phrases that may name an animal (5.5; the allowlist is the user's).
    public static let zodiacPhrases = [
        "Two Tigers, One Bowl", "Two tigers, one bowl", "the other tiger", "The Tiger's Tail", "You step on the tiger's tail",
        "The Ram at the Fence", "A ram at the fence",
    ]

    /// The twelve animals and their kin, singular and plural, as whole words in any letter case.
    public static let zodiacWords: Set<String> = [
        "rat", "rats", "ox", "oxen", "tiger", "tigers", "rabbit", "rabbits", "hare", "hares", "dragon", "dragons",
        "snake", "snakes", "horse", "horses", "goat", "goats", "sheep", "ram", "rams", "monkey", "monkeys", "rooster",
        "roosters", "dog", "dogs", "pig", "pigs", "boar", "boars",
    ]

    public static func problems(in s: String, context: String) -> [String] {
        let text = s.precomposedStringWithCanonicalMapping
        let sanskrit = sanskritContexts.contains(context)
        let at = "in \(context) \"\(s)\""
        var out: [String] = []
        if let c = text.unicodeScalars.first(where: isCJK) { out.append("han: U+\(hex(c)) \(at)") }
        if !sanskrit, let c = text.unicodeScalars.first(where: isDevanagari) { out.append("devanagari: U+\(hex(c)) \(at)") }
        if let c = text.unicodeScalars.first(where: { isToneMarked($0, sanskrit: sanskrit) }) {
            out.append("pinyin: \(Character(c)) \(at)")
        }
        if text.contains("[LLM_PROVIDER_NAME]") { out.append("provider: unfilled \(at)") }
        for w in animals(in: text) { out.append("zodiac: \"\(w)\" \(at)") }
        return out
    }

    // MARK: Scripts

    /// Han, kana, bopomofo and CJK punctuation: the ranges of 5.5, with kana (3040–30FF, 31F0–31FF) and bopomofo, which
    /// 5.5 names in words.
    static func isCJK(_ c: Unicode.Scalar) -> Bool {
        switch c.value {
        case 0x2E80...0x2FDF, 0x3000...0x303F, 0x3040...0x30FF, 0x3100...0x312F, 0x31A0...0x31BF, 0x31F0...0x31FF,
             0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFE30...0xFE4F, 0xFF00...0xFFEF, 0x20000...0x3FFFF:
            return true
        default:
            return false
        }
    }

    static func isDevanagari(_ c: Unicode.Scalar) -> Bool {
        switch c.value {
        case 0x0900...0x097F, 0xA8E0...0xA8FF, 0x1CD0...0x1CFF: return true
        default: return false
        }
    }

    /// The long vowels IAST shares with pinyin's first tone.
    static let iastLong: Set<Character> = ["ā", "ē", "ī", "ō", "ū", "Ā", "Ē", "Ī", "Ō", "Ū"]

    /// Pinyin's four tones on a, e, i, o, u and ü (precomposed; the text is NFC first).
    static let toneMarked: Set<Character> = [
        "ā", "á", "ǎ", "à", "ē", "é", "ě", "è", "ī", "í", "ǐ", "ì", "ō", "ó", "ǒ", "ò", "ū", "ú", "ǔ", "ù", "ǖ", "ǘ", "ǚ", "ǜ",
        "Ā", "Á", "Ǎ", "À", "Ē", "É", "Ě", "È", "Ī", "Í", "Ǐ", "Ì", "Ō", "Ó", "Ǒ", "Ò", "Ū", "Ú", "Ǔ", "Ù", "Ǖ", "Ǘ", "Ǚ", "Ǜ",
    ]

    static func isToneMarked(_ c: Unicode.Scalar, sanskrit: Bool) -> Bool {
        let ch = Character(c)
        guard toneMarked.contains(ch) else { return false }
        return !(sanskrit && iastLong.contains(ch))
    }

    // MARK: Animals

    /// The animal words of `text` outside the set phrases, in order.
    static func animals(in text: String) -> [String] {
        var rest = text
        for phrase in zodiacPhrases { rest = rest.replacingOccurrences(of: phrase, with: " ") }
        return rest.split(whereSeparator: { !$0.isLetter }).map(String.init).filter { zodiacWords.contains($0.lowercased()) }
    }

    static func hex(_ c: Unicode.Scalar) -> String { String(c.value, radix: 16, uppercase: true) }
}
