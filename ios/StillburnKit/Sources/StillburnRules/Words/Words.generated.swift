// S0 PLACEHOLDER for ios/tools/make-words.mjs (stream A), which replaces this whole file with every copy.js export
// as typed Swift (architecture.md 3.4). Hand-written by S0 from web/js/copy.js on 2026-12-10: only what 3.4
// declares, with ASK, AI_NOTICE.version, AI_NOTICE.unset and BREATH copied as they are on the web.

import Foundation

public enum ASK {
    public static let bring = "Bring me what weighs on you."
    public static let hit = "I thought so."
    public static let miss = "Not that one, then. That one can wait. This one first."
    public static let shadow = "There's a shadow on it. Which one?"
    public static let tell = "Tell me. However it comes out."
    public static let tellNote = "An AI model reads this, not a person. No names needed, and Stillburn keeps none of it."
    public static let tellNoteLocal = "No names needed. It stays on this phone."
    public static let give = "Give it to me"
    public static let listening = "Listening"
    public static let isThis = "Is this the matter?"
    public static let yes = "This is it"
    public static let no = "Not quite"
    public static let yourWay = "Then say it your way."
    public static let none = "None of these"
    public static let sealed = "Then this is the matter."
}

public struct GuardianWords: Sendable {
    public let name, deva, bija, iast, own, stand: String
    public let eyes: [Point2]
    public init(name: String, deva: String, bija: String, iast: String, own: String, stand: String, eyes: [Point2]) {
        self.name = name; self.deva = deva; self.bija = bija; self.iast = iast; self.own = own; self.stand = stand; self.eyes = eyes
    }
}

public enum GUARDIANS {
    public static subscript(_ g: GuardianKey) -> GuardianWords { fatalError("stream A") }
}

public enum AI_NOTICE {
    public static let version = "ai-2026-12-09"
    /// Shown in place of the provider's name until LLM_PROVIDER_NAME is set. Never ship with it.
    public static let unset = "[LLM_PROVIDER_NAME]"
    // what(_:), kept(_:) and ai(_:) are functions: Copy+Functions.swift.
}

/// copy.js BREATH entries: {max, key, line, callback}.
public struct BreathWords: Equatable, Sendable {
    public let max: Double
    public let key: BreathBucket
    public let line: String
    public let callback: String
    public init(max: Double, key: BreathBucket, line: String, callback: String) {
        self.max = max; self.key = key; self.line = line; self.callback = callback
    }
}

public enum BREATH {
    public static let entries: [BreathWords] = [
        BreathWords(max: 1000, key: .flash, line: "You let go fast. You're not used to taking time for yourself.",
                    callback: "You didn't stay long on the light. You never stay long on yourself."),
        BreathWords(max: 3000, key: .short, line: "Short. Your breath stops high in your chest. You've been bracing for days.",
                    callback: "Your breath has been short for days."),
        BreathWords(max: 6000, key: .even, line: "Even, but careful. Like someone holding a door shut.",
                    callback: "You've been holding a door shut."),
        BreathWords(max: 10000, key: .deep, line: "Deep. Whatever this is, it hasn't reached the bottom of you.",
                    callback: "There's more in you than this. I've seen it."),
        BreathWords(max: .infinity, key: .long, line: "You can hold on a long time. That's the trouble, isn't it?",
                    callback: "You hold on a long time. I saw."),
    ]
}
