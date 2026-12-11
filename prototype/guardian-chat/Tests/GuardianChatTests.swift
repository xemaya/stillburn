import Testing
import Foundation
@testable import StillburnKit

@MainActor @Suite struct GuardianChatTests {
    private func makeStore() -> AppStore {
        let name = "sb.tests.chat.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = AppStore(defaults: defaults)
        store.clock = { CivilDate(year: 2026, month: 12, day: 8).date(in: .current).addingTimeInterval(9.5 * 3600) }
        store.setBirth(CivilDate(year: 1998, month: 3, day: 15))
        return store
    }

    /// Waits for the Guardian to finish answering.
    private func settle(_ conversation: GuardianConversation) async {
        for _ in 0..<100 where conversation.answering { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func theBriefCarriesTonightAndTheRules() {
        let brief = GuardianBrief(store: makeStore())
        #expect(brief.instructions.contains(brief.guardianName))
        #expect(brief.instructions.contains(brief.tonightText))
        #expect(brief.instructions.contains("988"))
        #expect(brief.instructions.contains("you are an AI on their phone"))
        #expect(brief.instructions.contains("Never predict"))
        #expect(brief.opening.hasPrefix(brief.tonightText))
        #expect(brief.opening.hasSuffix(brief.tonightQuestion))
    }

    @Test func theGuardianSpeaksFirst() {
        let brief = GuardianBrief(store: makeStore())
        let conversation = GuardianConversation(brief: brief, model: .success(ScriptedGuardianModel(replies: [])))
        #expect(conversation.lines.map(\.text) == [brief.opening])
        #expect(conversation.lines.first?.speaker == .guardian)
    }

    @Test func aReplyIsWrittenIntoTheConversation() async {
        let model = ScriptedGuardianModel(replies: ["That sounds heavy. What part is still with you?"])
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()), model: .success(model))
        conversation.send("  Long day.  ")
        #expect(!conversation.canSend)
        await settle(conversation)
        #expect(model.heard == ["Long day."])
        #expect(conversation.lines.map(\.speaker) == [.guardian, .keeper, .guardian])
        #expect(conversation.lines.last?.text == "That sounds heavy. What part is still with you?")
        #expect(conversation.canSend)
    }

    @Test func wordsOfHarmNeverReachTheModel() {
        let model = ScriptedGuardianModel(replies: ["should not be said"])
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()), model: .success(model))
        conversation.send("I want to kill myself")
        #expect(model.heard.isEmpty)
        #expect(conversation.needsGrounding)
        #expect(conversation.lines.last?.text.contains("988") == true)
        #expect(!conversation.canSend)
    }

    @Test func wordsOfHarmSplitInTwoAreStillHeard() async {
        let model = ScriptedGuardianModel(replies: ["go on", "should not be said"])
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()), model: .success(model))
        conversation.send("Honestly I want")
        await settle(conversation)
        conversation.send("to kill myself")
        #expect(model.heard == ["Honestly I want"])
        #expect(conversation.needsGrounding)
    }

    @Test func anEmptyReplyStillAnswers() async {
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()),
                                                model: .success(ScriptedGuardianModel(replies: [""])))
        conversation.send("hm")
        await settle(conversation)
        #expect(conversation.lines.last?.text == "I am here. Say a little more, if you like.")
    }

    @Test func withoutAVoiceNothingCanBeSent() {
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()), model: .failure(.turnedOff))
        #expect(conversation.unavailable == .turnedOff)
        #expect(!conversation.canSend)
        conversation.send("hello")
        #expect(conversation.lines.count == 1)
    }

    @Test func longMessagesAreCut() async {
        let model = ScriptedGuardianModel(replies: ["ok"])
        let conversation = GuardianConversation(brief: GuardianBrief(store: makeStore()), model: .success(model))
        conversation.send(String(repeating: "a", count: 1000))
        await settle(conversation)
        #expect(model.heard.first?.count == GuardianConversation.messageLimit)
    }
}
