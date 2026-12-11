// The rules facade: the 49 rules.js exports (A; architecture.md 3.3). Each function is ported line by line and carries
// `// js: rules.js#<name> <hash>` (lint js-markers). The tables are generated (Tables.generated.swift); civilOf is
// Civil.night and lunarOf is Lunar.of. Proved by the calendar, kinds, lots, nights, tonight, readings, civil and moon
// fixtures (architecture.md 4.2).

import Foundation

public struct SkeletonInput: Codable, Equatable, Sendable {
    public var door: Door
    public var shadowKey: ShadowKey
    public var line: String
    public var natal: Int
    public var sealed: DayKey
    public init(door: Door, shadowKey: ShadowKey, line: String, natal: Int, sealed: DayKey) {
        self.door = door; self.shadowKey = shadowKey; self.line = line; self.natal = natal; self.sealed = sealed
    }
}

public struct Skeleton: Codable, Equatable, Sendable {
    public let door: Door
    public let shadow: ShadowKey
    public let cls: String
    public let lot: Lot
    public let block: Block
    public let candidates: [Remedy]
    public let tonight: Int
    public let kind: Kind
    public let special: Special?
    public let still: Bool
    public let loosen: Loosen
    public init(door: Door, shadow: ShadowKey, cls: String, lot: Lot, block: Block, candidates: [Remedy], tonight: Int,
                kind: Kind, special: Special?, still: Bool, loosen: Loosen) {
        self.door = door; self.shadow = shadow; self.cls = cls; self.lot = lot; self.block = block; self.candidates = candidates
        self.tonight = tonight; self.kind = kind; self.special = special; self.still = still; self.loosen = loosen
    }
}

/// rules.js skeleton throws `unknown shadow` for a door and shadow that do not go together.
public enum RulesError: Error, Equatable {
    case unknownShadow
}

public enum Rules {
    /// 27 keys, index = mansion number (cluster = 0).
    public static let mansions: [String] = MANSIONS
    /// Byte for byte ("Orion's Belt", straight apostrophe).
    public static let mansionStars: [String] = MANSION_STARS

    // js: rules.js#mansionName 85a656de
    /// "The Well"
    public static func mansionName(_ i: Int) -> String {
        let k = MANSIONS[i]
        return "The " + JS.capitalised(k)
    }

    // MARK: - Civil dates

    // js: rules.js#pad 37f5f9db
    static func pad(_ n: Int) -> String {
        let s = String(n)
        return s.count >= 2 ? s : String(repeating: "0", count: 2 - s.count) + s
    }

    // js: rules.js#addDays b7f61019
    public static func addDays(_ c: DayKey, _ n: Int) -> DayKey { Civil.day(epochDay: c.epochDay + n) }

    // js: rules.js#dayKey dfb5fee5
    /// `${y}-${pad(m)}-${pad(d)}`: the year as written, unpadded, as the web (DayKey.description pads it to four).
    public static func dayKey(_ c: DayKey) -> String { "\(c.y)-\(pad(c.m))-\(pad(c.d))" }

    // js: rules.js#parseDayKey 12091ec3
    /// Years 0000-0099 -> nil, as the web (Date.UTC moves them to 19xx, so the round trip fails).
    public static func parseDayKey(_ s: String) -> DayKey? { DayKey(s) }

    // js: rules.js#daysBetween 52bd46f6
    public static func daysBetween(_ a: DayKey, _ b: DayKey) -> Int { DayKey.daysBetween(a, b) }

    // js: rules.js#weekdayOf f9b79fb7
    /// 0 = Sunday.
    public static func weekdayOf(_ c: DayKey) -> Int { Civil.floorMod(c.epochDay + 4, 7) }

    // MARK: - The lunar calendar

    // js: rules.js#mansionOf bed4c835
    public static func mansionOf(_ c: DayKey) -> Int {
        let l = Lunar.of(c)
        return (MONTH_OPENS[l.month - 1] + l.day - 1) % 27
    }

    // js: rules.js#branchOf 4fa79fae
    /// Internal: never shown, never public. The place of the lunar year in the twelve-year cycle, 0...11.
    static func branchOf(_ c: DayKey) -> Int {
        (((Lunar.of(c).year - 4) % 12) + 12) % 12
    }

    // js: rules.js#chartOf c29a5e83
    /// Everything the birth date decides. The date itself never leaves the phone.
    public static func chartOf(birth: DayKey) -> (natal: Int, guardian: GuardianKey) {
        (natal: mansionOf(birth), guardian: GUARDIAN_BY_BRANCH[branchOf(birth)])
    }

