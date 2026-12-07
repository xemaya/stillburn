import Foundation
import CoreGraphics
import ImageIO

public struct Guardian: Codable, Identifiable, Equatable, Sendable {
    public let key: String
    public let zodiacSigns: [String]
    public let metaHeader: String
    public let frontDevanagari: String
    public let bijaDevanagari: String
    public let bijaIast: String
    public let name: String
    public let epithet: String
    public let psychologicalMirror: String
    public let heartMantra: String
    public let sampleVows: [String]
    public let iconography: String

    public var id: String { key }

    /// "OX & TIGER" from "NATAL GUARDIAN · OX & TIGER".
    public var signsLabel: String {
        metaHeader.replacingOccurrences(of: "NATAL GUARDIAN · ", with: "")
    }
}

/// The eight Natal Guardians, read once from the bundled `guardians.json`.
public final class GuardianLibrary: @unchecked Sendable {
    public static let shared = GuardianLibrary()

    public let guardians: [Guardian]
    private let byBranch: [String: String]
    private let plates: [String: CGImage]

    private struct File: Codable {
        let zodiacBranchMapping: [String: String]
        let guardians: [Guardian]
    }

    init() {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let url = Bundle.module.url(forResource: "guardians", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? decoder.decode(File.self, from: data) else {
            // The app is nothing without its eight Guardians; a build that
            // ships without them should fail at once, not at first use.
            fatalError("guardians.json is missing or malformed")
        }
        guardians = file.guardians
        // Keys of the mapping are plain names ("Rat"); snake-case conversion leaves them alone.
        byBranch = file.zodiacBranchMapping
        plates = Self.loadPlates(file.guardians)
    }

    public func guardian(for branch: Branch) -> Guardian {
        let key = byBranch[branch.name]
        return guardians.first { $0.key == key } ?? guardians[0]
    }

    public func index(of guardian: Guardian) -> Int {
        guardians.firstIndex(of: guardian) ?? 0
    }

    /// The commissioned woodblock plate for a Guardian, if one has been added to
    /// `Resources/` as `<key>.jpg` or `<key>.png`. Nil means: draw the placeholder.
    public func plate(for guardian: Guardian) -> CGImage? {
        plates[guardian.key]
    }

    /// Decoded once: a card redraws many times a second while it is wiped or turned.
    private static func loadPlates(_ guardians: [Guardian]) -> [String: CGImage] {
        var found: [String: CGImage] = [:]
        for guardian in guardians {
            for ext in ["jpg", "jpeg", "png"] {
                if let url = Bundle.module.url(forResource: guardian.key, withExtension: ext),
                   let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                   let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                    found[guardian.key] = image
                    break
                }
            }
        }
        return found
    }
}

/// The one onboarding question: where the user is held right now.
public enum Held: String, CaseIterable, Codable, Sendable {
    case hesitation, depletion, restless

    public var line: String {
        switch self {
        case .hesitation: return "Hesitating before something that matters"
        case .depletion: return "Worn thin by what others need"
        case .restless: return "Restless, and tired of it"
        }
    }
}
