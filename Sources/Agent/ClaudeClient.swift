import Foundation

struct ConversationTurn {
    enum Role: String { case user, assistant }
    let role: Role
    let text: String
}

enum ClaudeStreamEvent {
    case textDelta(String)
    case refused
    case finished(stopReason: String)
}

enum ClaudeClientError: LocalizedError {
    case badResponse
    case api(Int, String)

    var errorDescription: String? {
        switch self {
        case .badResponse: return "Unexpected response from Claude."
        case .api(let code, let message): return "Claude API error \(code): \(message)"
        }
    }
}

/// Raw SSE client for the Messages API. Talks to `/v1/messages` directly
/// over `URLSession` — there's no official Anthropic Swift SDK, and pulling
/// in a third-party wrapper for two endpoints isn't worth the dependency.
final class ClaudeClient {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    // Sonnet 5 balances latency and answer quality for a live voice
    // conversation. If replies feel sluggish, drop to Haiku 4.5
    // ("claude-haiku-4-5-20251001") — it's noticeably snappier at the cost
    // of some depth.
    private static let model = "claude-sonnet-5"
    // The background fact-extraction call (see extractFact) doesn't need
    // Sonnet's quality — it's a one-line classification, run after every
    // single turn, so using the cheaper/faster model here matters more than
    // it does for the spoken reply.
    private static let extractionModel = "claude-haiku-4-5-20251001"

    private let apiKey: String

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    /// Streams one full spoken answer. `knownFacts` is folded into the system
    /// prompt fresh on every call — see SystemPrompt.swift.
    func streamAnswer(history: [ConversationTurn], question: String, knownFacts: String) -> AsyncThrowingStream<ClaudeStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var messages = history.map(Self.turnJSON)
                    messages.append(["role": "user", "content": question])
                    let stopReason = try await self.streamOnce(
                        messages: messages, knownFacts: knownFacts, continuation: continuation
                    )
                    if stopReason == "refusal" {
                        continuation.yield(.refused)
                    }
                    continuation.yield(.finished(stopReason: stopReason))
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Lightweight non-streaming follow-up call after a turn completes —
    /// asks the model to name one new durable fact about the person worth
    /// remembering, if any. Runs in the background after the spoken answer
    /// is already finished; never blocks anything the user hears.
    func extractFact(question: String, answer: String, knownFacts: String) async throws -> String? {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let prompt = SystemPrompt.factExtractionPrompt(question: question, answer: answer, knownFacts: knownFacts)
        let body: [String: Any] = [
            "model": Self.extractionModel,
            "max_tokens": 100,
            "messages": [["role": "user", "content": prompt]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClaudeClientError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String }
                ?? "HTTP \(http.statusCode)"
            throw ClaudeClientError.api(http.statusCode, message)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstText = content.first(where: { ($0["type"] as? String) == "text" })?["text"] as? String
        else { throw ClaudeClientError.badResponse }

        let trimmed = firstText.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed.isEmpty || trimmed.uppercased() == "NONE") ? nil : trimmed
    }

    // MARK: - One HTTP request / SSE stream

    private func streamOnce(
        messages: [[String: Any]],
        knownFacts: String,
        continuation: AsyncThrowingStream<ClaudeStreamEvent, Error>.Continuation
    ) async throws -> String {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        // Two system blocks: the static instructions (identical on every
        // request) carry `cache_control` so Anthropic serves them from cache
        // instead of re-billing full input-token price every turn; the facts
        // block changes whenever a new fact is learned, so it's left
        // uncached rather than invalidating the same cache entry constantly.
        let systemBlocks: [[String: Any]] = [
            [
                "type": "text",
                "text": SystemPrompt.instructions,
                "cache_control": ["type": "ephemeral"]
            ],
            [
                "type": "text",
                "text": SystemPrompt.factsBlock(knownFacts: knownFacts)
            ]
        ]

        let body: [String: Any] = [
            "model": Self.model,
            "max_tokens": 1024,
            "stream": true,
            "system": systemBlocks,
            "messages": messages
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClaudeClientError.badResponse }

        guard (200..<300).contains(http.statusCode) else {
            var errorData = Data()
            for try await byte in bytes { errorData.append(byte) }
            let message = (try? JSONSerialization.jsonObject(with: errorData) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String }
                ?? "HTTP \(http.statusCode)"
            throw ClaudeClientError.api(http.statusCode, message)
        }

        var stopReason = "end_turn"

        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:") else { continue }
            let jsonString = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            guard let data = jsonString.data(using: .utf8),
                  let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let type = event["type"] as? String
            else { continue }

            switch type {
            case "content_block_delta":
                guard let delta = event["delta"] as? [String: Any] else { continue }
                if delta["type"] as? String == "text_delta", let text = delta["text"] as? String {
                    continuation.yield(.textDelta(text))
                }

            case "message_delta":
                if let delta = event["delta"] as? [String: Any], let reason = delta["stop_reason"] as? String {
                    stopReason = reason
                }

            default:
                break
            }
        }

        return stopReason
    }

    private static func turnJSON(_ turn: ConversationTurn) -> [String: Any] {
        ["role": turn.role.rawValue, "content": turn.text]
    }
}