    // MARK: - The three nines

    // js: rules.js#steps 31b31fd3
    public static func steps(_ natal: Int, _ day: Int) -> Int { (((day - natal) % 27) + 27) % 27 }

    // js: rules.js#kindOf 050e3037
    /// For a step 0...26 (what `steps` gives); the web has no kind for any other number.
    public static func kindOf(_ s: Int) -> Kind {
        if s == 0 { return .origin }
        if s == 9 { return .echo }
        if s == 18 { return .seed }
        guard s > 0, s < 27, let k = KIND_BY_REMAINDER[s % 9] else { preconditionFailure("kindOf: no kind for step \(s)") }
        return k
    }

    // js: rules.js#kindOfNight f1e7514f
    public static func kindOfNight(natal: Int, _ c: DayKey) -> Kind { kindOf(steps(natal, mansionOf(c))) }

    // js: rules.js#specialNight eff3260b
    public static func specialNight(_ c: DayKey) -> Special? {
        let m = MANSIONS[mansionOf(c)]
        let w = weekdayOf(c)
        if RAKSHASA[w] == m { return .still }
        if DIAMOND_PEAK[w] == m { return .diamond }
        if SWEET_DEW[w] == m { return .sweetdew }
        return nil
    }

    // js: rules.js#isStillNight 329178c7
    /// On the nights of one's own star, of the seed, and on rakshasa nights the sutra says to start nothing.
    public static func isStillNight(natal: Int, _ c: DayKey) -> Bool {
        let k = kindOfNight(natal: natal, c)
        return k == .origin || k == .seed || specialNight(c) == .still
    }

    // MARK: - The lot

    // js: rules.js#gradeOf db6104d8
    /// The grade of a lot from the elements of its body and use trigrams. None of the five is a bad lot.
    public static func gradeOf(body: String, use: String) -> Grade {
        if body == use { return .even }
        if GENERATES[use] == body { return .helping }
        if OVERCOMES[body] == use { return .hand }
        if GENERATES[body] == use { return .drawn }
        return .tight
    }

    /// gradeOf by the early-heaven numbers (1...8) of the body and use trigrams.
    public static func gradeOf(body: Int, use: Int) -> Grade {
        guard let b = TRIGRAMS[body], let u = TRIGRAMS[use] else { preconditionFailure("gradeOf: no trigram \(body) or \(use)") }
        return gradeOf(body: b.element, use: u.element)
    }

    // js: rules.js#matterNumber c2029424
    /// The matter's number: words in the confirmed line, by twelve.
    public static func matterNumber(_ line: String) -> Int {
        let words = JS.splitSpaces(line).filter { !$0.isEmpty }.count
        return words % 12 == 0 ? 12 : words % 12
    }

    // js: rules.js#castLot 5646a9da
    /// Cast the lot by the plum-blossom rule: year 1...12, lunar month 1...12, lunar day 1...30, natal 1...27.
    public static func castLot(_ i: LotInput) -> Lot {
        let s = i.yearBranch + i.lunarMonth + i.lunarDay + i.natal
        let t = s + i.matter
        let upper = s % 8 == 0 ? 8 : s % 8
        let lower = t % 8 == 0 ? 8 : t % 8
        let moving = t % 6 == 0 ? 6 : t % 6
        let useIsLower = moving <= 3
        guard let up = TRIGRAMS[upper], let low = TRIGRAMS[lower] else { preconditionFailure("castLot: out of domain") }
        let body = useIsLower ? up : low
        let use = useIsLower ? low : up
        let number = KING_WEN[up.key]![KW_ORDER.firstIndex(of: low.key)!]
        return Lot(number: number, upper: upper, lower: lower, moving: moving, lines: low.lines + up.lines,
                   grade: gradeOf(body: body.element, use: use.element))
    }

    // js: rules.js#lotFor 0feea268
    /// The lot for a matter sealed on a night, for someone with this natal mansion. Same matter, same night: same lot.
    public static func lotFor(sealed: DayKey, natal: Int, line: String) -> Lot {
        let l = Lunar.of(sealed)
        return castLot(LotInput(yearBranch: ((((l.year - 4) % 12) + 12) % 12) + 1, lunarMonth: l.month, lunarDay: l.day,
                                natal: natal + 1, matter: matterNumber(line)))
    }

