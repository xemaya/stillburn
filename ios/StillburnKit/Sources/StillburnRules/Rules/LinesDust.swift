// The pure parts of the main screen's modules (A; architecture.md 3.3): lines.js lineFor, tonight's line under the
// card, and dust.js dustLevel, how thick the dust lies after days away. home.js composes them; LINES is generated
// (Words/Lines.generated.swift). Each function carries its js marker; proved by lines.json and dust.json.

import Foundation

extension Compose {
    // js: lines.js#lineFor 314c167f
    /// The line for a guardian on a civil day, the same all day. Steps through the guardian's lines with a stride
    /// coprime to their count, so none repeats until all have come; the guardian's own line if it has none.
    public static func lineFor(_ guardian: GuardianKey, _ civil: DayKey) -> String {
        let list = LINES[guardian]
        if list.isEmpty { return GUARDIANS[guardian].own }
        // Math.floor(Date.UTC(y, m - 1, d) / 86400000): a DayKey is a day the web can name, so this is exact.
        let day = civil.epochDay
        let n = list.count
        var stride = 17
        while gcd(stride, n) != 1 { stride += 1 }
        // [...guardian].reduce((a, c) => a + c.charCodeAt(0), 0): the first UTF-16 unit of each code point.
        let seed = guardian.rawValue.unicodeScalars.reduce(0) { $0 + Int($1.utf16[0]) }
        return list[(((day * stride + seed) % n) + n) % n]
    }

    // js: lines.js#gcd deb87ffd
    private static func gcd(_ a: Int, _ b: Int) -> Int { b != 0 ? gcd(b, a % b) : a }

    // js: dust.js#dustLevel 3cbb682f
    /// How much dust, by whole days since she was last here: 0 none, 1 a few specks, 2 corners and base, 3 a layer.
    /// home.js passes daysBetween, whole days, so the web's NaN and fractions never reach it.
    public static func dustLevel(_ daysAway: Int) -> Int {
        if !(daysAway > 0) { return 0 }
        if daysAway <= 2 { return 1 }
        if daysAway <= 6 { return 2 }
        return 3
    }
}
