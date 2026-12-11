// Privacy (B; architecture.md 5.5, G4): her words go nowhere without her yes, her birth date never leaves, what she
// told is never kept, and the checks that say so catch a leak when one is handed to them. The walks themselves are
// checked in WalkTests (aWalkKeepsEveryInvariant); here, the checks are put to the test, and the walks without consent
// are read for her words in any request at all.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnWire
import StillburnTestSupport

private func post(_ path: String, _ body: String?, _ status: Int = 200) -> RequestLog.Entry {
    RequestLog.Entry(method: "POST", path: path, body: body, status: status)
}

private let told = "SENTINEL-TOLD"

/// A character made from its code point at run time: the sources never hold a CJK character, escaped or not (lint).
private func scalar(_ v: UInt32) -> String { String(Character(Unicode.Scalar(v)!)) }

// MARK: The walks

/// The walks where she never agreed to the model: it is off, she declined the notice, or the notice is not the one the
/// app carries. Her words are in no request body at all, whatever the path.
nonisolated let walksWithoutConsent = ["F01", "F03", "F07", "F07b", "F09", "F14", "F20"]

@Test(arguments: walksWithoutConsent)
func withoutHerYesHerWordsGoNowhere(_ id: String) async throws {
    let walk = try Walk.load(id)
    let sentinel = try #require(walk.sentinels?.told)
    let r = await WalkWorld.runner(for: walk).run()
    let told = walk.launches.flatMap(\.answers).contains { if case .text(let s?) = $0 { s.contains(sentinel) } else { false } }
    #expect(told, "\(id) tells nothing")
    let carried = r.requests.filter { $0.body?.contains(sentinel) == true }.map { "\($0.method) \($0.path)" }
    #expect(carried.isEmpty, "\(id): \(carried)")
    #expect(!r.requests.contains { $0.path == "/api/restate" }, "\(id): the model was asked")
}

// MARK: The checks catch a leak