    // MARK: - Doors, shadows, blocks

    // js: rules.js#shadowOf b6782046
    public static func shadowOf(_ door: Door, _ key: ShadowKey) -> Shadow? {
        SHADOWS[door].first { $0.key == key }
    }

    // js: rules.js#blockFor 7ef10d6b
    /// Light drawn off by someone in the way is one who drinks your light.
    public static func blockFor(_ s: Shadow, _ g: Grade) -> Block {
        if s.cls == "hand" && g == .drawn { return .drinker }
        return s.block
    }

    // MARK: - Remedies

    // js: rules.js#chooseRemedy bd084e5b
    /// On a still night only the lamp. Otherwise the object she took, if it fits; then the model's pick; then the first.
    public static func chooseRemedy(candidates: [Remedy], object: WarmObject?, pick: Remedy?, still: Bool) -> (remedy: Remedy, foretold: Bool) {
        if still { return (remedy: .lamp, foretold: object == .lamp) }
        if let o = object, candidates.contains(OBJECT_REMEDY[o]) { return (remedy: OBJECT_REMEDY[o], foretold: true) }
        if let p = pick, candidates.contains(p) { return (remedy: p, foretold: false) }
        return (remedy: candidates[0], foretold: false)
    }

    // MARK: - When it gives

    // js: rules.js#loosenNight fd349a93
    /// The night (2...7) the hold gives, counting the sealing night as the first.
    public static func loosenNight(natal: Int, sealed: DayKey, cls: String) -> Loosen {
        let nights = (2...7).map { n in Loosen(night: n, kind: kindOfNight(natal: natal, addDays(sealed, n - 1))) }
        let targets = LOOSEN_TARGETS[cls] ?? LOOSEN_TARGETS["season"]!
        let first = targets[0], second = targets[1]
        return nights.first { $0.kind == first }
            ?? nights.first { $0.kind == second }
            ?? nights.first { $0.kind == .echo }
            ?? nights[nights.count - 1]
    }

    // MARK: - The nights: when to act

    // js: rules.js#lampNights 95818dfb
    /// Nights 2...7 of a lamp sealed on `sealed`, with their kind for her and whether they are still.
    public static func lampNights(natal: Int, sealed: DayKey) -> [LampNight] {
        (2...7).map { n in
            let date = addDays(sealed, n - 1)
            return LampNight(night: n, date: date, kind: kindOfNight(natal: natal, date), still: isStillNight(natal: natal, date))
        }
    }

    // js: rules.js#whenToAct 0f6c0052
    /// The night to act on, from the lamp's nights 2...7, and the nights before it to keep off; nil if none will do.
    public static func whenToAct(natal: Int, sealed: DayKey, act: Act) -> ActPick? {
        let rule = ACT_NIGHTS[act]
        let nights = lampNights(natal: natal, sealed: sealed)
        let open = nights.filter { !$0.still && !rule.avoid.contains($0.kind) }
        let chosen = open.first { rule.best.contains($0.kind) }
            ?? rule.then.lazy.compactMap { k in open.first { $0.kind == k } }.first
            ?? open.first
        guard let pick = chosen else { return nil }
        let keepOff = nights.filter { $0.night < pick.night && ($0.still || rule.avoid.contains($0.kind)) }
        return ActPick(night: pick.night, date: pick.date, kind: pick.kind, still: pick.still, best: rule.best.contains(pick.kind),
                       keepOff: keepOff)
    }

    // MARK: - The lamp's later nights

    // js: rules.js#tonightOf 275f459c
    /// Tonight, for nights 2 to 7, counted by the calendar from the sealing; whether it is the night it gives, the night
    /// to act, or the eve of the act or of the day she walks in.
    public static func tonightOf(_ i: TonightInput) -> Tonight {
        let night = daysBetween(i.sealed, i.today) + 1
        let special = specialNight(i.today)
        let tomorrow = addDays(i.today, 1)
        return Tonight(
            night: night,
            kind: kindOfNight(natal: i.natal, i.today),
            still: isStillNight(natal: i.natal, i.today),
            special: special == .still ? nil : special,
            gives: night == i.loosen,
            phase: night < i.loosen ? .before : night == i.loosen ? .gives : .after,
            act: i.actDay != nil && i.actDay == i.today,
            actEve: i.actDay != nil && i.actDay == tomorrow,
            markToday: i.markDay != nil && i.markDay == i.today,
            markEve: i.markDay != nil && i.markDay == tomorrow)
    }

