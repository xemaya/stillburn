// The seven nights (A; architecture.md 3.3). S0 stub: the value types.

import Foundation

public struct Loosen: Codable, Equatable, Sendable {
    public let night: Int
    public let kind: Kind
    public init(night: Int, kind: Kind) { self.night = night; self.kind = kind }
}

public struct LampNight: Codable, Equatable, Sendable {
    public let night: Int
    public let date: DayKey
    public let kind: Kind
    public let still: Bool
    public init(night: Int, date: DayKey, kind: Kind, still: Bool) { self.night = night; self.date = date; self.kind = kind; self.still = still }
}

public struct ActPick: Codable, Equatable, Sendable {
    public let night: Int
    public let date: DayKey
    public let kind: Kind
    public let still: Bool
    public let best: Bool
    public let keepOff: [LampNight]
    public init(night: Int, date: DayKey, kind: Kind, still: Bool, best: Bool, keepOff: [LampNight]) {
        self.night = night; self.date = date; self.kind = kind; self.still = still; self.best = best; self.keepOff = keepOff
    }
}

public struct TonightInput: Codable, Equatable, Sendable {
    public var natal: Int
    public var sealed: DayKey
    public var today: DayKey
    public var loosen: Int
    public var actDay: DayKey?
    public var markDay: DayKey?
    public init(natal: Int, sealed: DayKey, today: DayKey, loosen: Int, actDay: DayKey? = nil, markDay: DayKey? = nil) {
        self.natal = natal; self.sealed = sealed; self.today = today; self.loosen = loosen; self.actDay = actDay; self.markDay = markDay
    }
}

public struct Tonight: Codable, Equatable, Sendable {
    public let night: Int
    public let kind: Kind
    public let still: Bool
    public let special: Special?
    public let gives: Bool
    public let phase: Phase
    public let act: Bool
    public let actEve: Bool
    public let markToday: Bool
    public let markEve: Bool
    public init(night: Int, kind: Kind, still: Bool, special: Special?, gives: Bool, phase: Phase, act: Bool, actEve: Bool,
                markToday: Bool, markEve: Bool) {
        self.night = night; self.kind = kind; self.still = still; self.special = special; self.gives = gives; self.phase = phase
        self.act = act; self.actEve = actEve; self.markToday = markToday; self.markEve = markEve
    }
}
