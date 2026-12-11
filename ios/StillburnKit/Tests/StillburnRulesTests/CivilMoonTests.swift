// The night of an instant in a zone, the local clock, the door guessed from the hour, the arrival line and its meta
// (civil.json, eleven zones, one test each), and the moon (moon.json).

import Foundation
import Testing
@testable import StillburnRules

/// The eleven zones of civil.json (architecture.md 4.2): DST both ways, the half and quarter hours, the date line.
let civilZones = ["America/Los_Angeles", "America/New_York", "America/St_Johns", "Asia/Kolkata", "Australia/Lord_Howe",
                  "Australia/Sydney", "Europe/Dublin", "Europe/London", "Pacific/Auckland", "Pacific/Chatham", "UTC"]

@Test func civilZonesAndRows() throws {
    let zones = try fixture("civil")["zones"].object
    #expect(zones.keys.sorted() == civilZones)
    #expect(zones.values.reduce(0) { $0 + $1.array.count } == 5_767)
}

/// One zone of civil.json. The zone is passed in; the process zone is never changed.
@Test(arguments: civilZones) func civilNight(zone name: String) throws {
    let f = try fixture("civil")
    let arrival = f["arrival"].array.map { $0.string! }
    let rows = f["zones"][name].array
    var misses = Misses("civil nights, clocks, doors and arrival lines in \(name)")
    let zone = try #require(TimeZone(identifier: name))
    for r in rows {
        let at = instant(r[0].string!)
        let night = Civil.night(of: at, in: zone)
        let clock = Civil.clock(of: at, in: zone)
        let line = arrivalLine(hour: clock.hour, weekday: clock.weekday, holiday: Rules.holidayOf(night), fullMoon: Rules.isFullMoon(at))
        let meta = arrivalMeta(hour: clock.hour, minute: clock.minute, weekday: clock.weekday, phase: Rules.moonPhase(at))
        let index = arrival.firstIndex { $0.unicodeScalars.elementsEqual(line.unicodeScalars) } ?? -1
        let got: JSON = .array([r[0], .string(Rules.dayKey(night)), .number(Double(clock.hour)), .number(Double(clock.minute)),
                                .number(Double(clock.weekday)), .string(Rules.guessDoor(at, in: zone).rawValue), .number(Double(index)),
                                .string(meta)])
        misses.same(got, r, "\(name) \(r[0])")
    }
    misses.expectNone(atLeast: 287)
}

@Test func civilBoundary() throws {
    let ny = try #require(TimeZone(identifier: "America/New_York"))
    // 03:59 local is still the night before; 04:00 is the new night.
    #expect(Civil.night(of: instant("2026-12-10T08:59:59.999Z"), in: ny) == DayKey(y: 2026, m: 12, d: 9))
    #expect(Civil.night(of: instant("2026-12-10T09:00:00.000Z"), in: ny) == DayKey(y: 2026, m: 12, d: 10))
    #expect(Civil.night(of: instant("2026-12-10T09:00:00.000Z"), in: ny, boundaryHour: 0) == DayKey(y: 2026, m: 12, d: 10))
}

@Test func moon() throws {
    let f = try fixture("moon")
    var misses = Misses("moonAge, moonPhase, isFullMoon")
    var exact = 0
    for r in f["rows"].array {
        let at = instant(r[0].string!)
        let age = Rules.moonAge(at)
        if age == r[1].number! { exact += 1 }
        misses.check(abs(age - r[1].number!) <= 1e-9 && Rules.moonPhase(at) == r[2].string! && Rules.isFullMoon(at) == r[3].bool!,
                     "\(r): \(age) \(Rules.moonPhase(at))")
    }
    misses.expectNone(atLeast: 2_192)
    #expect(exact == misses.rows, "moonAge equal to the bit on \(exact) of \(misses.rows) rows")
}