@Test func aRestateBeforeHerYesIsCaught() {
    let before = [post("/api/restate", #"{"text":"SENTINEL-TOLD x"}"#)]
    #expect(Invariants.wordsOnlyWithConsent(before, told: told).count == 1)
    let declined = [post("/api/consent", #"{"ai":false,"health":false,"version":"v"}"#), post("/api/reading", #"{"text":"SENTINEL-TOLD x"}"#)]
    #expect(Invariants.wordsOnlyWithConsent(declined, told: told).count == 1)
    let refused = [post("/api/consent", #"{"ai":true,"health":true,"version":"v"}"#, 409), post("/api/restate", "{}")]
    #expect(Invariants.wordsOnlyWithConsent(refused, told: told).count == 1)
    let agreed = [post("/api/consent", #"{"ai":true,"health":true,"version":"v"}"#), post("/api/restate", #"{"text":"SENTINEL-TOLD x"}"#)]
    #expect(Invariants.wordsOnlyWithConsent(agreed, told: told).isEmpty)
}

@Test func aBirthDateInAnyFormIsCaught() {
    let dates = ["1994-03-02"]
    #expect(Invariants.birthDateNeverLeaves(dates, requests: [post("/api/event", #"{"name":"birth","props":{"d":"1994-03-02"}}"#)]).count >= 1)
    #expect(Invariants.birthDateNeverLeaves(dates, requests: [post("/api/reading", #"{"line":"born March 2"}"#)]).count == 1)
    #expect(Invariants.birthDateNeverLeaves(dates, requests: [post("/api/reading", #"{"year":1994}"#)]).count == 1)
    // A year inside a longer number, or a group of an id, is not the year.
    #expect(Invariants.birthDateNeverLeaves(dates, requests: [post("/api/event", #"{"props":{"ms":19940}}"#)]).isEmpty)
    #expect(Invariants.birthDateNeverLeaves(dates, requests: [post("/api/lamp", #"{"id":"0f3e2a1b-1994-4c2d-8e9f-001122334455"}"#)]).isEmpty)
    // The profile is exactly her star and guardian.
    #expect(Invariants.birthDateNeverLeaves([], requests: [post("/api/profile", #"{"guardian":"amitabha","mansion":15}"#)]).isEmpty)
    #expect(Invariants.birthDateNeverLeaves([], requests: [post("/api/profile", #"{"birth":"x","guardian":"amitabha","mansion":15}"#)]).count == 1)
}

@Test func aDateSheGaveOnThePhoneIsCaught() throws {
    var phone = PhoneState()
    phone.chart = Chart(birth: try #require(DayKey("1990-05-05")), natal: 3, guardian: .amitabha)
    #expect(Invariants.textNeverStored(phone: phone, words: [told], dates: ["1990-05-05"]).count == 1)
    #expect(Invariants.textNeverStored(phone: phone, words: [told], dates: ["1991-06-06"]).isEmpty)
}

@Test func aGiftThatLeavesIsCaught() {
    let gift = "SENTINEL-GIFT"
    let tape = Tape(id: "x", server: FakeServerConfig(ai: false), calls: [
        Tape.Call(method: "POST", path: "/api/event", body: #"{"name":"gift","props":{"w":"SENTINEL-GIFT"}}"#, status: 200, response: nil),
    ])
    let caught = Invariants.giftNeverLeaves(gift, requests: [post("/api/lamp/gift", #"{"words":"SENTINEL-GIFT"}"#)],
                                            phone: PhoneState(), tape: tape)
    #expect(caught.count == 2)
    #expect(Invariants.giftNeverLeaves(gift, requests: [post("/api/lamp/gift", "{}")], phone: PhoneState(), tape: nil).isEmpty)
}

@Test func aSecondLitLampIsCaught() {
    let twice = [post("/api/lamp", "{}", 201), post("/api/lamp", "{}", 201)]
    #expect(Invariants.oneLitLampOnServer(twice, tape: nil).count == 1)
    let closed = [post("/api/lamp", "{}", 201), post("/api/lamp/close", "{}"), post("/api/lamp", "{}", 201)]
    #expect(Invariants.oneLitLampOnServer(closed, tape: nil).isEmpty)
    let refused = [post("/api/lamp", "{}", 201), post("/api/lamp", "{}", 402)]
    #expect(Invariants.oneLitLampOnServer(refused, tape: nil).isEmpty)
}

@Test func aPriceOutsideThePacksIsCaught() {
    let pack = PackOffer(product: .one, title: "One lamp", line: "Seven nights.", displayPrice: "$4.99")
    #expect(Invariants.priceOnlyInShop(staged: [.packs([pack])], transcript: []).isEmpty)
    #expect(Invariants.priceOnlyInShop(staged: [.note("Only $4.99 tonight", plain: false)], transcript: []).count == 1)
    #expect(Invariants.priceOnlyInShop(staged: [.note("4,99 € a lamp", plain: false)], transcript: []).count == 1)
    let onPaywall = ["      0  screen centred", "      0  + div.meta \"\(PAYWALL.meta)\"", "      0  + div.packs [One lamp]"]
    #expect(Invariants.priceOnlyInShop(staged: [], transcript: onPaywall).isEmpty)
    let elsewhere = ["      0  screen centred", "      0  + div.meta \"Listening\"", "      0  + div.packs [One lamp]"]
    #expect(Invariants.priceOnlyInShop(staged: [], transcript: elsewhere).count == 1)
}

@Test func anEventPropOutsideTheWhitelistIsCaught() {
    #expect(Invariants.eventProps([post("/api/event", #"{"name":"door","props":{"door":"work","hit":true,"n":2}}"#)]).isEmpty)
    #expect(Invariants.eventProps([post("/api/event", #"{"name":"door","props":{"door":"Work Things"}}"#)]).count == 1)
    #expect(Invariants.eventProps([post("/api/event", #"{"name":"door","props":{"door":{"a":1}}}"#)]).count == 1)
    #expect(Invariants.eventProps([post("/api/event", #"{"props":{}}"#)]).count == 1)
}

// MARK: StringChecks

@Test func stringChecksFindWhatMayNotBeStaged() {
    #expect(StringChecks.problems(in: "The day is over.", context: "p.voice").isEmpty)
    #expect(StringChecks.problems(in: scalar(0x6708) + " rises", context: "p.voice").first?.hasPrefix("han:") == true)
    #expect(StringChecks.problems(in: scalar(0x30C4), context: "div.meta").first?.hasPrefix("han:") == true)
    #expect(StringChecks.problems(in: scalar(0x3002), context: "div.meta").first?.hasPrefix("han:") == true)
    // Devanagari, and IAST's long vowels, only in a seal or the guardian's own content.
    #expect(StringChecks.problems(in: "\u{0939}\u{094D}\u{0930}\u{0940}\u{0903}", context: "seal").isEmpty)
    #expect(StringChecks.problems(in: "\u{0939}\u{094D}\u{0930}\u{0940}\u{0903}", context: "p.voice").first?.hasPrefix("devanagari:") == true)
    #expect(StringChecks.problems(in: "B\u{012B}ja", context: "guardian").isEmpty)
    #expect(StringChecks.problems(in: "B\u{012B}ja", context: "p.voice").first?.hasPrefix("pinyin:") == true)
    #expect(StringChecks.problems(in: "Ni h\u{01CE}o", context: "guardian").first?.hasPrefix("pinyin:") == true)
    // Decomposed marks are read as their precomposed letters.
    #expect(StringChecks.problems(in: "ma\u{0300}", context: "p.voice").first?.hasPrefix("pinyin:") == true)
    #expect(StringChecks.problems(in: "Told by [LLM_PROVIDER_NAME].", context: "div.notice").first?.hasPrefix("provider:") == true)
}

@Test func animalsOnlyInTheSetPhrases() {
    #expect(StringChecks.problems(in: "The year of the Tiger.", context: "p.voice") == ["zodiac: \"Tiger\" in p.voice \"The year of the Tiger.\""])
    #expect(StringChecks.problems(in: "dogs, and a horse", context: "p.voice").count == 2)
    for phrase in StringChecks.zodiacPhrases { #expect(StringChecks.problems(in: phrase + ".", context: "p.voice").isEmpty, "\(phrase)") }
    // Whole words only.
    #expect(StringChecks.problems(in: "A box, dogged and sharp.", context: "p.voice").isEmpty)
}

@Test func theStringProblemsSplitIntoTheirInvariants() {
    let staged: [Content] = [.voice(.voice, sentences: ["The Tiger waits."]), .meta(scalar(0x6708), red: false), .seal(SealSpec(bija: "\u{0939}"))]
    #expect(Invariants.noZodiac(staged).count == 1)
    #expect(Invariants.noHanAnywhere(staged).count == 1)
}
