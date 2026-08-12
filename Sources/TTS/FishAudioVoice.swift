import Foundation
import AVFoundation

enum FishAudioError: LocalizedError {
    case http(Int, String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .http(let code, let message): return "Fish Audio error \(code): \(message)"
        case .badResponse: return "Unexpected response from Fish Audio."
        }
    }
}

/// Fish Audio S1 voice via the `/v1/tts` REST endpoint, one sentence per
/// request. AgentViewModel already pipelines `prepare(_:)` calls across
/// upcoming sentences and plays them in order, so per-sentence REST gives
/// near-WebSocket latency in practice with a much simpler failure surface
/// than a MessagePack-over-WebSocket streaming decoder — sentence-length text
/// (a few seconds of audio) is small enough that the difference between
/// full-clip playback and incremental-byte playback is imperceptible.
///
/// The `model` header pins the current flagship. Fish Audio's naming has
/// shifted over time ("s1", "s2.1-pro", "s2.1-pro-free"); if this stops
/// resolving, browse https://fish.audio and set the value that appears in
/// their model catalog.
final class FishAudioVoice: NSObject, VoiceProvider {
    let requiresNetwork = true

    private static let base = "https://api.fish.audio"
    private static let model = "s1"

    private let apiKey: String
    private let referenceID: String
    private var player: AVAudioPlayer?
    private var pendingContinuation: CheckedContinuation<Void, Error>?

    init(apiKey: String, referenceID: String) {
        self.apiKey = apiKey
        self.referenceID = referenceID
    }

    /// Lightweight key check used by Settings before saving — GETs `/model`,
    /// which any valid key can call.
    static func validate(apiKey: String) async -> Bool {
        var request = URLRequest(url: URL(string: "\(base)/model?page_size=1&page_number=1")!)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 15
        guard let (_, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse
        else { return false }
        return http.statusCode == 200
    }

    func prepare(_ sentence: String) async throws -> VoiceUtterance {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .audio(Data()) }
        try Task.checkCancellation()
        let audioData = try await synthesize(trimmed)
        return .audio(audioData)
    }

    func play(_ utterance: VoiceUtterance) async throws {
        guard case .audio(let data) = utterance, !data.isEmpty else { return }
        try Task.checkCancellation()
        try await play(data)
    }

    func stop() {
        player?.stop()
        player = nil
        pendingContinuation?.resume(throwing: CancellationError())
        pendingContinuation = nil
    }

    // MARK: - Network

    private func synthesize(_ text: String) async throws -> Data {
        var request = URLRequest(url: URL(string: "\(Self.base)/v1/tts")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.model, forHTTPHeaderField: "model")
        request.timeoutInterval = 60

        let body: [String: Any] = [
            "text": text,
            "reference_id": referenceID,
            "format": "mp3",
            "mp3_bitrate": 128,
            // "normal" balances first-audio latency vs. voice quality; the
            // Fish Audio docs also support "balanced" and "premium" here.
            "latency": "normal"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FishAudioError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = Self.errorMessage(from: data, status: http.statusCode)
            throw FishAudioError.http(http.statusCode, message)
        }
        return data
    }

    private static func errorMessage(from data: Data, status: Int) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = (json["message"] as? String) ?? (json["detail"] as? String) {
            return message
        }
        return String(data: data, encoding: .utf8)?.prefix(200).description ?? "HTTP \(status)"
    }

    // MARK: - Playback

    @MainActor
    private func play(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                let newPlayer = try AVAudioPlayer(data: data)
                newPlayer.delegate = self
                newPlayer.volume = 1.0
                pendingContinuation = continuation
                player = newPlayer
                newPlayer.play()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

extension FishAudioVoice: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        pendingContinuation?.resume()
        pendingContinuation = nil
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        pendingContinuation?.resume(throwing: error ?? FishAudioError.badResponse)
        pendingContinuation = nil
    }
}
