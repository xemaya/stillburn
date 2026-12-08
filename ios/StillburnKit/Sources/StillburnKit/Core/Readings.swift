import Foundation

/// What the Compass says about a day: a name for it and two sentences.
///
/// Written for someone who knows they have a sign and nothing else. The first
/// sentence says where the moon is and how far that is from the reader's own
/// mansion, which the chart shows; the second says how to stand in the day.
/// Neither says what will happen. PLACEHOLDER COPY: the final set is several
/// readings per kind of day, written and reviewed before launch.
public struct Reading: Equatable, Sendable {
    public let title: String
    public let text: String
}

public extension DayReading {
    private static let counts = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
                                 "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
                                 "eighteen", "nineteen", "twenty", "twenty-one", "twenty-two", "twenty-three",
                                 "twenty-four", "twenty-five", "twenty-six"]

    /// "four mansions on from yours".
    var distance: String {
        "\(Self.counts[steps]) mansion\(steps == 1 ? "" : "s") on from yours"
    }

    /// Where the moon is, in one sentence.
    private var sky: String { "The moon is in \(day.plainName), \(distance)." }

    /// The reading's first sentence alone: where the moon is, and how far that
    /// is from the reader's own mansion. The evening reminder says this much.
    var moonLine: String {
        switch kind {
        case .origin: return "The moon is back in \(natal.plainName), your own mansion."
        default: return "The moon is in \(day.plainName), \(distance)."
        }
    }

    var reading: Reading {
        let stance: String
        switch kind {
        case .origin:
            return Reading(title: kind.title,
                           text: "The moon is back in \(natal.plainName), your own mansion. Keep the day small and begin nothing new: you are closer to the surface than usual.")
        case .echo:
            return Reading(title: kind.title,
                           text: "The moon is in \(day.plainName), nine mansions on from yours: the house of what you have already done. Finish what is owed, and ask nothing back today.")
        case .seed:
            return Reading(title: kind.title,
                           text: "The moon is in \(day.plainName), eighteen mansions on from yours: the house of what you have not yet begun. Plan, and force nothing.")
        case .bloom: stance = "The day opens toward you. Say the thing, ask for the thing, begin."
        case .ebb: stance = "Your tide is out. If you are slow today, it is the day and not you: do less, and rest without guilt."
        case .ease: stance = "The ground is steady under you. A good day to move, to travel, or to settle something left open."
        case .edge: stance = "The day is bright and unsteady. Enjoy the company, and risk nothing you could not stand to lose."
        case .ripen: stance = "Patient work lands today. Study, build, and finish one thing properly."
        case .breaking: stance = "Things come apart easily today. Begin nothing and sign nothing; it is a good day to end what is already over."
        case .friend: stance = "The day is easy between people. Reach for someone you have been meaning to."
        case .kin: stance = "The day favours those who are already yours. Ask for help, and let yourself be looked after."
        }
        return Reading(title: kind.title, text: sky + " " + stance)
    }

    /// The one question the paper asks. It follows from the day's reading, so
    /// the two read as one thought. PLACEHOLDER COPY.
    var wardQuestion: String {
        switch kind {
        case .origin: return "What came too close today?"
        case .bloom: return "What nearly stopped you today?"
        case .ebb: return "What wore you down today?"
        case .ease: return "What have you left unsettled?"
        case .edge: return "What are you afraid of losing?"
        case .ripen: return "What kept pulling you from the work?"
        case .breaking: return "What is already over?"
        case .friend: return "What did you leave unsaid?"
        case .kin: return "What have you been carrying alone?"
        case .echo: return "What keeps coming back?"
        case .seed: return "What has kept you from beginning?"
        }
    }

    /// Who the reader is, by the mansion they were born under: where it is in
    /// the sky, then the portrait.
    var portrait: Reading {
        Reading(title: natal.name,
                text: "The old East read the moon, not the sun: twenty-seven mansions along its road. You were born with the moon in \(natal.plainName): \(natal.stars). \(natal.portrait)")
    }
}
