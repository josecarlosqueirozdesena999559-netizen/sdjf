import Foundation
import AVFoundation

@MainActor
final class VoiceNavigator: ObservableObject {
    @Published var isVoiceEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isVoiceEnabled, forKey: storageKey)
            if !isVoiceEnabled {
                stopSpeaking()
            }
        }
    }

    private let synthesizer = AVSpeechSynthesizer()
    private let storageKey = "giro_driver_voice_nav_enabled_v1"
    private var lastSpokenText: String = ""

    init() {
        if UserDefaults.standard.object(forKey: storageKey) == nil {
            self.isVoiceEnabled = true
        } else {
            self.isVoiceEnabled = UserDefaults.standard.bool(forKey: storageKey)
        }
    }

    func toggleVoice() {
        isVoiceEnabled.toggle()
        if isVoiceEnabled {
            speak("Narração ativada.", force: true)
        }
    }

    func speakTurn(instruction: String, distanceMeters: Int? = nil) {
        guard isVoiceEnabled else { return }
        let clean = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        let phrase: String
        if let meters = distanceMeters, meters > 25 {
            let rounded = max(30, (meters / 10) * 10)
            phrase = "Em \(rounded) metros, \(clean)"
        } else {
            phrase = clean
        }

        speak(phrase)
    }

    func speak(_ text: String, force: Bool = false) {
        guard isVoiceEnabled || force else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !force && trimmed == lastSpokenText && synthesizer.isSpeaking { return }

        configureAudioSession()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "pt-BR")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.03
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0

        lastSpokenText = trimmed
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        lastSpokenText = ""
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            // Audio session fallback if unavailable in simulator
        }
    }
}