    // MARK: - Between two stars

    // js: rules.js#betweenOf bb42dc17
    /// x: the kind their star is for her. y: the kind hers is for them.
    public static func betweenOf(_ hers: Int, _ theirs: Int) -> Between {
        Between(x: kindOf(steps(hers, theirs)), y: kindOf(steps(theirs, hers)))
    }

    // js: rules.js#currentOf f192312b
    public static func currentOf(_ b: Between) -> Current {
        if b.x == .origin { return .still }
        if b.x == .echo { return .old }
        if b.x == .seed { return .forming }
        let toHer = GOOD_BETWEEN.contains(b.x)
        let fromHer = GOOD_BETWEEN.contains(b.y)
        return toHer && fromHer ? .both : toHer ? .toHer : .fromHer
    }

    // MARK: - The whole skeleton

    // js: rules.js#skeleton a324528b
    /// Everything in the reading that the rules decide, before any model is asked. natal: 0...26.
    public static func skeleton(_ i: SkeletonInput) throws -> Skeleton {
        guard let shadow = shadowOf(i.door, i.shadowKey) else { throw RulesError.unknownShadow }
        let lot = lotFor(sealed: i.sealed, natal: i.natal, line: i.line)
        let tonight = mansionOf(i.sealed)
        let kind = kindOf(steps(i.natal, tonight))
        return Skeleton(door: i.door, shadow: shadow.key, cls: shadow.cls, lot: lot, block: blockFor(shadow, lot.grade),
                        candidates: shadow.remedies, tonight: tonight, kind: kind, special: specialNight(i.sealed),
                        still: isStillNight(natal: i.natal, i.sealed), loosen: loosenNight(natal: i.natal, sealed: i.sealed, cls: shadow.cls))
    }

    // MARK: - The night she came

    /// Milliseconds since 1970, whole as a JS Date keeps them.
    static func ms(_ at: Date) -> Double { (at.timeIntervalSince1970 * 1000).rounded() }

    // js: rules.js#moonAge d245f49f
    /// Days since the last new moon.
    public static func moonAge(_ at: Date) -> Double {
        let days = (ms(at) - NEW_MOON_REF) / 86_400_000
        return JS.mod(JS.mod(days, SYNODIC) + SYNODIC, SYNODIC)
    }

    // js: rules.js#moonPhase 6c4d4910
    public static func moonPhase(_ at: Date) -> String {
        let a = moonAge(at)
        let names = ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon",
                     "Waning gibbous", "Last quarter", "Waning crescent"]
        return names[Int(((a / SYNODIC) * 8 + 0.5).rounded(.down)) % 8]
    }

    // js: rules.js#isFullMoon 94c103ba
    public static func isFullMoon(_ at: Date) -> Bool { abs(moonAge(at) - SYNODIC / 2) <= 1.0 }

    // js: rules.js#thanksgiving 2aeb904d
    static func thanksgiving(_ year: Int) -> Int {
        let first = weekdayOf(DayKey(y: year, m: 11, d: 1)!)
        return 1 + ((4 - first + 7) % 7) + 21
    }

    // js: rules.js#holidayOf b4dbdaab
    /// By the civil date of the night.
    public static func holidayOf(_ c: DayKey) -> Holiday? {
        if c.m == 2 && c.d == 14 { return .valentine }
        if c.m == 12 && (c.d == 24 || c.d == 25 || c.d == 31) { return .gathering }
        if c.m == 11 && c.d == thanksgiving(c.y) { return .gathering }
        if c.m == 12 && c.d == 21 { return .solstice }
        return nil
    }

    // js: rules.js#guessDoor 1c2f412c
    /// The door the guardian guesses, from the hour alone, in the phone's zone.
    public static func guessDoor(_ at: Date, in zone: TimeZone) -> Door {
        let c = Civil.night(of: at, in: zone)
        let h = Civil.clock(of: at, in: zone).hour
        let w = weekdayOf(c) // of the night, so Saturday 1 am is still Friday night
        let holiday = holidayOf(c)
        if holiday == .valentine { return .love }
        if holiday == .gathering { return .family }
        let lateNight = h >= 22 || h < 4
        if (w == 5 || w == 6) && lateNight { return .love }
        if w == 0 && h >= 17 { return .work }
        if w >= 1 && w <= 5 { return .work }
        return .myself
    }

    // isAdult and birthYears (native: age-day) are in NativeRules.swift.
}
