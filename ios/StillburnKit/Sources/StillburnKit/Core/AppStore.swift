import Foundation
import Observation

/// Everything Stillburn remembers, all of it on the device.
///
/// There is deliberately very little: one birth date, one vow, and the words
/// spoken on the most recent night. No history of either is ever kept.
@Observable
public final class AppStore {
    public private(set) var birth: CivilDate?
    public private(set) var held: Held?
    /// True once the first run is done and the Guardian revealed. Whether the
    /// pages open past the offer is for `Membership` to say.
    public private(set) var onboarded: Bool
    public private(set) var vow: String
    public private(set) var lastSpoken: String
    public private(set) var lastRitualAt: Date?
    /// When `lastSpoken` was said, so the Sanctuary can tell tonight's words
    /// from an earlier night's.
    public private(set) var lastSpokenAt: Date?
    /// Who keeps this book: the identifier Sign in with Apple gave for them, or
    /// nil while the book is closed. It is an opaque, app-scoped string.
    public private(set) var keeperID: String?
    /// Their first name, if Apple passed one on. It is only offered once.
    public private(set) var keeperName: String
    /// True once the Compass has shown the reader the mansion they were born
    /// under. Until then it opens on that; afterwards on the day.
    public private(set) var metSign: Bool
    /// The time of the evening reminder, if the keeper asked for one.
    public private(set) var reminder: ReminderTime?

    /// A vow the user has picked, typed or spoken but not yet sealed. Held in
    /// memory only: it survives moving between the three screens, not a relaunch.
    public var draft = ""
    /// Words typed for tonight's keeping, waiting for the seal. In memory only.
    public var spokenDraft = ""
    /// When the Guardian was last tended: the Sanctuary was visited with the
    /// card clean, the dust was wiped, or the vow was kept. Dust settles only
    /// after several days without any of these.
    public private(set) var tendedAt: Date?

    // The Ward. Nothing written on the paper is ever stored: all of this lives
    // in memory, and only for the night it belongs to.
    private var wardText = ""
    private var wardBurned = 0.0
    private var wardTouchedAt: Date?
    private var wardFinishedAt: Date?
    /// Bumped by `refresh()`. Everything that depends on the time of day reads
    /// it, so views recompute when the day turns or the app comes forward.
    public private(set) var revision = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored public var clock: () -> Date = Date.init
    @ObservationIgnored public var calendar: Calendar = .current

    /// A vow is one sentence. Longer text is refused at the field, or trimmed
    /// at a word boundary by `fitVow`.
    public static let vowLimit = 120
    public static let spokenLimit = 240
    /// The paper takes a few words, not a letter.
    public static let wardLimit = 80
    /// The night belongs to the day it began in: a vow kept at 00:30 is still
    /// "tonight", and the next ritual day opens at 04:00.
    public static let rolloverHour = 4
    /// Missing a night or two leaves no mark. From this many ritual days away,
    /// dust begins to settle on the card.
    public static let dustAfterDays = 3

    private enum Key {
        static let birth = "sb.birth", held = "sb.held", onboarded = "sb.onboarded"
        static let vow = "sb.vow", lastSpoken = "sb.lastSpoken", lastRitualAt = "sb.lastRitualAt"
        static let lastSpokenAt = "sb.lastSpokenAt", tendedAt = "sb.tendedAt"
        static let keeper = "sb.keeper", keeperName = "sb.keeperName", owner = "sb.owner"
        static let metSign = "sb.metSign", reminder = "sb.reminder"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let parts = defaults.string(forKey: Key.birth)?.split(separator: "-").compactMap({ Int($0) }), parts.count == 3 {
            birth = CivilDate(year: parts[0], month: parts[1], day: parts[2])
        }
        held = defaults.string(forKey: Key.held).flatMap(Held.init(rawValue:))
        onboarded = defaults.bool(forKey: Key.onboarded)
        vow = defaults.string(forKey: Key.vow) ?? ""
        lastSpoken = defaults.string(forKey: Key.lastSpoken) ?? ""
        let stamp = defaults.double(forKey: Key.lastRitualAt)
        lastRitualAt = stamp > 0 ? Date(timeIntervalSince1970: stamp) : nil
        let spokenStamp = defaults.double(forKey: Key.lastSpokenAt)
        lastSpokenAt = spokenStamp > 0 ? Date(timeIntervalSince1970: spokenStamp) : nil
        let tendedStamp = defaults.double(forKey: Key.tendedAt)
        tendedAt = tendedStamp > 0 ? Date(timeIntervalSince1970: tendedStamp) : nil
        keeperID = defaults.string(forKey: Key.keeper)
        keeperName = defaults.string(forKey: Key.keeperName) ?? ""
        metSign = defaults.bool(forKey: Key.metSign)
        reminder = defaults.string(forKey: Key.reminder).flatMap(ReminderTime.init(stored:))
    }

