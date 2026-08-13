import Foundation

/// One imported document's metadata. The extracted text itself isn't kept
/// here — only its embedded chunks (see `DocumentChunk`, held by
/// `DocumentStore`'s index) and the original file copy in the store's
/// sandbox directory (so it can be re-chunked later if the chunking
/// strategy ever changes).
struct DocumentRecord: Codable, Identifiable, Equatable {
    let id: UUID
    var filename: String
    let addedAt: Date
    var chunkCount: Int
    /// Set when import failed (unsupported type, unreadable text) — the
    /// record is still added so the failure is visible in the UI rather
    /// than the document silently not appearing.
    var failureReason: String?
}

/// One embedded slice of a document, used for similarity search against a
/// spoken question. `documentName` is denormalized onto the chunk so
/// retrieval doesn't need a join back to `DocumentRecord` to label a match.
struct DocumentChunk: Codable, Identifiable {
    let id: UUID
    let documentID: UUID
    let documentName: String
    let text: String
    let vector: [Float]
}
