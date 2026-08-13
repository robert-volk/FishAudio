import Foundation

/// Splits extracted document text into overlapping word-count chunks —
/// small enough to embed individually and cheap enough to send a handful of
/// as context on a question. Word count is a rough proxy for token count
/// (~0.75 words per token in English); fine for a personal app, no
/// tokenizer dependency needed.
enum Chunker {
    static func chunk(_ text: String, wordsPerChunk: Int = 600, overlapWords: Int = 90) -> [String] {
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        guard !words.isEmpty else { return [] }
        guard words.count > wordsPerChunk else { return [text] }

        var chunks: [String] = []
        var start = 0
        while start < words.count {
            let end = min(start + wordsPerChunk, words.count)
            chunks.append(words[start..<end].joined(separator: " "))
            if end == words.count { break }
            start += (wordsPerChunk - overlapWords)
        }
        return chunks
    }
}
