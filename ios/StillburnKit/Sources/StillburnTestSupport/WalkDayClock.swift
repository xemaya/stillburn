// The walk's wall clock (architecture.md 3.13, 5.2): day time = start + the real time the stage has run
// (stage ms x pace factor, as the web oracle's virtual Date) + every advance.

import Foundation
import StillburnFlow

public final class WalkDayClock: DayClock {
    public let zone: TimeZone
    private let start: Date
    private let clock: StageClock
    private var offset: TimeInterval = 0

    public init(start: Date, zone: TimeZone, clock: StageClock) {
        self.start = start
        self.zone = zone
        self.clock = clock
    }

    public func now() -> Date {
        start.addingTimeInterval(clock.now * clock.pace.factor / 1000 + offset)
    }

    /// `days` calendar days forward in the walk's zone, then, with `at`, to that hour and minute of the day reached.
    public func advance(days: Int, at: DateComponents?) {
        let cal = calendar
        let current = now()
        guard var target = cal.date(byAdding: .day, value: days, to: current) else { return }
        if let at {
            var c = cal.dateComponents([.year, .month, .day], from: target)
            c.hour = at.hour ?? 0
            c.minute = at.minute ?? 0
            c.second = at.second ?? 0
            target = cal.date(from: c) ?? target
        }
        offset += target.timeIntervalSince(current)
    }

    /// The walk's `tick`: to the next time the local clock shows `at` (later today, or tomorrow) (S0).
    public func tick(to at: DateComponents) {
        let cal = calendar
        let current = now()
        var c = cal.dateComponents([.year, .month, .day], from: current)
        c.hour = at.hour ?? 0
        c.minute = at.minute ?? 0
        c.second = at.second ?? 0
        guard var target = cal.date(from: c) else { return }
        if target <= current, let next = cal.date(byAdding: .day, value: 1, to: target) { target = next }
        offset += target.timeIntervalSince(current)
    }

    /// "HH:mm" -> hour and minute.
    public static func time(_ s: String) -> DateComponents? {
        let p = s.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return DateComponents(hour: h, minute: m)
    }

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }
}
