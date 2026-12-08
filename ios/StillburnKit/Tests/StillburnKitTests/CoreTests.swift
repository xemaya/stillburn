import Testing
import Foundation
@testable import StillburnKit

@Suite struct AlmanacTests {
    @Test func zodiacYearTurnsAtLunarNewYear() {
        // Lunar New Year 1998 fell on 28 January; 2000 on 5 February.
        #expect(Almanac.natalBranch(for: CivilDate(year: 1998, month: 1, day: 27)) == .ox)
        #expect(Almanac.natalBranch(for: CivilDate(year: 1998, month: 1, day: 28)) == .tiger)
        #expect(Almanac.natalBranch(for: CivilDate(year: 2000, month: 2, day: 4)) == .rabbit)
        #expect(Almanac.natalBranch(for: CivilDate(year: 2000, month: 2, day: 5)) == .dragon)
        #expect(Almanac.natalBranch(for: CivilDate(year: 1996, month: 6, day: 1)) == .rat)
        #expect(Almanac.natalBranch(for: CivilDate(year: 2007, month: 12, day: 31)) == .pig)
    }

    /// The table of month-openings checks itself: counted on from the first
    /// of each lunar month, the fifteenth (the full moon) must fall in the
    /// mansion that month is named for in the sutra's Indian calendar.
    @Test func theFullMoonFallsInTheMonthsOwnMansion() {
        let fullMoons: [Mansion] = [.wings, .horn, .root, .heart, .basket, .maiden,
                                    .hall, .tether, .cluster, .beak, .ghost, .star]
        #expect(Sukuyo.monthOpens.count == 12)
        for (month, opens) in Sukuyo.monthOpens.enumerated() {
            #expect(opens.advanced(by: 14) == fullMoons[month])
        }
    }

    /// Dates whose place in the old lunar calendar is well known.
    @Test func mansionsFollowTheLunarCalendar() {
        // Lunar New Year, the first of the first month: the Hall.
        #expect(Sukuyo.mansion(on: CivilDate(year: 1998, month: 1, day: 28)) == .hall)
        #expect(Sukuyo.mansion(on: CivilDate(year: 2024, month: 2, day: 10)) == .hall)
        #expect(Sukuyo.mansion(on: CivilDate(year: 2026, month: 2, day: 17)) == .hall)
        // The day after is the Wall; the last day of the old year is not.
        #expect(Sukuyo.mansion(on: CivilDate(year: 2024, month: 2, day: 11)) == .wall)
        // Mid-Autumn, the fifteenth of the eighth month: the Tether.
        #expect(Sukuyo.mansion(on: CivilDate(year: 2024, month: 9, day: 17)) == .tether)
        #expect(Sukuyo.mansion(on: CivilDate(year: 2026, month: 9, day: 25)) == .tether)
        // A day from a published almanac: 8 December 2026, the thirtieth of the
        // tenth month, is given as the Basket.
        #expect(Sukuyo.mansion(on: CivilDate(year: 2026, month: 12, day: 8)) == .basket)
    }

    /// The three nines: a day of one's own opens each round of nine, and the
    /// same eight follow it each time.
    @Test func theRoadIsCountedInThreeNines() {
        #expect(Sukuyo.kind(steps: 0) == .origin)
        #expect(Sukuyo.kind(steps: 9) == .echo)
        #expect(Sukuyo.kind(steps: 18) == .seed)
        let eight: [DayKind] = [.bloom, .ebb, .ease, .edge, .ripen, .breaking, .friend, .kin]
        for round in 0..<3 {
            for (i, kind) in eight.enumerated() { #expect(Sukuyo.kind(steps: round * 9 + i + 1) == kind) }
        }
        #expect(Sukuyo.steps(from: .granary, to: .cluster) == 1)
        #expect(Sukuyo.steps(from: .cluster, to: .granary) == 26)
        #expect(Mansion.granary.advanced(by: 1) == .cluster)
    }
}

@Suite struct GuardianTests {
    @Test func everyBranchHasAGuardian() {
        let lib = GuardianLibrary.shared
        #expect(lib.guardians.count == 8)
        #expect(lib.guardian(for: .tiger).key == "akasagarbha")
        #expect(lib.guardian(for: .rat).key == "sahasrabhuja")
        #expect(lib.guardian(for: .rooster).key == "acala")
        #expect(lib.guardian(for: .pig).key == "amitabha")
        for g in lib.guardians {
            #expect(g.sampleVows.count == 2)
            #expect(!g.bijaDevanagari.isEmpty)
        }
    }
}

@Suite struct StoreTests {
    private func makeStore() -> (AppStore, UserDefaults) {
        let name = "sb.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (AppStore(defaults: defaults), defaults)
    }

