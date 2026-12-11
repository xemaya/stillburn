import Foundation
import StillburnKit

// Prints, as JSON, what the Guardian's voice is given on one evening for a few
// birth dates: the written opening and the model's instructions. A developer
// tool for trying the voice against a model off the phone; nothing here ships.
//
//     swift run GuardianBriefs > briefs.json

let births = [CivilDate(year: 1998, month: 3, day: 15), CivilDate(year: 2001, month: 7, day: 2),
              CivilDate(year: 1996, month: 11, day: 23), CivilDate(year: 2003, month: 1, day: 9)]
let evening = ISO8601DateFormatter().date(from: "2026-12-08T21:30:00Z")!

var out: [[String: String]] = []
for birth in births {
    let name = "sb.briefs.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    let store = AppStore(defaults: defaults)
    store.clock = { evening }
    store.setBirth(birth)
    let brief = GuardianBrief(store: store)
    out.append(["guardian": brief.guardianName, "sign": brief.signName,
                "opening": brief.opening, "instructions": brief.instructions])
    defaults.removePersistentDomain(forName: name)
}
let data = try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
print(String(decoding: data, as: UTF8.self))
