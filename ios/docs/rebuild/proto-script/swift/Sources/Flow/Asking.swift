import Foundation

// Words the two scripts need (generated from copy.js / rules.js in the real package).
public enum W {
    public static let DOORS = ["work", "love", "family", "myself"]
    public static let DOOR_NAMES = ["work": "Work", "love": "Love", "family": "Family", "myself": "Myself"]
    public static let SHADOWS: [String: [Card]] = [
        "work": [.init(key: "above", label: "One above you"), .init(key: "beside", label: "One beside you"),
                 .init(key: "within", label: "The one within"), .init(key: "season", label: "No one. The season")],
        "love": [.init(key: "wontchoose", label: "One who won't choose"), .init(key: "left", label: "One who left"),
                 .init(key: "between", label: "One between you"), .init(key: "within", label: "The one within")],
    ]
    public enum ASK {
        public static let bring = "Bring me what weighs on you."
        public static let hit = "I thought so."
        public static let miss = "Not that one, then. That one can wait. This one first."
        public static let shadow = "There's a shadow on it. Which one?"
    }
    public static let SHADOW_LINES = [
        "love/left": "Someone gone, and a door still open.",
        "work/beside": "Two tigers, one bowl.",
    ]
}

/// What the scripts may call besides the stage. The real one is StillburnAPI + PhoneStore.
@MainActor
public protocol Events: AnyObject { func event(_ name: String, _ props: [String: String]) }

@MainActor
public final class Flow {
    public let stage: Stage
    public let api: Events
    public init(stage: Stage, api: Events) { self.stage = stage; self.api = api }

    func keepingEntry(_ el: Screen) { stage.add(el, .corner) }

    // js: asking.js#doors
    public func doors(_ guess: String, note: String? = nil) async throws -> String {
        let el = try await stage.screen()
        keepingEntry(el)
        let v = stage.say(el, W.ASK.bring)
        let row = stage.add(el, .doors(W.DOORS.map { DoorButton(key: $0, label: W.DOOR_NAMES[$0]!, lit: $0 == guess) }))
        let said = note.map { stage.add(el, .note($0, plain: true)) }
        try await v.done
        stage.set(row, .on)
        stage.set(said, .on)
        let door = try await stage.choose(row)
        row.picked = door
        stage.set(row, .chosen)
        api.event("door", ["door": door, "hit": "\(door == guess)"])
        try await stage.vanish(v.item, said, ms: 400)
        let r = stage.say(el, door == guess ? W.ASK.hit : W.ASK.miss, style: "voice small", before: row)
        try await r.done
        try await stage.wait(900)
        return door
    }

    // js: asking.js#shadows
    public func shadows(_ door: String) async throws -> String {
        let el = try await stage.screen(.top)
        stage.add(el, .meta(W.DOOR_NAMES[door]!))
        let v = stage.say(el, W.ASK.shadow, style: "voice small")
        let list = stage.add(el, .cards(W.SHADOWS[door]!))
        try await v.done
        stage.set(list, .on)
        let key = try await stage.choose(list)
        list.picked = key
        stage.set(list, .chosen)
        api.event("shadow", ["door": door, "shadow": key])
        try await stage.vanish(v.item, ms: 400)
        list.hidden = Set(list.content.values.filter { $0 != key })
        let line = stage.say(el, W.SHADOW_LINES["\(door)/\(key)"]!)
        try await line.done
        try await stage.tap(el, delay: 1600)
        return key
    }

    /// reading.js#turnAndRead, the concurrent part only: the request runs while the sky turns,
    /// then whichever comes first of the answer and a 16 s deadline.
    public func readingRace(latency: Double, clock: StageClock) async throws -> String {
        let asked = stage.spawn { () async throws -> String in
            try await clock.sleep(until: clock.now + latency)
            return "slots"
        }
        try await stage.wait(5200)          // the sky turning
        let r = try await stage.value(of: asked, within: 16000) ?? "offline"
        stage.log("reading \(r)")
        return r
    }
}
