import SwiftUI
import UniformTypeIdentifiers

/// The document library — import, list, and remove files the agent can
/// search when answering. Any file type can be picked (`.item`);
/// `TextExtractor` is the one place that actually validates the type, and
/// an unsupported pick shows up here as a failed row rather than silently
/// vanishing.
struct DocumentsSheet: View {
    @ObservedObject var store: DocumentStore
    @Environment(\.dismiss) private var dismiss
    @State private var showImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if store.documents.isEmpty {
                    ContentUnavailableView(
                        "No documents yet",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text("Add PDFs, text, markdown, CSV, or RTF files and I'll search them when you ask a question.")
                    )
                } else {
                    List {
                        ForEach(store.documents) { doc in
                            row(doc)
                        }
                        .onDelete { indexSet in
                            for i in indexSet {
                                store.remove(store.documents[i].id)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Documents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add document")
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    for url in urls {
                        store.importDocument(from: url)
                    }
                }
            }
        }
    }

    private func row(_ doc: DocumentRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(doc.filename)
                .foregroundStyle(Theme.textPrimary)
            if let failure = doc.failureReason {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            } else {
                Text("\(doc.chunkCount) excerpt\(doc.chunkCount == 1 ? "" : "s") indexed")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