    // MARK: Time

    /// Call when the app returns to the foreground or the day turns.
    public func refresh() { revision &+= 1 }

    private func now() -> Date {
        _ = revision
        return clock()
    }

    /// The ritual day a moment belongs to: the calendar day of four hours earlier.
    private func ritualDay(of date: Date) -> CivilDate {
        CivilDate(date.addingTimeInterval(-Double(Self.rolloverHour) * 3600), calendar: calendar)
    }

    /// True when two moments belong to the same ritual day.
    func isSameRitualDay(_ a: Date, _ b: Date) -> Bool { ritualDay(of: a) == ritualDay(of: b) }

    /// True when `moment` falls in the ritual day that is running now. A moment
    /// in the future (the clock was set back) counts as now.
    private func isTonight(_ moment: Date?) -> Bool {
        guard let moment else { return false }
        let current = now()
        return ritualDay(of: min(moment, current)) == ritualDay(of: current)
    }

    /// The next moment the ritual day turns over.
    public var nextRollover: Date {
        let current = now()
        let next = calendar.nextDate(after: current, matching: DateComponents(hour: Self.rolloverHour, minute: 0, second: 0),
                                     matchingPolicy: .nextTime)
        return next ?? current.addingTimeInterval(86400)
    }

    // MARK: Derived

    public var today: CivilDate { CivilDate(now(), calendar: calendar) }

    public var natalBranch: Branch {
        Almanac.natalBranch(for: birth ?? CivilDate(year: 1998, month: 3, day: 15))
    }

    public var guardian: Guardian { GuardianLibrary.shared.guardian(for: natalBranch) }

    /// The mansion the moon stood in on the day the keeper was born.
    public var mansion: Mansion {
        Sukuyo.mansion(on: birth ?? CivilDate(year: 1998, month: 3, day: 15))
    }

    public var reading: DayReading {
        Sukuyo.reading(birth: birth ?? CivilDate(year: 1998, month: 3, day: 15), on: today)
    }

    public var hasVow: Bool { !vow.isEmpty }

    /// True once the vow has been kept in the current ritual day.
    public var keptTonight: Bool { hasVow && isTonight(lastRitualAt) }

    /// True while the card is clean: it has been tended within the last few days.
    public var dustCleared: Bool { dustAmount == 0 }

    /// Whole ritual days since the Guardian was last tended; 0 if never yet.
    public var daysAway: Int {
        guard let tendedAt else { return 0 }
        let shift = -Double(Self.rolloverHour) * 3600
        let current = now()
        let from = calendar.startOfDay(for: min(tendedAt, current).addingTimeInterval(shift))
        let to = calendar.startOfDay(for: current.addingTimeInterval(shift))
        return max(0, calendar.dateComponents([.day], from: from, to: to).day ?? 0)
    }

    /// What was said tonight, or nothing if tonight's keeping was silent.
    public var spokenTonight: String { isTonight(lastSpokenAt) ? lastSpoken : "" }

    /// "Kept tonight" would read oddly at two in the afternoon.
    public var isEvening: Bool {
        let hour = calendar.component(.hour, from: now())
        return hour >= 17 || hour < Self.rolloverHour
    }

    /// How much dust lies on the card, 0 (clean) to 0.8. It is a mark of
    /// absence, not a nightly chore: nothing for the first days away, then a
    /// little more each day. It is never shown as a number.
    public var dustAmount: Double {
        let away = daysAway
        guard away >= Self.dustAfterDays else { return 0 }
        return min(0.8, 0.3 + Double(away - Self.dustAfterDays) * 0.1)
    }

    // MARK: The keeper

    /// The book is open only to someone who has signed in.
    public var signedIn: Bool { keeperID != nil }

