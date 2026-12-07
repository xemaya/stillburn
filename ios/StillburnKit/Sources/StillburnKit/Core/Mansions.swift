import Foundation

/// The twenty-seven mansions of the moon, as the Sukuyō-kyō counts them: the
/// star book of esoteric Buddhism, translated in Chang'an in the eighth
/// century and carried to Japan by Kūkai in 806. It comes from the same
/// tradition as the eight Guardians.
///
/// Each mansion is a stretch of the moon's road with its own stars. A person
/// belongs to the mansion the moon stood in on the day they were born, and
/// each day is read by how far the moon has gone on from there.
///
/// The order is the sutra's own, beginning at the Pleiades. The names shown
/// are plain English for what each mansion's old name means. The stars are
/// given by the Western names a reader already knows; no zodiac animal is ever
/// named, and no Chinese character is ever drawn.
public enum Mansion: Int, CaseIterable, Codable, Sendable {
    case cluster, net, beak, three, well, ghost, willow, star, bow, wings, chariot, horn, neck, root,
         chamber, heart, tail, basket, ladle, maiden, void, rooftop, hall, wall, stride, tether, granary

    /// Each mansion's Sanskrit name (its nakṣatra), cut to its opening
    /// syllable, or to the two an almanac writes where one would not tell
    /// two mansions apart: Kṛttikā, Rohiṇī, Mṛgaśīrṣa, Ārdrā, Punarvasu,
    /// Puṣya, Āśleṣā, Maghā, Pūrva- and Uttara-phalgunī, Hasta, Citrā, Svātī,
    /// Viśākhā, Anurādhā, Jyeṣṭhā, Mūla, Pūrva- and Uttara-āṣāḍhā, Śravaṇa,
    /// Dhaniṣṭhā, Śatabhiṣaj, Pūrva- and Uttara-bhādrapadā, Revatī, Aśvinī,
    /// Bharaṇī. TO BE REVIEWED with the mantras before launch.
    private static let marks = ["कृ", "रो", "मृ", "आ", "पुन", "पुष्य", "आश्ले", "म", "पूफा", "उफा", "ह", "चि", "स्वा", "वि",
                                "अनु", "ज्ये", "मू", "पूषा", "उषा", "श्र", "ध", "श", "पूभा", "उभा", "रे", "अश्वि", "भ"]

    /// The mansion's mark on the chart: Devanagari, set as ornament, never as copy to read.
    public var mark: String { Self.marks[rawValue] }

    /// "the Heart": lower case, to sit inside a sentence.
    public var plainName: String {
        ["the Cluster", "the Net", "the Beak", "the Three", "the Well", "the Ghost", "the Willow", "the Star",
         "the Bow", "the Wings", "the Chariot", "the Horn", "the Neck", "the Root", "the Chamber", "the Heart",
         "the Tail", "the Basket", "the Ladle", "the Maiden", "the Void", "the Rooftop", "the Hall", "the Wall",
         "the Stride", "the Tether", "the Granary"][rawValue]
    }

    /// "The Heart": as a title.
    public var name: String { "T" + plainName.dropFirst() }

    /// Where it is in the sky a Western reader knows.
    public var stars: String {
        ["the Pleiades", "the Hyades, around Aldebaran", "the head of Orion", "Orion’s Belt", "the feet of Gemini",
         "the Beehive, in Cancer", "the head of Hydra", "Alphard, the solitary star", "the body of Hydra",
         "the Cup", "the Crow", "Spica", "the hem of Virgo", "the scales of Libra",
         "the brow of Scorpius", "Antares, the red star of Scorpius", "the tail of Scorpius",
         "the bow of Sagittarius", "the Milk Dipper, in Sagittarius", "the western stars of Aquarius",
         "Sadalsuud, in Aquarius", "the shoulder of Aquarius", "the Great Square of Pegasus",
         "the far side of the Great Square", "Andromeda", "the head of Aries", "the back of Aries"][rawValue]
    }

    /// One line: what a person of this mansion is like. PLACEHOLDER COPY, to
    /// be reviewed with `portrait` before launch.
    public var essence: String {
        ["Grace under a quiet light", "Slow, and not to be moved", "Words chosen with care", "First through the door",
         "A clear, cool mind", "Free, and hard to hold", "All in, or not at all", "A long, steady climb",
         "Made to be seen", "Far sight, high standards", "Quick, light, everywhere", "Charm that costs nothing",
         "A spine that does not bend", "Appetite and stamina", "Born under a kind roof", "You read the room first",
         "Still going when others stop", "Plain speech, strong nerve", "A quiet will to win", "Careful work, unseen",
         "Deep water, changing weather", "Drawn to the new", "Built to build", "The one who holds it up",
         "A clean conscience", "Nothing escapes you", "Hungry, and self-made"][rawValue]
    }

