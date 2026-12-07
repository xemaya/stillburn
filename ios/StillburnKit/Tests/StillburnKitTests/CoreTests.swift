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

    @Test func dayBranchMatchesKnownDays() {
        #expect(Almanac.dayBranch(for: CivilDate(year: 2000, month: 1, day: 1)) == .horse)
        #expect(Almanac.dayBranch(for: CivilDate(year: 2024, month: 2, day: 10)) == .dragon)
    }

    @Test func lodgeIsLockedToTheWeekday() {
        // Horn (index 0) always falls on a Thursday; 10 Dec 2026 is a Thursday.
        let lodge = Almanac.dayLodge(for: CivilDate(year: 2026, month: 12, day: 10))
        #expect(lodge % 7 == 0)
    }

    @Test func relationsCoverTheTraditionalPairs() {
        #expect(Almanac.relation(natal: .tiger, day: .tiger) == .same)
        #expect(Almanac.relation(natal: .tiger, day: .monkey) == .clash)
        #expect(Almanac.relation(natal: .tiger, day: .pig) == .accord)
        #expect(Almanac.relation(natal: .tiger, day: .horse) == .trine)
        #expect(Almanac.relation(natal: .tiger, day: .dog) == .trine)
        #expect(Almanac.relation(natal: .tiger, day: .snake) == .harm)
        #expect(Almanac.relation(natal: .tiger, day: .rabbit) == .still)
        // every branch has exactly one clash and one accord
        for n in Branch.allCases {
            let all = Branch.allCases.map { Almanac.relation(natal: n, day: $0) }
            #expect(all.filter { $0 == .clash }.count == 1)
            #expect(all.filter { $0 == .accord }.count == 1)
            #expect(all.filter { $0 == .trine }.count == 2)
            #expect(all.filter { $0 == .harm }.count == 1)
        }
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
        #expect(store.dustAmount > 0.5)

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
        #expect(!store.dustCleared)
        #expect(store.dustAmount > 0)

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

    @Test func dustStaysWipedForTheNightOnly() {
        let (store, at) = makeNightStore()
        #expect(!store.dustCleared)
        store.markDustCleared()
        #expect(store.dustCleared)
        #expect(!store.keptTonight)
        at(5)                                   // 02:00
        #expect(store.dustCleared)
        at(8)                                   // 05:00
        #expect(!store.dustCleared)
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
    /// The reading is written for someone who knows their sign and nothing
    /// else: no almanac vocabulary may reach the screen.
    @Test func readingsSpeakOfSignsNotMechanics() {
        let jargon = ["branch", "stem", "lodge", "ben ming", "natal", "tai sui"]
        for natal in Branch.allCases {
            for day in Branch.allCases {
                let today = DayReading(natal: natal, day: day, lodge: 0, relation: Almanac.relation(natal: natal, day: day))
                let reading = today.reading
                #expect(!reading.title.isEmpty && reading.text.count > 40)
                #expect(today.wardQuestion.hasSuffix("?") && today.wardQuestion.count < 48)
                #expect(!jargon.contains { today.wardQuestion.lowercased().contains($0) })
                #expect(!jargon.contains { reading.text.lowercased().contains($0) })
                if today.relation != .still { #expect(reading.text.contains(natal.name)) }
            }
        }
    }

    @Test func everySignHasItsRubbing() {
        for branch in Branch.allCases { #expect(CompassArt.roundel(branch) != nil) }
        #expect(CompassArt.disc != nil && CompassArt.band != nil)
    }
}
