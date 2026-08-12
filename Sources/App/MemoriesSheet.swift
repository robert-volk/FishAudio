import SwiftUI

/// "What I remember about you." View, edit, or forget individual facts;
/// wipe everything if the user wants a clean slate.
struct MemoriesSheet: View {
    @ObservedObject var store: MemoryStore
    @Environment(\.dismiss) private var dismiss

    @State private var confirmClear = false
    @State private var editingID: MemoryFact.ID?
    @State private var editingText: String = ""

    var body: some View {
        NavigationStack {
            Group {
                if store.facts.isEmpty {
                    ContentUnavailableView(
                        "Nothing remembered yet",
                        systemImage: "brain",
                        description: Text("As you talk, I'll pick up durable facts about you and save them here — the things a friend who remembers you would know.")
                    )
                } else {
                    List {
                        ForEach(store.facts) { fact in
                            factRow(fact)
                        }
                        .onDelete { indexSet in
                            for i in indexSet {
                                store.forget(store.facts[i].id)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Memories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !store.facts.isEmpty {
                        Button(role: .destructive) {
                            confirmClear = true
                        } label: {
                            Text("Clear all")
                        }
                    }
                }
            }
            .confirmationDialog(
                "Forget everything?",
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button("Forget it all", role: .destructive) { store.forgetEverything() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("I'll lose every fact I've learned about you.")
            }
        }
    }

    @ViewBuilder
    private func factRow(_ fact: MemoryFact) -> some View {
        if editingID == fact.id {
            HStack {
                TextField("Fact", text: $editingText, axis: .vertical)
                    .lineLimit(1...4)
                Button {
                    store.update(id: fact.id, text: editingText)
                    editingID = nil
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                }
            }
        } else {
            HStack(alignment: .top) {
                Text(fact.text)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    editingText = fact.text
                    editingID = fact.id
                } label: {
                    Image(systemName: "pencil")
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.borderless)
            }
        }
    }
}
