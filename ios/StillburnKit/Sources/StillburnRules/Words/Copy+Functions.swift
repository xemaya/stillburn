// The copy.js functions, hand-ported (A; architecture.md 3.4): the top-level ones as free functions, the members as
// static functions on the generated enums. Each carries `// js: copy.js#<name> <hash>` (lint js-markers; make-words
// fails while any copy.js function has none). The private tables they read (HOUR_WORDS, WEEKDAYS, ORDINALS, DAY_NAMES,
// PLAIN_WHY, TONIGHT_TAIL) are generated with the rest of the words. Proved by copy.json's function rows, tonight.json
// and civil.json.

import Foundation

// MARK: - The warm-up

// js: copy.js#arrivalLine b59883b0
/// The line for the moment she came. Special days first, then the full moon, Sunday night, the hour (local, 0-23).
public func arrivalLine(hour: Int, weekday: Int, holiday: Holiday?, fullMoon: Bool) -> String {
    let h = hour
    if holiday == .valentine { return "Of all nights, tonight." }
    if holiday == .gathering { return "Everyone is gathered somewhere tonight. You came here." }
    if holiday == .solstice { return "The longest night of the year. You chose it." }
    if fullMoon && (h >= 18 || h < 5) { return "The moon is full. What's been hidden comes up when it's full." }
    if weekday == 0 && h >= 17 { return "Sunday night. Tomorrow is already in the room." }
    if h < 5 { return "\(HOUR_WORDS[h]) The house is quiet, and it's still loud in you." }
    if h < 8 { return "You came before the day could start on you." }
    if h < 18 {
        return weekday >= 1 && weekday <= 5
            ? "You stepped away from something to come here."
            : "A day with nothing asked of you, and this is where you came."
    }
    return "The day is over. It isn't over with you."
}

// js: copy.js#arrivalMeta 6f76aaea
/// "Thursday · 1:07 AM · Waxing gibbous": the time as en-US writes it with hour numeric and minute 2-digit, formatted
/// by hand with an ASCII space before AM/PM, as JavaScriptCore writes it (civil.json).
public func arrivalMeta(hour: Int, minute: Int, weekday: Int, phase: String) -> String {
    let h12 = hour % 12 == 0 ? 12 : hour % 12
    let mm = minute < 10 ? "0\(minute)" : "\(minute)"
    let time = "\(h12):\(mm) \(hour < 12 ? "AM" : "PM")"
    return "\(WEEKDAYS[weekday]) \u{B7} \(time) \u{B7} \(phase)"
}

// js: copy.js#breathOf 5b478226
/// The first BREATH entry whose `max` the hold (in ms) is under.
public func breathOf(_ ms: Double) -> BreathWords {
    guard let b = BREATH.entries.first(where: { ms < $0.max }) else { preconditionFailure("breathOf: no entry for \(ms)") }
    return b
}

// js: copy.js#hesitationLine 07ac1f74
public func hesitationLine(ms: Double, first: WarmObject?, taken: WarmObject) -> String? {
    if let f = first, f != taken { return "You reached for \(OBJECTS[f].noun) first. Remember that." }
    if ms < 1500 { return "No hesitation. You already know what you came with." }
    if ms > 6000 { return "You took your time. You weigh everything, sometimes until it weighs on you." }
    return nil
}

// MARK: - Before her words reach the model

extension AI_NOTICE {
    // js: copy.js#AI_NOTICE.what 7a183b32
    public static func what(_ p: String) -> String {
        "A model from \(p) reads it. It writes the line that says your matter back to you, and the words in your reading that speak of it directly. It also helps choose which old tools to bring. Everything else here was written beforehand."
    }

    // js: copy.js#AI_NOTICE.kept 18b715d0
    public static func kept(_ p: String) -> String {
        "Stillburn passes your words on and keeps none of them. What \(p) may keep, and for how long, is in the privacy notice."
    }

    // js: copy.js#AI_NOTICE.ai bd13cd5b
    public static func ai(_ p: String) -> String { "I agree to my words being sent to \(p) to write those lines." }
}

