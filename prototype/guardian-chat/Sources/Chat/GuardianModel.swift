import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Something that can answer in the Guardian's voice. PROTOTYPE.
public protocol GuardianModel: AnyObject {
    /// The reply to `message`, as it is written: each element is the whole
    /// reply so far. The model keeps the evening's earlier turns itself.
    func reply(to message: String) -> AsyncThrowingStream<String, Error>
}

/// Why the Guardian cannot speak on this phone.
public enum VoiceUnavailable: Error, Equatable, Sendable {
    /// Too old for Apple Intelligence, or sold where it is not offered.
    case device
    /// Apple Intelligence is off in Settings.
    case turnedOff
    /// The model is still downloading.
    case notReady
    /// iOS older than 26.
    case system

    public var line: String {
        switch self {
        case .device, .system: return "Your Guardian cannot speak on this iPhone."
        case .turnedOff: return "Your Guardian speaks through Apple Intelligence, which is off on this iPhone."
        case .notReady: return "Your Guardian is still finding its voice. Try again in a little while."
        }
    }
}

public enum GuardianVoiceError: Error, Equatable, Sendable {
    /// The model's own safety rules refused the message.
    case refused
    /// The evening has run longer than the model can hold.
    case tooLong
    case failed
}

public enum GuardianModels {
    /// Apple's on-device model, ready for the evening `brief` describes, or why it cannot be.
    @MainActor public static func onDevice(_ brief: GuardianBrief) -> Result<GuardianModel, VoiceUnavailable> {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return .success(AppleGuardianModel(brief: brief))
            case .unavailable(.appleIntelligenceNotEnabled): return .failure(.turnedOff)
            case .unavailable(.modelNotReady): return .failure(.notReady)
            case .unavailable: return .failure(.device)
            }
        }
        #endif
        return .failure(.system)
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
final class AppleGuardianModel: GuardianModel {
    private let session: LanguageModelSession

    init(brief: GuardianBrief) {
        session = LanguageModelSession(instructions: brief.instructions)
        session.prewarm()
    }

    func reply(to message: String) -> AsyncThrowingStream<String, Error> {
        let session = session
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let options = GenerationOptions(temperature: 0.7, maximumResponseTokens: 180)
                    for try await snapshot in session.streamResponse(to: message, options: options) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch let error as LanguageModelSession.GenerationError {
                    switch error {
                    case .guardrailViolation, .refusal: continuation.finish(throwing: GuardianVoiceError.refused)
                    case .exceededContextWindowSize: continuation.finish(throwing: GuardianVoiceError.tooLong)
                    default: continuation.finish(throwing: GuardianVoiceError.failed)
                    }
                } catch {
                    continuation.finish(throwing: GuardianVoiceError.failed)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
#endif

/// Answers from a script, for tests and the snapshot tool.
public final class ScriptedGuardianModel: GuardianModel {
    public var replies: [String]
    public private(set) var heard: [String] = []

    public init(replies: [String]) { self.replies = replies }

    public func reply(to message: String) -> AsyncThrowingStream<String, Error> {
        heard.append(message)
        let text = replies.isEmpty ? "" : replies.removeFirst()
        return AsyncThrowingStream { continuation in
            var so = ""
            for word in text.split(separator: " ") {
                so += so.isEmpty ? String(word) : " " + word
                continuation.yield(so)
            }
            continuation.finish()
        }
    }
}
