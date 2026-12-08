import Foundation

/// A time of day for the evening reminder, on the phone's own clock.
public struct ReminderTime: Equatable, Hashable, Sendable {
    public let hour: Int
    public let minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(23, max(0, hour))
        self.minute = min(59, max(0, minute))
    }

    /// What a new reminder is set to: nine in the evening.
    public static let usual = ReminderTime(hour: 21, minute: 0)

    init?(stored: String) {
        let parts = stored.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        self.init(hour: parts[0], minute: parts[1])
    }

    var stored: String { String(format: "%02d:%02d", hour, minute) }

    /// "9:00 PM", as the reader's phone writes times.
    public var label: String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour, minute: minute)) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

/// One evening's reminder: when it comes, and what it says.
public struct EveningNote: Equatable, Sendable {
    /// Stable for the evening it belongs to, so rescheduling replaces it.
    public let id: String
    public let fire: Date
    public let title: String
    public let body: String

    public static let idPrefix = "evening-"
}

public extension AppStore {
    /// How many evenings are laid out ahead. Each opening of the book lays them
    /// out again, so a keeper who stays away a month is not written to again
    /// until they come back. Nothing nags.
    static let reminderHorizon = 30

    /// The reminders the coming evenings should bring: one a night at the
    /// keeper's chosen time, naming that night and where the moon is. None on
    /// a night already kept, none in the past, none for a closed book.
    func eveningNotes(days: Int = AppStore.reminderHorizon) -> [EveningNote] {
        guard signedIn, onboarded, let reminder, let birth else { return [] }
        let current = clock()
        let start = calendar.startOfDay(for: current)
        var notes: [EveningNote] = []
        for offset in 0...days {
            guard notes.count < days,
                  let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let fire = calendar.date(bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: day),
                  fire > current else { continue }
            if keptTonight, isSameRitualDay(fire, current) { continue }
            let date = CivilDate(fire, calendar: calendar)
            let reading = Sukuyo.reading(birth: birth, on: date)
            notes.append(EveningNote(id: EveningNote.idPrefix + String(format: "%04d-%02d-%02d", date.year, date.month, date.day),
                                     fire: fire,
                                     title: "Tonight: \(reading.kind.title)",
                                     body: reading.moonLine))
        }
        return notes
    }
}
