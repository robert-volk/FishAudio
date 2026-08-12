import Foundation
import AVFoundation

/// On-device fallback voice — always available, no key needed, no network.
/// Picks the best available premium/enhanced en-US female voice at launch
/// (Ava Premium if installed, otherwise Samantha, otherwise whatever the
/// system offers as a `.female` `en-US` voice). Sounds synthetic compared to
/// Fish Audio but keeps the app usable before a key is entered and if the
/// network drops.
final class SystemVoice: NSObject, VoiceProvider {
    let requiresNetwork = false

    private let synthesizer = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    private var pendingContinuation: CheckedContinuation<Void, Error>?

    override init() {
        self.voice = Self.pickBestFemaleVoice()
        super.init()
        synthesizer.delegate = self
    }

    private static func pickBestFemaleVoice() -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") }

        // Prefer premium quality, then enhanced, then default.
        let ordered = voices.sorted { a, b in
            Self.qualityRank(a) > Self.qualityRank(b)
        }

        // Prefer known-good female identifiers first.
        let preferredIdentifiers = [
            "com.apple.voice.premium.en-US.Ava",
            "com.apple.ttsbundle.siri_Nicky_en-US_premium",
            "com.apple.voice.enhanced.en-US.Ava",
            "com.apple.ttsbundle.Samantha-premium",
            "com.apple.voice.enhanced.en-US.Samantha",
            "com.apple.voice.compact.en-US.Samantha"
        ]
        for id in preferredIdentifiers {
            if let match = ordered.first(where: { $0.identifier == id }) {
                return match
            }
        }

        // Fall back to any voice with `.female` gender (iOS 17+ enum).
        if let female = ordered.first(where: { $0.gender == .female }) {
            return female
        }
        return ordered.first
    }

    private static func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
        switch voice.quality {
        case .premium: return 3
        case .enhanced: return 2
        case .default: return 1
        @unknown default: return 0
        }
    }

    func prepare(_ sentence: String) async throws -> VoiceUtterance {
        .text(sentence)
    }

    func play(_ utterance: VoiceUtterance) async throws {
        guard case .text(let text) = utterance else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try Task.checkCancellation()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let utter = AVSpeechUtterance(string: trimmed)
            utter.voice = voice
            utter.rate = AVSpeechUtteranceDefaultSpeechRate
            utter.volume = 1.0
            pendingContinuation = continuation
            synthesizer.speak(utter)
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        pendingContinuation?.resume(throwing: CancellationError())
        pendingContinuation = nil
    }
}

extension SystemVoice: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        pendingContinuation?.resume()
        pendingContinuation = nil
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        pendingContinuation?.resume(throwing: CancellationError())
        pendingContinuation = nil
    }
}
