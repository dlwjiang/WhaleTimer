import Foundation
import Combine
import AVFoundation

/// Leaf observable for caption state so caption updates only invalidate speech
/// and preview-caption leaves without rebuilding the room or carousel.
@MainActor
final class CompanionSpeechModel: ObservableObject {
    @Published fileprivate(set) var speech: CompanionSpeech?
    init(speech: CompanionSpeech? = nil) { self.speech = speech }
}

/// Leaf observable for active voice playback so pose leaves update only when
/// speech playback actually starts or stops.
@MainActor
final class CompanionPlaybackModel: ObservableObject {
    @Published fileprivate(set) var speaking = false
    fileprivate(set) var speaker: Companion?
    init(speaking: Bool = false, speaker: Companion? = nil) {
        self.speaking = speaking
        self.speaker = speaker
    }
}

/// Two independent audio channels: mechanical feedback and cancellable character speech.
@MainActor
final class CompanionAudio: NSObject, ObservableObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    let speechState = CompanionSpeechModel()
    let playbackState = CompanionPlaybackModel()
    var caption: String? { speechState.speech?.text }
    var captionCompanion: Companion? { speechState.speech?.speaker }
    var captionCue: String? { speechState.speech?.cue }
    var captionID: Int { nextCaptionID }
    var speaking: Bool { playbackState.speaking }
    private(set) var previewing = false
    var onInterruption: (() -> Void)?
    private var nextCaptionID = 0
    private var voicePlayer: AVAudioPlayer?
    private var effects: [AVAudioPlayer] = []
    // Lazily constructed on first fallback use; bundled recordings handle normal cues.
    private var synthesizer: AVSpeechSynthesizer?
    private var activeUtterance: AVSpeechUtterance?
    private var completion: CheckedContinuation<Bool, Never>?
    private var cueTask: Task<Void, Never>?
    private var clearTask: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var deactivateTask: Task<Void, Never>?
    private var generation = 0
    private var effectsGeneration = 0
    private var interruptionObserver: NSObjectProtocol?
    private var resetObserver: NSObjectProtocol?

    override init() {
        super.init()
        interruptionObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
            object: nil, queue: .main) { [weak self] notification in
                guard let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
                MainActor.assumeIsolated {
                    if type == .began { self?.stop(); self?.onInterruption?() }
                }
                Task {
                    // Do not replay interrupted cues. The next user action or
                    // timer cue activates a fresh session after the interruption.
                    await CompanionAudioSession.shared.invalidate()
                }
            }
        resetObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.stop(); self?.onInterruption?()
                    self?.synthesizer?.delegate = nil
                    self?.synthesizer = nil
                }
                Task { await CompanionAudioSession.shared.invalidate() }
            }
    }
    deinit {
        if let interruptionObserver { NotificationCenter.default.removeObserver(interruptionObserver) }
        if let resetObserver { NotificationCenter.default.removeObserver(resetObserver) }
    }

    private func setSpeech(_ next: CompanionSpeech?) {
        if speechState.speech != next {
            speechState.speech = next
        }
    }

    private func setSpeaking(_ active: Bool, speaker: Companion? = nil) {
        let nextSpeaker = active ? speaker : nil
        if playbackState.speaker != nextSpeaker {
            playbackState.speaker = nextSpeaker
        }
        if playbackState.speaking != active {
            playbackState.speaking = active
        }
    }

    private func fallbackSynthesizer() -> AVSpeechSynthesizer {
        if let synthesizer { return synthesizer }
        let created = AVSpeechSynthesizer()
        created.delegate = self
        synthesizer = created
        return created
    }

    func effect(_ name: String, enabled: Bool) {
        guard enabled else { return }
        let token = effectsGeneration
        deactivateTask?.cancel()
        Task { @MainActor [weak self] in
            guard let prepared = await CompanionAudioSession.shared.prepareEffect(named: name),
                  let self, self.effectsGeneration == token else { return }
            let player = prepared.player
            player.volume = 0.65
            self.effects.removeAll { !$0.isPlaying }; self.effects.append(player)
            player.play()
            self.scheduleDeactivationIfIdle(after: max(1.2, player.duration + 0.4))
        }
    }

    func say(_ cue: String, companion: Companion, audible: Bool, preview: Bool = false,
             captionOverride: String? = nil, delay: Duration = .zero) {
        stopSpeech()
        // Screen dismissal can happen before the queued playback task runs.
        previewing = preview
        cueTask = Task { @MainActor [weak self] in
            if delay > .zero {
                do { try await Task.sleep(for: delay) } catch { return }
            }
            guard let self, !Task.isCancelled else { return }
            _ = await self.speak(cue, companion: companion, audible: audible, preview: preview, captionOverride: captionOverride)
        }
    }

    @discardableResult
    func speak(_ cue: String, companion: Companion, audible: Bool, preview: Bool = false, captionOverride: String? = nil) async -> Bool {
        guard !Task.isCancelled else { return false }
        cancelPlayback()
        clearTask?.cancel()
        deactivateTask?.cancel()
        generation += 1
        let token = generation
        let language = L10n.language
        let text = captionOverride ?? L10n.voice(cue, companion: companion, language: language)
        nextCaptionID += 1
        setSpeech(CompanionSpeech(id: nextCaptionID, text: text, cue: cue, speaker: companion))
        let captionStarted = Date()
        let briefCaption = Int(cue) != nil || cue == "go"
        let captionLifetime = briefCaption ? 0.95 : min(8, max(4.2, Double(text.count) * 0.17))
        previewing = preview
        let result: Bool
        if audible {
            // Category/activation, bundle lookup, and player prep happen in one audio-actor call.
            let directory = "Audio/Voices/\(language.voiceDirectory)/\(companion.rawValue)"
            let outcome = await CompanionAudioSession.shared.prepareVoice(cue: cue, directory: directory)
            // Preparation may fail after cancellation. Do not fall through to
            // device speech for a cue that was stopped while the actor worked.
            guard generation == token, !Task.isCancelled else { return false }
            switch outcome {
            case .sessionUnavailable:
                result = await silentBeat(cue)
            case .ready(let prepared):
                let player = prepared.player
                voicePlayer = player
                player.delegate = self; player.volume = 0.8
                result = await withTaskCancellationHandler {
                    await withCheckedContinuation { continuation in
                        if Task.isCancelled || self.generation != token {
                            continuation.resume(returning: false)
                            return
                        }
                        completion = continuation
                        let started = player.play()
                        setSpeaking(started, speaker: companion)
                        if started { armWatchdog(seconds: player.duration + 2, token: token) }
                        else { finish(false) }
                    }
                } onCancel: {
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token else { return }
                        self.cancelPlayback()
                    }
                }
            case .recordingUnavailable:
                if let voice = AVSpeechSynthesisVoice(language: language.speechLocale) {
                    // Device speech is a fallback for a missing/damaged recording, never an English substitution.
                    let utterance = AVSpeechUtterance(string: text)
                    utterance.voice = voice; utterance.rate = 0.48; utterance.volume = 0.8
                    result = await withTaskCancellationHandler {
                        await withCheckedContinuation { continuation in
                            if Task.isCancelled || self.generation != token {
                                continuation.resume(returning: false)
                                return
                            }
                            completion = continuation
                            activeUtterance = utterance
                            setSpeaking(true, speaker: companion)
                            fallbackSynthesizer().speak(utterance)
                            armWatchdog(seconds: 20, token: token)
                        }
                    } onCancel: {
                        Task { @MainActor [weak self] in
                            guard let self, self.generation == token else { return }
                            self.cancelPlayback()
                        }
                    }
                } else {
                    result = await silentBeat(cue)
                }
            }
        } else { result = await silentBeat(cue) }
        guard generation == token else { return false }
        setSpeaking(false)
        if audible { scheduleDeactivationIfIdle(after: 1.5) }
        clearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(0.18, captionLifetime - Date().timeIntervalSince(captionStarted))))
            guard !Task.isCancelled, self?.generation == token else { return }
            self?.setSpeech(nil)
            self?.previewing = false
        }
        return result && !Task.isCancelled
    }

    private func silentBeat(_ cue: String) async -> Bool {
        do { try await Task.sleep(for: .milliseconds(cue.count == 1 ? 750 : cue == "go" ? 600 : 1800)); return true }
        catch { return false }
    }

    func stopSpeech() {
        generation += 1; cueTask?.cancel(); cueTask = nil; clearTask?.cancel()
        cancelPlayback(); setSpeech(nil); previewing = false
        scheduleDeactivationIfIdle(after: 0.6)
    }
    func stopEffects() { effectsGeneration += 1; effects.forEach { $0.stop() }; effects.removeAll() }
    func stop() {
        stopSpeech(); stopEffects()
        deactivateTask?.cancel()
        Task { await CompanionAudioSession.shared.deactivate() }
    }

    private func scheduleDeactivationIfIdle(after seconds: Double) {
        deactivateTask?.cancel()
        let speechToken = generation
        let effectsToken = effectsGeneration
        deactivateTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard let self, !Task.isCancelled else { return }
            guard self.generation == speechToken, self.effectsGeneration == effectsToken else { return }
            self.effects.removeAll { !$0.isPlaying }
            guard !self.speaking, self.effects.isEmpty else { return }
            await CompanionAudioSession.shared.deactivate()
        }
    }
    private func cancelPlayback() {
        voicePlayer?.delegate = nil; voicePlayer?.stop(); voicePlayer = nil
        let hadUtterance = activeUtterance != nil
        activeUtterance = nil
        if hadUtterance { synthesizer?.stopSpeaking(at: .immediate) }
        finish(false)
    }
    private func finish(_ success: Bool) {
        watchdog?.cancel(); watchdog = nil
        setSpeaking(false)
        let pending = completion; completion = nil
        pending?.resume(returning: success)
    }
    private func armWatchdog(seconds: Double, token: Int) {
        watchdog?.cancel()
        watchdog = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard let self, self.generation == token else { return }
            self.cancelPlayback()
        }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard self?.voicePlayer === player else { return }
            self?.voicePlayer = nil; self?.finish(flag)
        }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard self?.voicePlayer === player else { return }
            self?.voicePlayer = nil; self?.finish(false)
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in if self?.activeUtterance === utterance { self?.activeUtterance = nil; self?.finish(true) } }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in if self?.activeUtterance === utterance { self?.activeUtterance = nil; self?.finish(false) } }
    }
}