    @Test func oneVowNoHistory() {
        let (store, defaults) = makeStore()
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        store.clock = { now }
        store.sealVow("  I begin with what is in my hands.  ")
        #expect(store.vow == "I begin with what is in my hands.")
        #expect(store.keptTonight)
        #expect(store.dustAmount == 0)

        now.addTimeInterval(26 * 3600)
        #expect(!store.keptTonight)
        #expect(store.dustAmount == 0)                              // one night away leaves no dust

        store.keepVow(spoken: "Said no to the extra project.")
        #expect(store.vow == "I begin with what is in my hands.")   // words never alter the vow
        #expect(store.lastSpoken == "Said no to the extra project.")

        now.addTimeInterval(24 * 3600)
        store.keepVow(spoken: "Quieter today.")
        #expect(store.lastSpoken == "Quieter today.")               // overwritten, not appended

        // survives a relaunch
        let reopened = AppStore(defaults: defaults)
        #expect(reopened.vow == store.vow)
        #expect(reopened.lastSpoken == "Quieter today.")

        store.releaseVow()
        #expect(!store.hasVow)
        #expect(store.lastSpoken.isEmpty)
        #expect(AppStore(defaults: defaults).vow.isEmpty)
    }

    /// A store whose clock and time zone are fixed: 21:00 UTC on 7 Dec 2026.
    private func makeNightStore() -> (AppStore, (TimeInterval) -> Void) {
        let (store, _) = makeStore()
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        store.calendar = utc
        let start = utc.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 21))!
        final class Box { var now: Date; init(_ d: Date) { now = d } }
        let box = Box(start)
        store.clock = { box.now }
        return (store, { hoursFromStart in box.now = start.addingTimeInterval(hoursFromStart * 3600) })
    }

    @Test func theBookOpensOnlyForItsKeeper() {
        let (store, defaults) = makeStore()
        #expect(!store.signedIn)
        store.signIn(id: "keeper-a", name: " Maya ")
        #expect(store.signedIn && store.keeperName == "Maya")
        // Signed in survives a relaunch.
        #expect(AppStore(defaults: defaults).signedIn)

        // Closing the book keeps what is in it for the same person.
        store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
        store.sealVow("I will begin with what is in my hands.")
        store.signOut()
        #expect(!store.signedIn && !AppStore(defaults: defaults).signedIn)
        store.signIn(id: "keeper-a")
        #expect(store.hasVow && store.birth != nil && store.keeperName == "Maya")
    }

    @Test func aDifferentKeeperStartsFromABlankBook() {
        let (store, _) = makeStore()
        store.signIn(id: "keeper-a")
        store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
        store.sealVow("I will begin with what is in my hands.")
        store.finishOnboarding()
        store.signOut()
        store.signIn(id: "keeper-b")
        #expect(!store.hasVow && store.birth == nil && !store.onboarded)
    }

    @Test func erasingLeavesNothingBehind() {
        let (store, defaults) = makeStore()
        store.signIn(id: "keeper-a", name: "Maya")
        store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
        store.sealVow("I will begin with what is in my hands.")
        store.eraseEverything()
        let again = AppStore(defaults: defaults)
        #expect(!again.signedIn && again.keeperName.isEmpty && !again.hasVow && again.birth == nil)
    }

    @Test func aPaperBurnsOnceAndOnlyForward() {
        let (store, at) = makeNightStore()
        store.wardDraft = "The reply I keep rehearsing"
        store.burnWard(to: 0.4)
        store.burnWard(to: 0.25)                // a paper never un-burns
        #expect(store.wardBurn == 0.4)
        #expect(!store.wardSetDown)

        store.finishWard()
        #expect(store.wardSetDown)
        #expect(store.wardDraft.isEmpty && store.wardBurn == 0)

        store.newWardPaper()                    // a second paper the same night
        #expect(!store.wardSetDown)

        store.finishWard()
        at(8)                                   // 05:00, the next ritual day
        #expect(!store.wardSetDown)
    }

    @Test func anUnburnedPaperDoesNotOutliveTheNight() {
        let (store, at) = makeNightStore()
        store.wardDraft = "Someone else's mood"
        store.burnWard(to: 0.5)
        at(6)                                   // 03:00, still the same night
        #expect(store.wardDraft == "Someone else's mood" && store.wardBurn == 0.5)
        at(8)                                   // 05:00
        #expect(store.wardDraft.isEmpty && store.wardBurn == 0)
        store.wardDraft = "A new thing"         // a fresh paper starts whole
        #expect(store.wardBurn == 0)
    }

    @Test func wardWordsAreKeptToAFewAndNeverStored() {
        let (store, defaults) = makeStore()
        store.wardDraft = String(repeating: "worry ", count: 40)
        #expect(store.wardDraft.count == AppStore.wardLimit)
        store.wardDraft = "the thing I cannot say"
        store.burnWard(to: 0.3)
        store.finishWard()
        let saved = defaults.dictionaryRepresentation().filter { $0.key.hasPrefix("sb.") }
        #expect(!saved.values.contains { "\($0)".contains("cannot say") })
        #expect(!saved.keys.contains { $0.lowercased().contains("ward") })
    }

    @Test func theNightRunsPastMidnight() {
        let (store, at) = makeNightStore()
        at(2 + 50.0 / 60)                       // 23:50
        store.sealVow("I begin with what is in my hands.")
        #expect(store.keptTonight)
        #expect(store.isEvening)

        at(3 + 10.0 / 60)                       // 00:10, the same night
        #expect(store.keptTonight)
        #expect(store.dustCleared)
        #expect(store.dustAmount == 0)

        at(6.5)                                 // 03:30, still the same night
        #expect(store.keptTonight)

        at(7.25)                                // 04:15: a new ritual day
        #expect(!store.keptTonight)
        #expect(store.dustCleared)              // the vow waits again; the card is still clean

        at(17)                                  // 14:00 the next afternoon
        #expect(!store.isEvening)
    }

    @Test func aClockSetBackDoesNotLoseTonight() {
        let (store, at) = makeNightStore()
        store.sealVow("I begin with what is in my hands.")
        at(-30)                                 // the clock jumps a day and more into the past
        #expect(store.keptTonight)
        #expect(store.dustAmount == 0)
    }

    @Test func dustSettlesOnlyAfterDaysAway() {
        let (store, at) = makeNightStore()
        #expect(store.dustAmount == 0)          // never dusty before the first visit
        store.visitSanctuary()

        at(24)                                  // the next night
        #expect(store.dustCleared)
        at(48)                                  // a night was missed
        #expect(store.dustCleared)
        store.visitSanctuary()                  // looking in counts as tending

        at(48 + 72)                             // three days after that visit
        #expect(store.daysAway == 3)
        #expect(!store.dustCleared)
        let light = store.dustAmount
        #expect(light > 0 && light < 0.5)
        store.visitSanctuary()                  // looking at a dusty card does not clean it
        #expect(!store.dustCleared)

        at(48 + 24 * 6)
        #expect(store.dustAmount > light)       // it deepens with the days
        at(48 + 24 * 60)
        #expect(store.dustAmount <= 0.8)        // and never hides the Guardian entirely

        store.markDustCleared()                 // one wipe sets it right
        #expect(store.dustCleared)
        at(48 + 24 * 61)
        #expect(store.dustCleared)
    }

    @Test func tendingIsRememberedAcrossLaunches() {
        let (store, defaults) = makeStore()
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        store.clock = { now }
        store.visitSanctuary()
        now.addTimeInterval(5 * 86400)
        let reopened = AppStore(defaults: defaults)
        reopened.clock = { now }
        #expect(!reopened.dustCleared)
    }

    @Test func aSealedVowCanBeReworded() {
        let (store, defaults) = makeStore()
        store.sealVow("I begin with what is in my hands.")
        #expect(store.keptTonight)
        store.reviseVow("  I begin with what is in my hands, gently.  ")
        #expect(store.vow == "I begin with what is in my hands, gently.")
        #expect(store.keptTonight)              // rewording does not undo tonight
        #expect(AppStore(defaults: defaults).vow == store.vow)
        store.reviseVow("   ")
        #expect(store.vow == "I begin with what is in my hands, gently.")   // an empty rewording changes nothing
    }

    @Test func lettingAVowGoLeavesTheCardClean() {
        let (store, defaults) = makeStore()
        store.sealVow("I begin with what is in my hands.")
        // a relaunch later the same night: only what was persisted is known
        let reopened = AppStore(defaults: defaults)
        #expect(reopened.dustCleared)
        reopened.releaseVow()
        #expect(!reopened.hasVow)
        #expect(reopened.dustCleared)
        #expect(reopened.dustAmount == 0)
    }

    @Test func rolloverIsTheNextFourInTheMorning() {
        let (store, at) = makeNightStore()
        let first = store.nextRollover
        #expect(first.timeIntervalSince(store.clock()) == 7 * 3600)     // 21:00 -> 04:00
        at(6)                                                           // 03:00
        #expect(store.nextRollover == first)
        at(7.5)                                                         // 04:30
        #expect(store.nextRollover.timeIntervalSince(first) == 24 * 3600)
    }

    @Test func aSilentKeepingShowsNoWordsForTonight() {
        let (store, at) = makeNightStore()
        store.sealVow("I begin with what is in my hands.")
        at(24)
        store.spokenDraft = "typed, waiting"
        store.keepVow(spoken: "Said no to the extra project.")
        #expect(store.spokenTonight == "Said no to the extra project.")
        #expect(store.spokenDraft.isEmpty)

        at(48)
        #expect(store.spokenTonight.isEmpty)                            // before keeping
        store.keepVow(spoken: "   ")
        #expect(store.keptTonight)
        #expect(store.spokenTonight.isEmpty)                            // kept in silence
        #expect(store.lastSpoken == "Said no to the extra project.")    // still the last thing said
    }

    @Test func aDraftSurvivesUntilItIsSealed() {
        let (store, _) = makeNightStore()
        store.draft = "I begin with what is in my hands."
        #expect(!store.hasVow)
        store.sealVow(store.draft)
        #expect(store.draft.isEmpty)
        #expect(store.hasVow)
    }

    @Test func vowsAreCutAtAWordNotMidWord() {
        #expect(AppStore.fitVow("  I   begin\nwith what is in my hands. ") == ("I begin with what is in my hands.", false))

        let long = Array(repeating: "tomorrow", count: 20).joined(separator: " ")      // 179 characters
        let fitted = AppStore.fitVow(long)
        #expect(fitted.shortened)
        #expect(fitted.text.count <= AppStore.vowLimit)
        #expect(fitted.text.hasSuffix("tomorrow"))
        #expect(!fitted.text.hasSuffix(" "))

        let oneWord = String(repeating: "a", count: 200)
        #expect(AppStore.fitVow(oneWord).text.count == AppStore.vowLimit)

        let (store, _) = makeNightStore()
        store.sealVow(long)
        #expect(store.vow == fitted.text)
    }

    @Test func civilDatesAreGregorianWhateverTheDeviceCalendar() {
        let moment = Date(timeIntervalSince1970: 1_796_677_200)        // 7 Dec 2026, 21:00 UTC
        for id in [Calendar.Identifier.buddhist, .japanese, .islamicUmmAlQura, .hebrew, .gregorian] {
            var cal = Calendar(identifier: id)
            cal.timeZone = TimeZone(identifier: "UTC")!
            #expect(CivilDate(moment, calendar: cal) == CivilDate(year: 2026, month: 12, day: 7))
        }
        var tokyo = Calendar(identifier: .japanese)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        #expect(CivilDate(moment, calendar: tokyo) == CivilDate(year: 2026, month: 12, day: 8))
    }

    @Test func safetyCheckCatchesHowPeopleActuallyType() {
        for text in ["i dont want to live anymore", "I DON'T WANT TO BE HERE ANYMORE", "sometimes i wanna die",
                     "I wish I was dead.", "thinking about ending it all", "I might kill my self",
                     "want to   die", "better off without me", "I dot want to live like this", "i don want to live",
                     "I do not want to wake up tomorrow", "I no longer want to live", "I can't go on, don't want to exist", "I keep cutting myself", "feeling suicidal tonight"] {
            #expect(SafetyCheck.flags(text), "should flag: \(text)")
        }
        for text in ["I'm going to dye my hair", "going to die my hair blue", "I nearly died laughing — die laughing, really",
                     "Watched Suicide Squad", "I will let the old habit die out slowly", "Deadlines are killing me",
                     "I want to live more slowly", "I do want to live well", "I want to wake up earlier", ""] {
            #expect(!SafetyCheck.flags(text), "should not flag: \(text)")
        }
    }

    @Test func safetyCheckFlagsOnlyCrisisLanguage() {
        #expect(SafetyCheck.flags("Some nights I want to die"))
        #expect(SafetyCheck.flags("I don’t want to live like this"))
        #expect(!SafetyCheck.flags("I release perfection and begin with what is in my hands."))
        #expect(!SafetyCheck.flags("I will let the old habit die out slowly"))
    }
}

