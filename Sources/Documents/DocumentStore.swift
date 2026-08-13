import Foundation
import NaturalLanguage

/// On-device document library the agent can quickly reference when
/// answering. Import a file (PDF/TXT/MD/CSV/RTF); it's copied into the app
/// sandbox, extracted, chunked, and embedded with Apple's on-device
/// `NLEmbedding` — no network call, no third-party service, nothing leaves
/// the device just from adding a document. At question time,
/// `retrieveContext(for:)` runs a cosine-similarity search over every
/// chunk and hands back the handful of excerpts worth sending to Claude, so
/// the whole document library never has to be sent — just the relevant
/// slice for that one question.
@MainActor
final class DocumentStore: ObservableObject {
    @Published private(set) var documents: [DocumentRecord] = []

    private var chunks: [DocumentChunk] = []
    private let embedder = NLEmbedding.sentenceEmbedding(for: .english)

    private let filesDir: URL
    private let metadataURL: URL
    private let indexURL: URL

    /// How many excerpts to hand Claude per question, and the similarity
    /// floor below which a chunk isn't worth including. NLEmbedding's
    /// general-purpose vectors are coarser than a dedicated retrieval
    /// embedding model, so this floor is deliberately permissive — tune
    /// both constants if answers start citing irrelevant excerpts or
    /// missing relevant ones.
    private static let topK = 4
    private static let similarityFloor: Double = 0.15

    init() {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        filesDir = supportDir.appendingPathComponent("Documents", isDirectory: true)
        try? FileManager.default.createDirectory(at: filesDir, withIntermediateDirectories: true)
        metadataURL = supportDir.appendingPathComponent("documents.json")
        indexURL = supportDir.appendingPathComponent("documentIndex.json")
        load()
    }

    // MARK: - Import / remove

    /// Copies the picked file into the sandbox, extracts its text, chunks
    /// and embeds it, and adds it to the index. On failure (unsupported
    /// type, unreadable text) the record is still added with
    /// `failureReason` set, so the failure is visible in the UI instead of
    /// the import silently doing nothing.
    func importDocument(from sourceURL: URL) {
        let id = UUID()
        let filename = sourceURL.lastPathComponent
        let destinationURL = filesDir.appendingPathComponent("\(id.uuidString)_\(filename)")

        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            let text = try TextExtractor.extractText(from: destinationURL)
            let pieces = Chunker.chunk(text)
            let newChunks: [DocumentChunk] = pieces.compactMap { piece in
                guard let vector = embed(piece) else { return nil }
                return DocumentChunk(id: UUID(), documentID: id, documentName: filename, text: piece, vector: vector)
            }
            chunks.append(contentsOf: newChunks)
            documents.append(DocumentRecord(id: id, filename: filename, addedAt: Date(), chunkCount: newChunks.count, failureReason: nil))
        } catch {
            try? FileManager.default.removeItem(at: destinationURL)
            documents.append(DocumentRecord(id: id, filename: filename, addedAt: Date(), chunkCount: 0, failureReason: error.localizedDescription))
        }
        save()
    }

    func remove(_ id: DocumentRecord.ID) {
        guard documents.contains(where: { $0.id == id }) else { return }
        documents.removeAll { $0.id == id }
        chunks.removeAll { $0.documentID == id }
        if let match = try? FileManager.default.contentsOfDirectory(at: filesDir, includingPropertiesForValues: nil)
            .first(where: { $0.lastPathComponent.hasPrefix(id.uuidString) }) {
            try? FileManager.default.removeItem(at: match)
        }
        save()
    }

    // MARK: - Retrieval

    /// Formatted excerpt block for inclusion in the user's turn, or `nil`
    /// when there are no documents, nothing embeds, or nothing clears the
    /// similarity floor — callers should send the question with no
    /// document context in that case rather than an empty section.
    func retrieveContext(for question: String) -> String? {
        guard !chunks.isEmpty, let queryVector = embed(question) else { return nil }
        let matches = chunks
            .map { ($0, cosineSimilarity(queryVector, $0.vector)) }
            .filter { $0.1 >= Self.similarityFloor }
            .sorted { $0.1 > $1.1 }
            .prefix(Self.topK)
        guard !matches.isEmpty else { return nil }

        return matches.map { chunk, _ in
            "[\(chunk.documentName)]\n\(chunk.text)"
        }.joined(separator: "\n\n---\n\n")
    }

    // MARK: - Embedding

    private func embed(_ text: String) -> [Float]? {
        guard let embedder, let vector = embedder.vector(for: text) else { return nil }
        return vector.map { Float($0) }
    }

    private func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Float = 0, normA: Float = 0, normB: Float = 0
        for i in 0..<a.count {
            dot += a[i] * b[i]
            normA += a[i] * a[i]
            normB += b[i] * b[i]
        }
        guard normA > 0, normB > 0 else { return 0 }
        return Double(dot / (sqrt(normA) * sqrt(normB)))
    }

    // MARK: - Persistence

    private func load() {
        if let data = try? Data(contentsOf: metadataURL),
           let decoded = try? JSONDecoder().decode([DocumentRecord].self, from: data) {
            documents = decoded
        }
        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([DocumentChunk].self, from: data) {
            chunks = decoded
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(documents) {
            try? data.write(to: metadataURL, options: .atomic)
        }
        if let data = try? JSONEncoder().encode(chunks) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}
