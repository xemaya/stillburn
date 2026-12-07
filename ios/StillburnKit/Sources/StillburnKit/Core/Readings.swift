import Foundation

/// What the Compass says about a day: a two-word title and two sentences.
///
/// Written for someone who knows their sign and nothing else. The almanac
/// relation picks the reading; the copy only ever speaks of "your sign" and
/// the animal whose day it is. PLACEHOLDER COPY: the final set is four
/// readings per relation, written and reviewed before launch.
public struct Reading: Equatable, Sendable {
    public let title: String
    public let text: String
}

public extension DayReading {
    /// The one question the Ward's paper asks. It follows from the day's
    /// reading, so the two screens read as one thought. PLACEHOLDER COPY.
    var wardQuestion: String {
        switch relation {
        case .same: return "What came too close today?"
        case .clash: return "What did you brace against today?"
        case .accord: return "What have you been carrying alone?"
        case .trine: return "What has kept you from beginning?"
        case .harm: return "What small thing is still stinging?"
        case .still: return "What are you still carrying from today?"
        }
    }

    var reading: Reading {
        let mine = natal.name, todays = day.name
        switch relation {
        case .same:
            return Reading(title: "Return",
                           text: "The wheel has come round to the \(mine). Today is your own sign’s day: you may feel more seen than usual, so move gently.")
        case .clash:
            return Reading(title: "Clash",
                           text: "The \(todays) stands straight across the wheel from the \(mine). Expect friction today. You do not have to win any of it.")
        case .accord:
            return Reading(title: "Accord",
                           text: "The \(todays) is the \(mine)’s quiet ally, and today is its day. Help comes from one person, not many. Let it.")
        case .trine:
            return Reading(title: "Tailwind",
                           text: "The \(todays) runs with the \(mine), and the day leans your way. Begin the thing you have been circling.")
        case .harm:
            return Reading(title: "Undertow",
                           text: "The \(todays) pulls at the \(mine) from under the surface. If something small stings today, it is the day and not you.")
        case .still:
            return Reading(title: "Still Air",
                           text: "The day neither helps nor hinders. What moves today moves because you moved it.")
        }
    }
}
