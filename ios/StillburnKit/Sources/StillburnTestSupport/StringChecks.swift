// What no staged string may contain (B; architecture.md 5.5): Han, kana and CJK punctuation; Devanagari outside
// seal and guardian content; tone-marked pinyin; an unfilled provider name; a zodiac animal word outside the user's
// allowlist of set phrases. S0 stub: the declaration only.

import Foundation

public enum StringChecks {
    public static func problems(in s: String, context: String) -> [String] { fatalError("stream B") }
}
