import Foundation
import Observation
import Speech
import AVFoundation

/// Listens while the seal is held and turns speech into text.
///
/// Recognition is forced on-device: audio is never stored and never leaves the
/// phone. Voice is optional. Until the user has said yes, nothing here touches
/// the microphone; if they decline, or the device cannot recognise on-device,
/// the Sanctuary carries on with picking and typing.
@Observable
public final class SpeechListener {
    public enum Access: Sendable { case unknown, granted, denied }

    public private(set) var transcript = ""
    public private(set) var access: Access

    /// True once it is known that voice will not be used: declined, restricted,
    /// unsupported, or set aside for now.
    public var unavailable: Bool { access == .denied }

    /// "Not now" lasts until the app is next launched; it is not a system denial.
    private static var setAsideThisLaunch = false

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var wanted = false
    @ObservationIgnored private var finishing: ((String) -> Void)?
    @ObservationIgnored private var generation = 0

    public init() {
        access = Self.currentAccess(recognizer: recognizer)
    }

    private static func currentAccess(recognizer: SFSpeechRecognizer?) -> Access {
        guard recognizer != nil, !setAsideThisLaunch else { return .denied }
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVCaptureDevice.authorizationStatus(for: .audio)
        if speech == .denied || speech == .restricted || mic == .denied || mic == .restricted { return .denied }
        return speech == .authorized && mic == .authorized ? .granted : .unknown
    }

    /// Show the system prompts. Call this from a deliberate tap, never from a
    /// touch that is still held: the alert would swallow the release.
    public func requestAccess() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard status == .authorized else {
                DispatchQueue.main.async { self?.access = .denied }
                return
            }
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async { self?.access = granted ? .granted : .denied }
            }
        }
    }

    /// The user chose to write instead. Do not ask again this launch.
    public func setAside() {
        Self.setAsideThisLaunch = true
        access = .denied
    }

    /// Begin listening. Does nothing unless access has already been granted.
    public func start() {
        cancel()
        transcript = ""
        guard access == .granted else { return }
        generation += 1
        wanted = true
        begin()
    }

    /// The finger lifted. Close the audio, give the recogniser a moment to hand
    /// over its last words, then report everything that was heard.
    public func finish(_ done: @escaping (String) -> Void) {
        guard engine != nil else {
            let heard = transcript
            cancel()
            return done(heard)
        }
        wanted = false
        finishing = done
        closeAudio()
        let mine = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.generation == mine else { return }
            self.complete()
        }
    }

    /// Stop at once and report nothing.
    public func cancel() {
        wanted = false
        finishing = nil
        closeAudio()
        task?.cancel()
        task = nil
        request = nil
        releaseSession()
    }

    private func complete() {
        guard let done = finishing else { return }
        finishing = nil
        let heard = transcript
        task?.finish()
        task = nil
        request = nil
        releaseSession()
        done(heard)
    }

    private func closeAudio() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        request?.endAudio()
    }

    /// Hand the audio back, so music or a podcast the user had playing resumes.
    private func releaseSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func giveUp() {
        DispatchQueue.main.async {
            self.access = .denied
            self.cancel()
        }
    }

    private func begin() {
        guard engine == nil else { return }
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else { return giveUp() }
        do {
            #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            #endif
            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = true
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { return giveUp() }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
            engine.prepare()
            try engine.start()
            self.engine = engine
            self.request = request
            let mine = generation
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let ended = error != nil || result?.isFinal == true
                DispatchQueue.main.async {
                    guard let self, self.generation == mine else { return }
                    if let text, self.wanted || self.finishing != nil { self.transcript = text }
                    if ended { self.complete() }
                }
            }
        } catch {
            giveUp()
        }
    }
}
