import SwiftUI

/// Scrolling transcript of the current session. Anchored to the bottom so
/// the newest content is always in view.
struct TranscriptView: View {
    let entries: [TranscriptEntry]
    let partial: String
    let phase: AgentPhase

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if entries.isEmpty && partial.isEmpty {
                        emptyState
                            .padding(.top, 60)
                    }

                    ForEach(entries) { entry in
                        entryView(entry)
                            .id(entry.id)
                    }

                    if phase == .listening, !partial.isEmpty {
                        partialView(partial)
                            .id("partial")
                    }

                    Color.clear.frame(height: 8).id("bottom")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .onChange(of: entries.last?.text) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: partial) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private func entryView(_ entry: TranscriptEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.speaker == .user ? "you" : "companion")
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
                .textCase(.lowercase)
            Text(entry.text)
                .font(.body)
                .foregroundStyle(entry.speaker == .user ? Theme.userText : Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func partialView(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("you")
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.userText.opacity(0.7))
                .italic()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.largeTitle)
                .foregroundStyle(Theme.textSecondary)
            Text("Tap Talk and say something. I'll remember what you tell me.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
    }
}
