// The phone file as the web writes it (architecture.md 3.11, critic R3): `stillburn.v1` shaped by main.js, lamp.js
// and reading.js compose, so a walk seed or an oracle localStorage dump reads into PhoneState. A lamp without `local`
// gets one, which the file store then keeps; `mark: null`, `mark.day: null` and `when.night: null` (no day or kind)
// decode; `special` is a sentence and `between` an object. FilePhoneStore moves an unreadable file aside rather than
// overwrite it, and leaves a newer build's file alone.

import Foundation
import Testing
@testable import StillburnFlow
import StillburnRules
import StillburnTestSupport
import StillburnWire

/// A reading as reading.js compose writes it, with main.js's plan, matter and mark; `fields` replaces its keys
/// (JSON fragments). The words are placeholders: only the shape matters here.
private func webReading(_ fields: [String: String] = [:]) -> String {
    var r: [(String, String)] = [
        ("sealedDay", #""2026-12-10""#), ("dateLabel", #""December 10""#), ("line", #""Her line, as she confirmed it.""#),
        ("lot", #"{"number":46,"upper":2,"lower":5,"moving":3,"lines":[1,0,1,1,0,0],"grade":"tight","name":"Lot","poem":["One.","Two."],"gradeName":"Tight","clause":"A clause."}"#),
        ("block", #""hiddenHand""#), ("blockName", #""The hidden hand on your project""#),
        ("verdict", #"["The block's line.","Why now.","The model's line."]"#), ("special", "null"), ("still", "false"),
        ("loosen", #"{"night":5,"kind":"ease"}"#), ("loosenText", #""It loosens on the fifth night.""#),
        ("when", "null"), ("between", "null"), ("remedy", #""burn""#), ("foretold", "null"),
        ("guardianLine", #""The guardian's word.""#), ("bija", #""bija""#), ("byChart", #""By your chart.""#),
        ("door", #""work""#), ("shadow", #""above""#), ("source", #""model""#),
        ("plan", #"{"route":"knot","act":null,"occasion":false,"occasionInDays":null}"#), ("matter", #""his name on my work""#),
        ("mark", "null"),
    ]
    for (k, v) in fields {
        if let i = r.firstIndex(where: { $0.0 == k }) { r[i].1 = v } else { r.append((k, v)) }
    }
    return "{" + r.filter { $0.1 != "<absent>" }.map { "\"\($0.0)\":\($0.1)" }.joined(separator: ",") + "}"
}

/// `stillburn.v1` after lamp.js firstLamp: warm, chart, invited, the lamp (no `local`), and the past.
private func webPhone(reading: String = webReading(), lamp extra: String = "") -> String {
    #"{"warm":{"bucket":"even","ms":4120,"object":"lamp","first":"key","switched":true},"chart":{"birth":"1994-03-02","natal":11,"guardian":"acala"},"invited":true,"lamp":{"id":"6f1c2a9e-3b7d-4c55-9a20-8d1e0f4b7c11","night":1,"lastDay":"2026-12-10","lastAt":1765420200000,"reading":"#
        + reading + extra + #"},"past":[{"day":"2026-11-20","outcome":"returned"},{"day":"2026-10-02","outcome":"lapsed"}]}"#
}

private func decode(_ json: String) throws -> PhoneState {
    try JSONDecoder().decode(PhoneState.self, from: Data(json.utf8))
}

private func folder() throws -> URL {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent("phone-" + UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
}

// MARK: Web-shaped JSON

@Test func aWebShapedPhoneDecodesWholeAndALampWithoutLocalGetsOne() throws {
    let s = try decode(webPhone())
    #expect(s.v == 1 && s.invited == true)
    #expect(s.warm == Warm(bucket: .even, ms: 4120, object: .lamp, first: .key, switched: true))
    #expect(s.chart == Chart(birth: DayKey("1994-03-02")!, natal: 11, guardian: .acala))
    let lamp = try #require(s.lamp)
    #expect(lamp.id == "6f1c2a9e-3b7d-4c55-9a20-8d1e0f4b7c11" && lamp.night == 1 && lamp.lastAt == 1_765_420_200_000)
    #expect(lamp.vow == nil && lamp.reading.lot.number == 46 && lamp.reading.verdict.count == 3)
    #expect(lamp.reading.plan == .plain && lamp.reading.matter == "his name on my work")
    #expect(s.past == [PastLamp(day: DayKey("2026-11-20")!, outcome: .returned), PastLamp(day: DayKey("2026-10-02")!, outcome: .lapsed)])
    // Each decode of a file without `local` gives the lamp a fresh one; the file store then keeps it (below).
    #expect(try decode(webPhone()).lamp?.local != lamp.local)
    // What this build writes reads back the same.
    #expect(try JSONDecoder().decode(PhoneState.self, from: JSONEncoder().encode(s)) == s)
}

@Test func nullMarksNightsAndDaysDecode() throws {
    // markOf gave no mark: `mark: null`.
    #expect(try decode(webPhone()).lamp?.reading.mark == nil)
    // A mark without a date: `mark.day: null`.
    let undated = try decode(webPhone(reading: webReading(["mark": #"{"label":"The day you walk in","day":null}"#])))
    #expect(undated.lamp?.reading.mark == ReadingMark(label: "The day you walk in", day: nil))
    // actNight with no night from the stars: `night: null`, and no day or kind at all.
    let when = #"{"act":"speak","night":null,"meta":"When to speak","lines":["The stars give no night for it."]}"#
    let plan = #"{"route":"when","act":"speak","occasion":false,"occasionInDays":null}"#
    let none = try decode(webPhone(reading: webReading(["when": when, "plan": plan])))
    let w = try #require(none.lamp?.reading.when)
    #expect(w == ReadingWhen(act: .speak, night: nil, day: nil, kind: nil, meta: "When to speak", lines: ["The stars give no night for it."]))
    #expect(none.lamp?.reading.plan == Plan(route: .when, act: .speak, occasion: false, occasionInDays: nil))
    // And the night the stars chose, with its mark.
    let chosen = #"{"act":"mend","night":3,"day":"2026-12-12","kind":"bloom","meta":"When to mend","lines":["On the third night.","Keep off the fourth."]}"#
    let dated = try decode(webPhone(reading: webReading(["when": chosen, "mark": #"{"label":"The third night","day":"2026-12-12"}"#]),
                                    lamp: #","vow":"yes""#))
    #expect(dated.lamp?.reading.when?.night == 3 && dated.lamp?.reading.when?.kind == .bloom)
    #expect(dated.lamp?.reading.mark?.day == DayKey("2026-12-12") && dated.lamp?.vow == "yes")
}

@Test func aSpecialSentenceAndABetweenObjectDecode() throws {
    let special = "Tonight is a diamond night: what is cut now stays cut."
    let between = #"{"x":"friend","y":"echo","meta":"Between you","lines":["Where it falls.","How to stand in it."]}"#
    let s = try decode(webPhone(reading: webReading([
        "special": "\"\(special)\"", "between": between, "foretold": #""The lamp you took foretold this.""#,
        "plan": #"{"route":"between","act":null,"occasion":true,"occasionInDays":4}"#,
    ])))
    let r = try #require(s.lamp?.reading)
    #expect(r.special == special)
    #expect(r.between == ReadingBetween(x: .friend, y: .echo, meta: "Between you", lines: ["Where it falls.", "How to stand in it."]))
    #expect(r.foretold == "The lamp you took foretold this.")
    #expect(r.plan == Plan(route: .between, act: nil, occasion: true, occasionInDays: 4))
}

@Test func olderAndPartialShapesDecode() throws {
    // A reading from before plan and matter were kept; a lamp lit while the server missed it (`id: null`); an outcome
    // this build does not know; no `v`.
    let s = try decode(webPhone(reading: webReading(["plan": "<absent>", "matter": "<absent>", "mark": "<absent>"]))
        .replacingOccurrences(of: #""id":"6f1c2a9e-3b7d-4c55-9a20-8d1e0f4b7c11""#, with: #""id":null"#)
        .replacingOccurrences(of: #""outcome":"lapsed""#, with: #""outcome":"forgotten""#))
    #expect(s.v == 1)
    #expect(s.lamp?.id == nil && s.lamp?.reading.plan == .plain && s.lamp?.reading.matter == nil && s.lamp?.reading.mark == nil)
    #expect(s.past?.last?.outcome == .unknown)
    // Before the first lamp: only the warm-up and the chart.
    let early = try decode(#"{"warm":{"bucket":"flash","ms":800,"object":"paper","switched":false},"chart":{"birth":"2001-07-30","natal":0,"guardian":"vairocana"}}"#)
    #expect(early.warm?.first == nil && early.lamp == nil && early.past == nil && early.invited == nil)
    #expect(try decode("{}") == PhoneState())
}

// MARK: Walk seeds and oracle dumps

/// Every walk's `phone`, when it is a state, and every `stillburn.v1` value kept anywhere under Walks/ (an oracle
/// localStorage dump, as a JSON string or an object), decodes: B's seeds and the oracle's dumps.
@Test func everyWalkSeedAndOracleDumpDecodes() throws {
    let root = Walk.directory
    let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
        .compactMap { $0 as? URL }.filter { $0.pathExtension == "json" } ?? []
    #expect(!files.isEmpty, "the walk folder is found")
    func states(in value: Any, key: String?) -> [Any] {
        if key == "stillburn.v1" { return [value] }
        if let d = value as? [String: Any] { return d.flatMap { states(in: $0.value, key: $0.key) } }
        if let a = value as? [Any] { return a.flatMap { states(in: $0, key: nil) } }
        return []
    }
    for file in files {
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file), options: [.fragmentsAllowed])
        var found: [Any] = []
        if file.deletingLastPathComponent().lastPathComponent == "walks", let phone = (json as? [String: Any])?["phone"],
           !(phone is String) {
            found.append(phone)
        }
        found += states(in: json, key: nil)
        for value in found {
            let data = try (value as? String).map { Data($0.utf8) } ?? JSONSerialization.data(withJSONObject: value)
            let s = try JSONDecoder().decode(PhoneState.self, from: data)
            #expect(try JSONDecoder().decode(PhoneState.self, from: JSONEncoder().encode(s)) == s, "\(file.lastPathComponent)")
        }
    }
    // Every walk file also loads as a whole, its phone included.
    for walk in try Walk.all() { _ = walk.initialPhone }
}

// MARK: FilePhoneStore

@Test func theFileStoreKeepsALampsLocalAndWritesWhatItReads() throws {
    let dir = try folder()
    let file = dir.appendingPathComponent("phone.json")
    try Data(webPhone().utf8).write(to: file)
    let store = FilePhoneStore(directory: dir)
    let local = try #require(store.get().lamp?.local)
    store.set { $0.invited = true }
    #expect(ProtectedFile.isExcludedFromBackup(file))
    let again = FilePhoneStore(directory: dir).get()
    #expect(again.lamp?.local == local, "the local id given at the first read is kept in the file")
    #expect(again == store.get())
    #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("phone.unreadable.json").path))
    store.clear()
    #expect(!FileManager.default.fileExists(atPath: file.path) && store.get() == PhoneState())
    #expect(FilePhoneStore(directory: dir).get() == PhoneState(), "a missing file reads as empty")
    #expect(!FileManager.default.fileExists(atPath: file.path), "and reading creates nothing")
}

@Test func anUnreadableFileIsMovedAsideNeverOverwritten() throws {
    let dir = try folder()
    let file = dir.appendingPathComponent("phone.json")
    let aside = dir.appendingPathComponent("phone.unreadable.json")
    // A lamp this build cannot read (a block it does not know): reading it as empty must not lose it.
    let first = Data(webPhone(reading: webReading(["block": #""aBlockFromLater""#])).utf8)
    try first.write(to: file)
    let store = FilePhoneStore(directory: dir)
    #expect(store.get() == PhoneState())
    #expect(!FileManager.default.fileExists(atPath: file.path))
    #expect(try Data(contentsOf: aside) == first && ProtectedFile.isExcludedFromBackup(aside))
    store.set { $0.invited = true }
    #expect(FilePhoneStore(directory: dir).get().invited == true)
    #expect(try Data(contentsOf: aside) == first, "the next write goes to phone.json; the file set aside is untouched")
    // A second unreadable file is kept beside the first, which is never overwritten.
    let second = Data("{not json".utf8)
    try second.write(to: file)
    #expect(FilePhoneStore(directory: dir).get() == PhoneState())
    #expect(try Data(contentsOf: aside) == first)
    #expect(try Data(contentsOf: dir.appendingPathComponent("phone.unreadable.2.json")) == second)
}

@Test func aNewerBuildsFileReadsAsEmptyAndIsLeftAlone() throws {
    let dir = try folder()
    let file = dir.appendingPathComponent("phone.json")
    let newer = Data(#"{"v":2,"chart":{"birth":"1994-03-02","natal":11,"guardian":"acala"},"aKeyFromLater":true}"#.utf8)
    try newer.write(to: file)
    let store = FilePhoneStore(directory: dir)
    #expect(store.get() == PhoneState() && store.readOnly)
    store.set { $0.invited = true }
    #expect(try Data(contentsOf: file) == newer, "never overwritten by this build")
    #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("phone.unreadable.json").path))
    store.clear()
    #expect(!store.readOnly && !FileManager.default.fileExists(atPath: file.path), "Erase everything removes it")
}

/// main.js and home.js (51d7779) keep the main screen's keys: the day she was last there and the dust left on the card,
/// whether she has cleared thick dust, whether the main screen has been shown, the full moon's flowers' day, and a
/// deliberate start over. A web-shaped file with them reads, and they are written back under the web's names.
@Test func theMainScreensKeysReadAndWriteAsTheWebsDo() throws {
    let web = #"{"chart":{"birth":"1994-03-02","natal":11,"guardian":"acala"},"invited":true,"seen":"2026-12-10","dust":2,"dustLearned":true,"homeSeen":true,"flowersDay":"2026-12-24","fresh":true}"#
    let s = try JSONDecoder().decode(PhoneState.self, from: Data(web.utf8))
    #expect(s.seen == DayKey("2026-12-10") && s.dust == 2 && s.dustLearned == true && s.homeSeen == true)
    #expect(s.flowersDay == DayKey("2026-12-24") && s.fresh == true)
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys]
    let back = String(decoding: try enc.encode(s), as: UTF8.self)
    for key in [#""seen":"2026-12-10""#, #""dust":2"#, #""dustLearned":true"#, #""homeSeen":true"#, #""flowersDay":"2026-12-24""#, #""fresh":true"#] {
        #expect(back.contains(key), "\(key)")
    }
    // A file from before them has none, and writes none.
    let old = try JSONDecoder().decode(PhoneState.self, from: Data(#"{"invited":true}"#.utf8))
    #expect(old.seen == nil && old.dust == nil && old.homeSeen == nil && old.fresh == nil)
    #expect(!String(decoding: try enc.encode(old), as: UTF8.self).contains("seen"))
}