/// One serialized, non-UI executor owns the shared audio-session configuration.
/// The app's one sound switch controls playback, including in silent mode.
/// Mixing preserves music or podcasts already playing on the device.
private actor CompanionAudioSession {
    static let shared = CompanionAudioSession()
    private var configured = false
    private var active = false
    private var effectCache: [String: Data] = [:]

    func activate() -> Bool {
        do {
            let session = AVAudioSession.sharedInstance()
            if !configured {
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                configured = true
            }
            // iOS can deactivate a session while the app is suspended. A cached
            // configuration must not be mistaken for an active session.
            try session.setActive(true)
            active = true
            return true
        } catch { return false }
    }

    func deactivate() {
        guard active else { return }
        active = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func invalidate() { configured = false; active = false }

    func prepareEffect(named name: String) -> PreparedCompanionPlayer? {
        guard activate() else { return nil }
        let data: Data
        if let cached = effectCache[name] {
            data = cached
        } else if let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Audio/Effects"),
                  let loaded = try? Data(contentsOf: url) {
            effectCache[name] = loaded
            data = loaded
        } else { return nil }
        guard let player = try? AVAudioPlayer(data: data), player.prepareToPlay() else { return nil }
        return PreparedCompanionPlayer(player)
    }

    func prepareVoice(cue: String, directory: String) -> PreparedVoiceResult {
        guard activate() else { return .sessionUnavailable }
        guard let url = Bundle.main.url(forResource: cue, withExtension: "m4a", subdirectory: directory),
              let player = try? AVAudioPlayer(contentsOf: url),
              player.prepareToPlay() else {
            return .recordingUnavailable
        }
        return .ready(PreparedCompanionPlayer(player))
    }
}

private enum PreparedVoiceResult: Sendable {
    case sessionUnavailable
    case recordingUnavailable
    case ready(PreparedCompanionPlayer)
}

/// Ownership transfers once from the preparation actor to the main actor.
/// The preparation actor never retains or accesses this player after returning it.
private struct PreparedCompanionPlayer: @unchecked Sendable {
    let player: AVAudioPlayer
    init(_ player: AVAudioPlayer) { self.player = player }
}