extension KEEPING {
    // js: copy.js#KEEPING.aiOn e3814809
    public static func aiOn(_ p: String) -> String {
        "What you write about a matter goes to a model from \(p), to write the lines that speak of it. Stillburn keeps none of it."
    }
}

// MARK: - The plan

extension PLAN {
    // js: copy.js#PLAN.when 72d78012
    public static func when(_ act: Act) -> String { "Then we'll ask the stars which night to \(ACT_VERBS[act])." }

    // js: copy.js#PLAN.mark dc04c493
    /// `day` is the mark's label ("For Friday").
    public static func mark(_ day: String) -> String { "\(day), I'll draw you a mark to carry in." }
}

// MARK: - The turn

extension TURN {
    // js: copy.js#TURN.born 48b51e71
    public static func born(_ m: Int) -> String { "The night you were born, the sky stood at \(Rules.mansionName(m))." }

    // js: copy.js#TURN.tonight d37a693e
    public static func tonight(_ m: Int) -> String { "Tonight the sky stands at \(Rules.mansionName(m))." }

    // js: copy.js#TURN.forYou e28912c3
    public static func forYou(_ kind: Kind) -> String { "For you, \(article(KIND_NAMES[kind])) \(KIND_NAMES[kind]) night." }
}

// MARK: - Words for the reading

// js: copy.js#article 8add5aca
/// "an" before an upper-case vowel, else "a": the web tests /^[AEIOU]/, so "apple" gets "a".
public func article(_ word: String) -> String {
    switch word.utf16.first {
    case 0x41, 0x45, 0x49, 0x4F, 0x55: return "an"
    default: return "a"
    }
}

// js: copy.js#loosenLine 4742ecd0
/// "It gives on the fifth night, a Break night. Keep the lamp to the seventh, then return the vow."
public func loosenLine(_ l: Loosen) -> String {
    let k = KIND_NAMES[l.kind]
    let rest = l.night >= 7 ? "Keep the lamp to the end, then return the vow." : "Keep the lamp to the seventh, then return the vow."
    return "It gives on the \(ORDINALS[l.night]) night, \(article(k)) \(k) night. \(rest)"
}

// js: copy.js#ordinal eaddfa3a
public func ordinal(_ n: Int) -> String {
    let s: String
    if n % 100 >= 11 && n % 100 <= 13 {
        s = "th"
    } else {
        switch n % 10 {
        case 1: s = "st"
        case 2: s = "nd"
        case 3: s = "rd"
        default: s = "th"
        }
    }
    return "\(n)\(s)"
}

// js: copy.js#dayLabel 580f09ae
/// "Monday the 14th"
public func dayLabel(_ c: DayKey) -> String { "\(DAY_NAMES[Rules.weekdayOf(c)]) the \(ordinal(c.d))" }

// js: copy.js#nightName e132719a
/// "a still night", or "an Ease night".
func nightName(kind: Kind, still: Bool) -> String {
    still ? "a still night" : "\(article(KIND_NAMES[kind])) \(KIND_NAMES[kind]) night"
}

extension NIGHTS {
    // js: copy.js#NIGHTS.meta 9390880d
    public static func meta(_ act: Act) -> String { "When to \(ACT_VERBS[act])" }

    // js: copy.js#NIGHTS.on 2fd73802
    /// "Go on Monday the 14th, an Ease night." Said once if it is also the night it gives.
    public static func on(_ act: Act, _ pick: ActPick, _ gives: Bool) -> String {
        let verb = JS.capitalised(ACT_VERBS[act])
        return gives ? "\(verb) on the night it gives: \(dayLabel(pick.date))."
            : "\(verb) on \(dayLabel(pick.date)), \(nightName(kind: pick.kind, still: pick.still))."
    }

    // js: copy.js#NIGHTS.why 67c1f2b2
    public static func why(_ pick: ActPick) -> String {
        (pick.best ? KEPT_FOR[pick.kind] : PLAIN_WHY[pick.kind]) ?? ""
    }