@Suite struct DustTests {
    @Test func wipingClearsTheCard() throws {
        let size = CGSize(width: 312, height: 416)
        let field = try #require(DustField(size: size, amount: 0.9))
        #expect(field.clarity() == 0)
        #expect(!field.isClear)

        // one stroke is not enough
        field.wipe(from: CGPoint(x: 20, y: 60), to: CGPoint(x: 290, y: 60))
        let afterOne = field.clarity()
        #expect(afterOne > 0 && afterOne < DustField.clearThreshold)

        // back-and-forth strokes down the card are
        for y in stride(from: 30.0, through: 400.0, by: 45.0) {
            field.wipe(from: CGPoint(x: 10, y: y), to: CGPoint(x: 300, y: y))
        }
        #expect(field.clarity() > afterOne)
        #expect(field.isClear)
        #expect(field.makeImage() != nil)
    }
}

@Suite struct CompassTests {
    private static let animals = Set(Branch.allCases.map { $0.name.lowercased() })

    /// True if the text names one of the twelve zodiac animals.
    private func namesAnAnimal(_ text: String) -> Bool {
        !Self.animals.isDisjoint(with: text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init))
    }

    /// The reading is written for someone who knows they have a sign and
    /// nothing else: no almanac vocabulary and no zodiac animal may reach the
    /// screen. It speaks to "you" of "your" mansion, which the chart shows.
    @Test func readingsSpeakOfMansionsNotMechanics() {
        let jargon = ["branch", "stem", "lodge", "ben ming", "natal", "tai sui", "sukuy"]
        for natal in Mansion.allCases {
            for steps in 0..<27 {
                let today = DayReading(natal: natal, day: natal.advanced(by: steps), steps: steps, kind: Sukuyo.kind(steps: steps))
                let reading = today.reading
                #expect(!reading.title.isEmpty && reading.text.count > 60)
                #expect(reading.text.contains("moon") && reading.text.lowercased().contains("your"))
                #expect(today.wardQuestion.hasSuffix("?") && today.wardQuestion.count < 48)
                for text in [reading.title, reading.text, today.wardQuestion] {
                    #expect(!jargon.contains { text.lowercased().contains($0) })
                    #expect(!namesAnAnimal(text))
                }
                if steps > 0 { #expect(reading.text.contains(today.day.plainName)) }
            }
        }
    }

    @Test func everyMansionHasItsPortraitAndItsStars() {
        #expect(Mansion.allCases.count == 27)
        #expect(Set(Mansion.allCases.map(\.mark)).count == 27)
        #expect(Set(Mansion.allCases.map(\.name)).count == 27)
        for mansion in Mansion.allCases {
            #expect(mansion.name.hasPrefix("The ") && mansion.plainName.hasPrefix("the "))
            // The mark is Sanskrit. No Chinese character is drawn anywhere.
            #expect(!mansion.mark.isEmpty && mansion.mark.unicodeScalars.allSatisfy { (0x0900...0x097F).contains($0.value) })
            #expect(!mansion.essence.isEmpty && mansion.essence.count <= 30)
            #expect(mansion.portrait.count > 80 && mansion.portrait.count < 170)
            for text in [mansion.name, mansion.stars, mansion.essence, mansion.portrait] { #expect(!namesAnAnimal(text)) }
            let portrait = DayReading(natal: mansion, day: mansion, steps: 0, kind: .origin).portrait
            #expect(portrait.title == mansion.name && portrait.text.contains(mansion.stars))
            // its figure: at least two stars, all inside the slot
            let stars = MansionFigure.strokes(mansion).flatMap { $0 }
            #expect(stars.count >= 2)
            #expect(stars.allSatisfy { abs($0.x) <= 1 && abs($0.y) <= 1 })
        }
        #expect(CompassArt.disc != nil && CompassArt.band != nil)
    }

    @Test func theSignIsShownFirstOnlyOnce() {
        let name = "sb.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = AppStore(defaults: defaults)
        #expect(!store.metSign)
        store.meetSign()
        #expect(AppStore(defaults: defaults).metSign)
        store.resetEverything()
        #expect(!AppStore(defaults: defaults).metSign)
    }
}

/// The evening reminder: one line a night at the keeper's hour, never on a
/// night already kept, and nothing at all for a closed book.
@Suite struct ReminderTests {
    private final class Clock { var now: Date; init(_ d: Date) { now = d } }

    private func makeStore(at hour: Int) -> (AppStore, UserDefaults, Clock) {
        let name = "sb.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = AppStore(defaults: defaults)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        store.calendar = utc
        let clock = Clock(utc.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour))!)
        store.clock = { clock.now }
        store.signIn(id: "test")
        store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
        store.finishOnboarding()
        return (store, defaults, clock)
    }

    @Test func nothingUntilAsked() {
        let (store, _, _) = makeStore(at: 20)
        #expect(store.eveningNotes().isEmpty)
    }

    @Test func oneANightAtTheChosenHour() {
        let (store, _, _) = makeStore(at: 20)
        store.setReminder(ReminderTime(hour: 21, minute: 30))
        let notes = store.eveningNotes()
        #expect(notes.count == AppStore.reminderHorizon)
        #expect(notes.first?.id == "evening-2026-12-07")
        #expect(store.calendar.component(.hour, from: notes[0].fire) == 21)
        #expect(store.calendar.component(.minute, from: notes[0].fire) == 30)
        #expect(Set(notes.map(\.id)).count == notes.count)
        let tonight = Sukuyo.reading(birth: CivilDate(year: 1998, month: 3, day: 15), on: CivilDate(year: 2026, month: 12, day: 7))
        #expect(notes[0].title == "Tonight: \(tonight.kind.title)")
        #expect(notes[0].body.hasPrefix("The moon is"))
    }

    @Test func notTonightOnceItIsPastOrKept() {
        let (late, _, _) = makeStore(at: 22)
        late.setReminder(.usual)
        #expect(late.eveningNotes().first?.id == "evening-2026-12-08")

        let (kept, _, _) = makeStore(at: 19)
        kept.setReminder(.usual)
        #expect(kept.eveningNotes().first?.id == "evening-2026-12-07")
        kept.sealVow("I let the day be finished.")
        #expect(kept.eveningNotes().first?.id == "evening-2026-12-08")
    }

    @Test func aClosedBookIsSilent() {
        let (store, _, _) = makeStore(at: 20)
        store.setReminder(.usual)
        store.signOut()
        #expect(store.eveningNotes().isEmpty)
    }

    @Test func theHourIsRememberedAndErased() {
        let (store, defaults, _) = makeStore(at: 20)
        store.setReminder(ReminderTime(hour: 22, minute: 15))
        #expect(AppStore(defaults: defaults).reminder == ReminderTime(hour: 22, minute: 15))
        store.eraseEverything()
        #expect(store.reminder == nil)
        #expect(AppStore(defaults: defaults).reminder == nil)
    }
}
