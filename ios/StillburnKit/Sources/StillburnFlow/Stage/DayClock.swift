// Wall-clock time the rules see (JS `new Date()`); architecture.md 3.7. Pace never touches it.

import Foundation

public protocol DayClock: AnyObject {
    func now() -> Date
    var zone: TimeZone { get }
}

/// The phone's own date and zone.
public final class SystemDayClock: DayClock {
    public init() {}
    public func now() -> Date { Date() }
    public var zone: TimeZone { TimeZone.current }
}

#if DEBUG
/// DEBUG time travel (design-script 3.10): whole nights forward, optionally at a set local time.
/// The Release build must not contain this name (ios/test.sh --release-check greps the binary for it).
nonisolated public struct TimeTravel: Sendable, Equatable {
    public var days: Int
    public var at: DateComponents?
    public init(days: Int = 0, at: DateComponents? = nil) { self.days = days; self.at = at }
}

/// A day clock moved by `travel`: `days` calendar days in the base clock's zone, then, with `at`, that hour and
/// minute of the day reached.
public final class ShiftedDayClock: DayClock {
    private let base: DayClock
    public var travel = TimeTravel()
    public init(base: DayClock) { self.base = base }
    public var zone: TimeZone { base.zone }
    public func now() -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = base.zone
        let real = base.now()
        guard let moved = cal.date(byAdding: .day, value: travel.days, to: real) else { return real }
        guard let at = travel.at else { return moved }
        var c = cal.dateComponents([.year, .month, .day], from: moved)
        c.hour = at.hour ?? 0
        c.minute = at.minute ?? 0
        c.second = at.second ?? 0
        return cal.date(from: c) ?? moved
    }
}
#endif