    // js: copy.js#NIGHTS.keepOff 423f6a3a
    /// "Not on Friday the 11th: a still night." The nearest two before it, at most.
    public static func keepOff(_ list: [LampNight]) -> String {
        list.suffix(2).map { "Not on \(dayLabel($0.date)): \(nightName(kind: $0.kind, still: $0.still))." }.joined(separator: " ")
    }
}

extension BETWEEN {
    // js: copy.js#BETWEEN.theirs 1b8380f2
    public static func theirs(_ m: Int) -> String { "Their star stands at \(Rules.mansionName(m))." }

    // js: copy.js#BETWEEN.falls 246d3895
    public static func falls(_ b: Between) -> String {
        "Their star falls on your \(KIND_NAMES[b.x]). Yours falls on their \(KIND_NAMES[b.y])."
    }
}

extension MARK {
    // js: copy.js#MARK.give a1f15aa7
    public static func give(_ label: String) -> String { "\(label), a mark to carry in." }

    // js: copy.js#MARK.again d1a4bbd8
    /// "Your mark for Friday": a leading "For " lower-cased.
    public static func again(_ label: String) -> String {
        let u = label.utf8
        return "Your mark " + (u.starts(with: "For ".utf8) ? "for " + String(decoding: u.dropFirst(4), as: UTF8.self) : label)
    }
}

extension READING {
    // js: copy.js#READING.byChart fba5dd35
    public static func byChart(_ natal: Int, _ tonight: Int, _ kind: Kind) -> String {
        "Your star \(Rules.mansionName(natal)) \u{B7} Tonight \(Rules.mansionName(tonight)) \u{B7} \(KIND_NAMES[kind]) night"
    }

    // js: copy.js#READING.foretold b42d9e9d
    public static func foretold(_ object: WarmObject) -> String { "You took \(OBJECTS[object].noun) before you knew why." }
}

extension LAMP {
    // js: copy.js#LAMP.meta ce70f26c
    public static func meta(_ n: Int) -> String { "Night \(n) of 7" }
}

// MARK: - The lamp's later nights

extension TONIGHT {
    // js: copy.js#TONIGHT.kind 190330f8
    /// For a kind with a tail (not Return or Seed, which are always still nights).
    public static func kind(_ kind: Kind) -> String {
        "Tonight is \(article(KIND_NAMES[kind])) \(KIND_NAMES[kind]) night for you. \(TONIGHT_TAIL[kind] ?? "undefined")"
    }

    // js: copy.js#TONIGHT.act bc2ff1d3
    public static func act(_ act: Act) -> String { "Tonight is the night to \(ACT_VERBS[act])." }

    // js: copy.js#TONIGHT.actGives 53810d01
    public static func actGives(_ act: Act) -> String { "Tonight is the night to \(ACT_VERBS[act]), and the night it gives." }

    // js: copy.js#TONIGHT.actEve 12218a0b
    public static func actEve(_ act: Act) -> String { "Tomorrow is the night to \(ACT_VERBS[act])." }
}

// js: copy.js#tonightLine b05af155
/// What the guardian says of tonight: the night to act, the night it gives, or else what kind of night it is for her;
/// and on the eve, what tomorrow is for. `act` is the plan's act, if the stars chose a night for it.
public func tonightLine(_ t: Tonight, act: Act?) -> String {
    var out: [String] = []
    if t.act, let a = act { out.append(t.gives ? TONIGHT.actGives(a) : TONIGHT.act(a)) }
    else if t.gives { out.append(TONIGHT.gives) }
    // Return and Seed nights are always still ones (Rules.isStillNight); so is a night the sky keeps still.
    else if t.still || TONIGHT_TAIL[t.kind] == nil { out.append(TONIGHT.still) }
    else { out.append(contentsOf: [TONIGHT.kind(t.kind), t.special.flatMap { TONIGHT.also[$0] } ?? ""]) }
    if t.act && act != nil && t.markToday { out.append(TONIGHT.carry) }
    if t.actEve, let a = act { out.append(TONIGHT.actEve(a)) }
    else if t.markEve { out.append(TONIGHT.markEve) }
    return out.filter { !$0.isEmpty }.joined(separator: " ")
}
