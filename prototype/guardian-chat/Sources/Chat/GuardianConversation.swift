import Foundation
import Observation

/// One evening's conversation with the Guardian. PROTOTYPE.
///
/// Every message is read by `SafetyCheck` before the model sees it. A message
/// that flags is never sent: the conversation stops and the grounding view
/// opens instead, with a line from the book rather than from the model.
/// Nothing here is stored; the conversation ends with the app.
@MainActor @Observable
public final class GuardianConversation {
    public struct Line: Identifiable, Equatable, Sendable {
        public enum Speaker: Sendable { case guardian, keeper }
        public let id: Int
        public let speaker: Speaker
        public var text: String
    }

    public private(set) var lines: [Line] = []
    /// The Guardian is answering; nothing more can be sent until it is done.
    public private(set) var answering = false
    /// A message spoke of harm: the grounding view should open.
    public var needsGrounding = false
    /// Why the Guardian cannot speak here, if it cannot.
    public let unavailable: VoiceUnavailable?

    public static let messageLimit = 400

    @ObservationIgnored private let model: GuardianModel?
    @ObservationIgnored private var nextID = 0

    public init(brief: GuardianBrief, model: Result<GuardianModel, VoiceUnavailable>) {
        switch model {
        case .success(let m): self.model = m; unavailable = nil
        case .failure(let why): self.model = nil; unavailable = why
        }
        append(.guardian, brief.opening)
    }

    public var canSend: Bool { model != nil && !answering && !needsGrounding }

    public func send(_ raw: String) {
        let text = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.messageLimit))
        guard !text.isEmpty, canSend, let model else { return }
        // A thought can be sent in two halves ("I want" / "to die"): read it with the one before.
        let before = lines.last { $0.speaker == .keeper }?.text
        append(.keeper, text)
        if SafetyCheck.flags(text) || before.map({ SafetyCheck.flags($0 + " " + text) }) == true {
            append(.guardian, "I am here, and I am staying. What you just said matters more than anything else tonight: please reach a person now. In the US you can call or text 988.")
            needsGrounding = true
            return
        }
        answering = true
        let index = append(.guardian, "")
        Task {
            do {
                for try await so in model.reply(to: text) {
                    lines[index].text = so
                }
                if lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    lines[index].text = "I am here. Say a little more, if you like."
                }
            } catch GuardianVoiceError.tooLong {
                lines[index].text = "We have spoken a long while tonight. Rest now; I will be here tomorrow evening."
            } catch {
                lines[index].text = "I could not find the words just now. Say it another way, if you like."
            }
            answering = false
        }
    }

    @discardableResult
    private func append(_ speaker: Line.Speaker, _ text: String) -> Int {
        lines.append(Line(id: nextID, speaker: speaker, text: text))
        nextID += 1
        return lines.count - 1
    }
}