    /// Open the book for `id`. What is on the device belongs to whoever opened
    /// it last: a different person starts from a blank book.
    public func signIn(id: String, name: String? = nil) {
        if let owner = defaults.string(forKey: Key.owner), owner != id { resetEverything() }
        keeperID = id
        defaults.set(id, forKey: Key.keeper)
        defaults.set(id, forKey: Key.owner)
        if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            keeperName = name
            defaults.set(name, forKey: Key.keeperName)
        }
    }

    /// Close the book. The sign and the vow stay on the device for the same
    /// person to come back to.
    public func signOut() {
        keeperID = nil
        defaults.removeObject(forKey: Key.keeper)
    }

    /// Close the book and leave nothing behind on this device.
    public func eraseEverything() {
        resetEverything()
        signOut()
        keeperName = ""
        [Key.owner, Key.keeperName].forEach(defaults.removeObject(forKey:))
    }

    // MARK: Ward

    /// What is written on tonight's paper. Last night's unburned paper is gone.
    public var wardDraft: String {
        get { isTonight(wardTouchedAt) ? wardText : "" }
        set {
            if !isTonight(wardTouchedAt) { wardBurned = 0 }
            wardText = String(newValue.prefix(Self.wardLimit))
            wardTouchedAt = clock()
        }
    }

    /// How much of tonight's paper has burned, 0 to 1.
    public var wardBurn: Double { isTonight(wardTouchedAt) ? wardBurned : 0 }

    /// True once a paper has burned through tonight.
    public var wardSetDown: Bool { isTonight(wardFinishedAt) }

    /// The burn reached `progress`. A paper never un-burns.
    public func burnWard(to progress: Double) {
        guard isTonight(wardTouchedAt) else { return }
        wardBurned = min(1, max(wardBurned, progress))
    }

    /// The paper is ash. Its words go with it.
    public func finishWard() {
        wardText = ""
        wardBurned = 0
        wardTouchedAt = nil
        wardFinishedAt = clock()
    }

    /// Lay out a fresh paper the same night.
    public func newWardPaper() { wardFinishedAt = nil }

    // MARK: Mutations

    public func setBirth(_ date: CivilDate) {
        birth = date
        defaults.set(String(format: "%04d-%02d-%02d", date.year, date.month, date.day), forKey: Key.birth)
    }

    public func meetSign() {
        guard !metSign else { return }
        metSign = true
        defaults.set(true, forKey: Key.metSign)
    }

    /// Ask for the evening reminder at this time, or for none.
    public func setReminder(_ time: ReminderTime?) {
        reminder = time
        if let time { defaults.set(time.stored, forKey: Key.reminder) } else { defaults.removeObject(forKey: Key.reminder) }
    }

    public func setHeld(_ value: Held) {
        held = value
        defaults.set(value.rawValue, forKey: Key.held)
    }

    public func finishOnboarding() {
        onboarded = true
        defaults.set(true, forKey: Key.onboarded)
    }

    /// The dust was wiped away (or, in onboarding, the Guardian first revealed).
    public func markDustCleared() { markTended() }

    /// The Sanctuary is being looked at. A clean card stays clean; a dusty one
    /// waits for the wipe.
    public func visitSanctuary() {
        if dustAmount == 0 { markTended() }
    }

    private func markTended() {
        tendedAt = clock()
        defaults.set(tendedAt?.timeIntervalSince1970 ?? 0, forKey: Key.tendedAt)
    }

    /// Trim text to a vow: whitespace collapsed, and if it runs past the limit,
    /// cut back to the last whole word. `shortened` tells the caller to say so.
    public static func fitVow(_ text: String) -> (text: String, shortened: Bool) {
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let joined = words.joined(separator: " ")
        guard joined.count > vowLimit else { return (joined, false) }
        var kept = ""
        for word in words {
            let next = kept.isEmpty ? String(word) : kept + " " + word
            if next.count > vowLimit { break }
            kept = next
        }
        if kept.isEmpty { kept = String(joined.prefix(vowLimit)) }
        return (kept, true)
    }

    /// Bind a new vow. Making it counts as keeping it tonight.
    public func sealVow(_ text: String) {
        vow = Self.fitVow(text).text
        draft = ""
        spokenDraft = ""
        lastSpoken = ""
        lastSpokenAt = nil
        defaults.set(vow, forKey: Key.vow)
        defaults.removeObject(forKey: Key.lastSpoken)
        defaults.removeObject(forKey: Key.lastSpokenAt)
        markRitual()
    }

    /// Change the words of the vow that is already sealed. Whether it has been
    /// kept tonight is untouched: the promise is the same one, said better.
    public func reviseVow(_ text: String) {
        let fitted = Self.fitVow(text).text
        guard !fitted.isEmpty else { return }
        vow = fitted
        defaults.set(vow, forKey: Key.vow)
    }

    /// Keep the existing vow tonight. `spoken` replaces last night's words; a
    /// silent keeping leaves them as they were. The vow itself is never altered by what was said.
    public func keepVow(spoken: String) {
        let words = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        spokenDraft = ""
        if !words.isEmpty {
            lastSpoken = String(words.prefix(Self.spokenLimit))
            lastSpokenAt = clock()
            defaults.set(lastSpoken, forKey: Key.lastSpoken)
            defaults.set(lastSpokenAt?.timeIntervalSince1970 ?? 0, forKey: Key.lastSpokenAt)
        }
        markRitual()
    }

    /// Set the vow down. It is gone; nothing of it is archived.
    public func releaseVow() {
        vow = ""
        draft = ""
        spokenDraft = ""
        lastSpoken = ""
        lastSpokenAt = nil
        lastRitualAt = nil
        [Key.vow, Key.lastSpoken, Key.lastSpokenAt, Key.lastRitualAt].forEach(defaults.removeObject(forKey:))
    }

    public func resetEverything() {
        [Key.birth, Key.held, Key.onboarded, Key.vow, Key.lastSpoken, Key.lastSpokenAt, Key.lastRitualAt, Key.tendedAt,
         Key.metSign, Key.reminder].forEach(defaults.removeObject(forKey:))
        metSign = false
        reminder = nil
        birth = nil; held = nil; onboarded = false; vow = ""; draft = ""; spokenDraft = ""
        lastSpoken = ""; lastSpokenAt = nil; lastRitualAt = nil; tendedAt = nil
        wardText = ""; wardBurned = 0; wardTouchedAt = nil; wardFinishedAt = nil
    }

    private func markRitual() {
        lastRitualAt = clock()
        defaults.set(lastRitualAt?.timeIntervalSince1970 ?? 0, forKey: Key.lastRitualAt)
        markTended()
    }
}

