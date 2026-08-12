import Foundation

/// What `prepare(_:)` hands back to `play(_:)`. The on-device voice has
/// nothing to prepare ahead of time — `AVSpeechSynthesizer` takes text
/// directly — so it just carries the text through; the network-backed voice
/// carries already-synthesized audio.
enum VoiceUtterance {
    case text(String)
    case audio(Data)
}

/// Abstraction over "speak this sentence out loud." The agent speaks answers
/// one sentence at a time as they stream in (see AgentViewModel), so the unit
/// of work here is a single sentence, not a whole answer — that's what lets
/// speech start before the model has finished generating.
///
/// `prepare`/`play` are split rather than one `speak(_:)` call so that, for a
/// network-backed voice, sentence N+1's synthesis can run concurrently with
/// sentence N's playback instead of paying a full round-trip of dead air
/// between every sentence.
protocol VoiceProvider {
    var requiresNetwork: Bool { get }
    func prepare(_ sentence: String) async throws -> VoiceUtterance
    func play(_ utterance: VoiceUtterance) async throws
    func stop()
}

enum VoiceProviderFactory {
    /// Fish Audio when both a key AND a reference_id are present, on-device
    /// otherwise. This is the one place that decision is made — everything
    /// downstream just talks to `VoiceProvider`.
    @MainActor
    static func current() -> VoiceProvider {
        let referenceID = AppSettings.shared.fishVoiceReferenceID
        if let key = Keychain.load(.fishAudioAPIKey), !key.isEmpty, !referenceID.isEmpty {
            return FishAudioVoice(apiKey: key, referenceID: referenceID)
        }
        return SystemVoice()
    }
}