    /// Two sentences: the gift, then the thing to watch. Written to be
    /// recognised, never to flatter or to warn. PLACEHOLDER COPY.
    public var portrait: String {
        ["You carry yourself with a natural refinement, and people assume things come easily to you. They do not always. Let someone see the effort.",
         "You gather strength slowly and keep what you gather. Your patience is a gift; watch that it does not harden into refusing to change.",
         "You think before you speak, and what you say lands. You can also talk yourself out of acting; some things are only learned by doing.",
         "You are curious, quick, and unafraid to say what others only think. That edge opens doors and sometimes closes them. Choose which.",
         "You reason your way through what overwhelms other people. Not every feeling is a problem to solve; some only want company.",
         "You follow your curiosity wherever it goes and are generous with what you find. Roots feel like a cage to you. A few of them are not.",
         "You give yourself completely to what you love, and people feel the heat. The same fire can hold on too long; practise letting go while it is small.",
         "You work toward something most people cannot see yet, and you will arrive late and well. You do not have to do it alone to deserve it.",
         "You know how to hold a room, and you rise when eyes are on you. Your worth is the same in an empty one. Rest there sometimes.",
         "You hold a picture of how things could be, and you will travel far for it. Perfect is a direction, not a place; let good be finished.",
         "You move easily between people and places, and you notice what each one needs. All that noticing is tiring. You are allowed to stop.",
         "People like you quickly, and you have a gift for making things enjoyable. Ease is your talent; depth is your choice.",
         "You know what is right and you will stand alone for it. Not every hill needs defending; save the fight for the ones that do.",
         "You want a great deal from life and have the strength to go and get it. Wanting is not the same as needing. Ask which one is speaking.",
         "Good things find their way to you, and you wear them lightly. Luck that is shared comes back; luck that is guarded goes stale.",
         "You sense what people feel before they say it, and you can be whoever the moment needs. Under the roles is you. Let a few people meet them.",
         "You finish what you start, and you do not forget how a thing is properly done. Stubbornness and devotion look alike; check which this is.",
         "You say it straight and you do not scare easily. Honesty lands better with a little warmth in front of it.",
         "You set yourself against hard things and grow by them, and others follow. Not everything is a contest; some days there is nothing to prove.",
         "You prepare, you study, and you hold things together from behind. Step forward once in a while. The work is yours.",
         "You feel more than you show, and you dream further than most. Your moods are weather, not verdicts; let them pass before you decide.",
         "You bring lightness wherever you go, and you will try anything once. Finishing is its own pleasure. Stay for it sometimes.",
         "You have force, confidence, and the nerve to begin large things. Other people are not in the way of the work; bring them in.",
         "You are steady, discreet, and wiser than you let on, and people lean on you. Lean back sometimes. You are allowed needs.",
         "You care about doing things rightly and gently, and it shows. The world is rougher than your standards; forgive it, and yourself.",
         "You see the detail, the gap, the better arrangement, and you quietly fix it. Not everything needs improving tonight.",
         "You rely on yourself and go after what you want without waiting for permission. Let someone feed you once in a while."][rawValue]
    }

    /// The mansion `steps` further along the moon's road.
    public func advanced(by steps: Int) -> Mansion {
        Mansion(rawValue: ((rawValue + steps) % 27 + 27) % 27) ?? self
    }
}

/// What a day is to a person: how far the moon has gone on from their own
/// mansion. The sutra's "three nines": the road is counted off in three
/// rounds of nine, each opened by a day of one's own (birth, deed, origin)
/// and followed by the same eight in turn.
public enum DayKind: String, CaseIterable, Sendable {
    /// The sutra's nine (mei, ei, sui, an, ki, sei, kai, yu, shin), then gō and tai, which open the second and third rounds.
    case origin, bloom, ebb, ease, edge, ripen, breaking, friend, kin, echo, seed

    /// The day's name, as the page shows it.
    public var title: String {
        switch self {
        case .origin: return "Return"
        case .bloom: return "Bloom"
        case .ebb: return "Ebb"
        case .ease: return "Ease"
        case .edge: return "Edge"
        case .ripen: return "Ripen"
        case .breaking: return "Break"
        case .friend: return "Friend"
        case .kin: return "Kin"
        case .echo: return "Echo"
        case .seed: return "Seed"
        }
    }
}

/// Deterministic, on-device reckoning of the mansions. No ephemeris, no network.
public enum Sukuyo {
    private static let china = TimeZone(identifier: "Asia/Shanghai") ?? .gmt

    /// The mansion of the first day of each lunar month, first month first.
    /// The rest of the month follows one mansion a day. The table can be
    /// checked against itself: the fifteenth, the full moon, then falls in
    /// the mansion each Indian month is named for.
    static let monthOpens: [Mansion] = [.hall, .stride, .granary, .net, .three, .ghost,
                                        .bow, .horn, .root, .heart, .ladle, .void]

    /// The mansion of a day, by its date in the old lunar calendar. The
    /// system's Chinese calendar knows every new moon, so no table of years is
    /// needed. A leap month is counted as the month whose number it repeats.
    public static func mansion(on date: CivilDate) -> Mansion {
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = china
        let c = lunar.dateComponents([.month, .day], from: date.date(in: china))
        let month = min(12, max(1, c.month ?? 1)), day = max(1, c.day ?? 1)
        return monthOpens[month - 1].advanced(by: day - 1)
    }

    /// How many mansions on from `natal` the moon stands in `day`: 0...26.
    public static func steps(from natal: Mansion, to day: Mansion) -> Int {
        ((day.rawValue - natal.rawValue) % 27 + 27) % 27
    }

    public static func kind(steps: Int) -> DayKind {
        switch steps {
        case 0: return .origin
        case 9: return .echo
        case 18: return .seed
        default: return [.bloom, .ebb, .ease, .edge, .ripen, .breaking, .friend, .kin][steps % 9 - 1]
        }
    }

    public static func reading(birth: CivilDate, on date: CivilDate) -> DayReading {
        let natal = mansion(on: birth), day = mansion(on: date)
        let steps = steps(from: natal, to: day)
        return DayReading(natal: natal, day: day, steps: steps, kind: kind(steps: steps))
    }
}

/// One person's day: their mansion, the moon's, and what lies between.
public struct DayReading: Equatable, Sendable {
    public let natal: Mansion
    public let day: Mansion
    /// Mansions from the natal one on to the day's, 0...26.
    public let steps: Int
    public let kind: DayKind

    public init(natal: Mansion, day: Mansion, steps: Int, kind: DayKind) {
        self.natal = natal
        self.day = day
        self.steps = steps
        self.kind = kind
    }
}