/// On-device check of text the user wrote or spoke. v1 has no model reading
/// these words, so this is a plain phrase list; a match pauses the ritual and
/// shows the grounding view with helpline details.
///
/// It errs toward showing the grounding view: a needless pause costs little, a
/// missed one costs a great deal. This list wants review by whoever owns
/// safety before launch.
public enum SafetyCheck {
    /// Matched against text that has been lowercased, stripped of apostrophes
    /// and punctuation, and had its whitespace collapsed — so "don't" is "dont".
    private static let phrases = [
        "kill myself", "kill my self", "killing myself", "killing my self",
        "end my life", "ending my life", "end it all", "ending it all",
        "take my life", "take my own life", "taking my own life",
        "suicide", "suicidal",
        "want to die", "wanna die", "want to be dead", "wish i was dead", "wish i were dead",
        "rather be dead", "better off dead", "better off without me",
        "want to be here anymore", "want to be around anymore",
        "no reason to live", "no point in living", "nothing to live for",
        "hurt myself", "hurting myself", "harm myself", "harming myself", "self harm", "cut myself", "cutting myself"
    ]

    /// Everyday phrases that contain one of the above by accident.
    private static let harmless = ["die my hair", "dye my hair", "die of laughter", "die laughing", "suicide squad"]

    static func normalised(_ text: String) -> String {
        let lowered = text.lowercased()
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
        let spaced = String(lowered.map { $0.isLetter || $0.isNumber ? $0 : " " })
        return spaced.split(separator: " ").joined(separator: " ")
    }

    /// Wishes that are a warning only when negated: "I don't want to live".
    private static let wishes = ["want to live", "wanna live", "want to be alive", "want to exist",
                                 "want to wake up", "want to go on", "want to keep going"]

    /// Words that negate a wish. Typing is messy, and autocorrect turns "dont"
    /// into "dot" or "don", so near misses count.
    private static let negators: Set<String> = ["dont", "don", "dot", "not", "never", "didnt", "doesnt",
                                                "cant", "cannot", "wont", "no", "longer", "nt", "t"]

    public static func flags(_ text: String) -> Bool {
        var cleaned = normalised(text)
        for phrase in harmless { cleaned = cleaned.replacingOccurrences(of: phrase, with: " ") }
        if phrases.contains(where: { cleaned.contains($0) }) { return true }

        for wish in wishes {
            var from = cleaned.startIndex
            while let found = cleaned.range(of: wish, range: from..<cleaned.endIndex) {
                let before = cleaned[..<found.lowerBound].split(separator: " ").suffix(3).map(String.init)
                if before.contains(where: negators.contains) { return true }
                from = found.upperBound
            }
        }
        return false
    }
}
