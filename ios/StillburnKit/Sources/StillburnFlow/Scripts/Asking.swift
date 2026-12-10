// asking.js (B). S0 moved the prototype's doors and shadows here, ported from web/js/asking.js; B ports the rest
// of the module (tell, confirm, declined, planAhead, theirStar) beside them.

import Foundation
import StillburnRules
import StillburnWire

extension Flow {
    // js: asking.js#doors 2c287550
    /// The four doors. `note`, under them: no lamp left, so she knows before she tells anything (doc 07 §9.1).
    public func doors(_ guess: Door, note: String? = nil) async throws -> Door {
        let el = try await screen()
        keepingEntry(el)
        let v = say(el.main, ASK.bring)
        let row = add(el.main, .doors(S0Words.doors.map { DoorButton(door: $0, label: S0Words.doorName($0), lit: $0 == guess) }))
        let said = note.map { add(el.main, .note($0, plain: true)) }
        try await v.done
        set(row, .on)
        set(said, .on)
        let door = try await choose(S0Words.doors.enumerated().map { (row.button($0.offset), $0.element) })
        // The pressed door's `open` class is `row.picked`, set by choose.
        set(row, .chosen)
        event(.door(door, hit: door == guess))
        try await vanish(v.item, said, ms: 400)
        let r = say(el.main, door == guess ? ASK.hit : ASK.miss, style: .small, before: row)
        try await r.done
        try await wait(900)
        return door
    }

    // js: asking.js#shadows ab1f3504
    public func shadows(_ door: Door) async throws -> ShadowKey {
        let el = try await screen(.top)
        add(el.main, .meta(S0Words.doorName(door), red: false))
        let v = say(el.main, ASK.shadow, style: .small)
        let cards = S0Words.shadows(door)
        let list = add(el.main, .cards(cards.map { Card(key: $0.key.rawValue, label: $0.label) }))
        try await v.done
        set(list, .on)
        let key = try await choose(cards.enumerated().map { (list.button($0.offset), $0.element.key) })
        // The pressed card's `on` class is `list.picked`, set by choose.
        set(list, .chosen)
        event(.shadow(door, key))
        try await vanish(v.item, ms: 400)
        list.hidden = Set(cards.indices.filter { $0 != list.picked })
        let line = say(el.main, S0Words.shadowLine(door, key))
        try await line.done
        try await tap(el.main, delay: 1600)
        return key
    }
}

/// S0 placeholders for rules.js DOORS, DOOR_NAMES, SHADOWS and copy.js SHADOW_LINES, copied from web/js on
/// 2026-12-10. A generates the real tables (Tables.generated.swift, Words.generated.swift); B then ports these two
/// functions against them and deletes this enum. The name is S0's own, so nothing shadows A's generated names.
private enum S0Words {
    static let doors: [Door] = [.work, .love, .family, .myself]

    static func doorName(_ d: Door) -> String {
        switch d {
        case .work: return "Work"
        case .love: return "Love"
        case .family: return "Family"
        case .myself: return "Myself"
        }
    }

    static func shadows(_ d: Door) -> [(key: ShadowKey, label: String)] {
        switch d {
        case .work: return [(.above, "One above you"), (.beside, "One beside you"), (.within, "The one within"), (.season, "No one. The season")]
        case .love: return [(.wontchoose, "One who won't choose"), (.left, "One who left"), (.between, "One between you"), (.within, "The one within")]
        case .family: return [(.tight, "One who holds too tight"), (.wonthear, "One who won't hear"), (.within, "The one within"), (.season, "The season")]
        case .myself: return [(.habit, "An old habit"), (.fear, "A fear"), (.tired, "A tired body"), (.season, "The season")]
        }
    }

    static func shadowLine(_ d: Door, _ k: ShadowKey) -> String {
        lines[d.rawValue + "/" + k.rawValue] ?? ""
    }

    private static let lines: [String: String] = [
        "work/above": "A hand above you, heavier than it should be.",
        "work/beside": "Two tigers, one bowl.",
        "work/within": "You have stood at the fork too long.",
        "work/season": "Nothing aimed at you. The year runs against your grain.",
        "love/wontchoose": "One foot in your doorway, one foot out.",
        "love/left": "Someone gone, and a door still open.",
        "love/between": "A third shadow at a table set for two.",
        "love/within": "Part of you is still guarding the door.",
        "family/tight": "Love with too tight a grip.",
        "family/wonthear": "Words going down a well.",
        "family/within": "An old knot you are still holding.",
        "family/season": "A crossed year under this roof.",
        "myself/habit": "An old companion who has overstayed.",
        "myself/fear": "Something startled you, and part of you has not come back.",
        "myself/tired": "A lamp burning on very little oil.",
        "myself/season": "The tide is out. It is not you.",
    ]
}
