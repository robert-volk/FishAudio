import SwiftUI

/// The one screen. Everything the user does happens here.
struct AgentView: View {
    @StateObject private var viewModel = AgentViewModel()
    @EnvironmentObject private var settings: AppSettings

    @State private var showSettings = false
    @State private var showMemories = false
    @State private var showDocuments = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Divider().background(Theme.hairline)

                TranscriptView(entries: viewModel.transcript,
                               partial: viewModel.dictation.partialTranscript,
                               phase: viewModel.phase)

                if let error = viewModel.errorMessage {
                    errorBanner(error)
                }

                if let just = viewModel.justRemembered {
                    rememberedBanner(just)
                }

                controlBar
            }
        }
        .task {
            await viewModel.onAppear()
            if !settings.hasSeenFirstLaunch {
                showSettings = true
                settings.hasSeenFirstLaunch = true
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environmentObject(settings)
        }
        .sheet(isPresented: $showMemories) {
            MemoriesSheet(store: viewModel.memory)
        }
        .sheet(isPresented: $showDocuments) {
            DocumentsSheet(store: viewModel.documents)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Companion")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(phaseLabel)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button {
                showDocuments = true
            } label: {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title3)
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityLabel("Documents")
            Button {
                showMemories = true
            } label: {
                Image(systemName: "brain")
                    .font(.title3)
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityLabel("What I remember about you")
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gear")
                    .font(.title3)
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var phaseLabel: String {
        switch viewModel.phase {
        case .idle:      return "Tap to talk"
        case .listening: return "Listening…"
        case .thinking:  return "Thinking…"
        case .answering: return "Speaking…"
        }
    }

    // MARK: - Banners

    private func errorBanner(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.danger.opacity(0.2))
            .overlay(Rectangle().fill(Theme.danger).frame(width: 2), alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
    }

    private func rememberedBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "brain")
            Text("Remembered: \(text)")
                .lineLimit(2)
        }
        .font(.footnote)
        .foregroundStyle(Theme.textSecondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentSoft)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    // MARK: - Control bar

    private var controlBar: some View {
        VStack(spacing: 12) {
            micButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 32)
        .background(Theme.background)
    }

    private var micButton: some View {
        Button {
            viewModel.primaryButtonTapped()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(micFillColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .stroke(Theme.accent, lineWidth: 2)
                    )
                    .frame(height: 64)

                HStack(spacing: 10) {
                    Image(systemName: micGlyph)
                        .font(.title3)
                    Text(micLabel)
                        .font(.body.weight(.medium))
                }
                .foregroundStyle(micTextColor)
            }
        }
        .accessibilityLabel(micLabel)
    }

    private var micGlyph: String {
        switch viewModel.phase {
        case .idle:      return "mic.fill"
        case .listening: return "stop.fill"
        case .thinking:  return "ellipsis"
        case .answering: return "stop.fill"
        }
    }

    private var micLabel: String {
        switch viewModel.phase {
        case .idle:      return "Talk"
        case .listening: return "Stop"
        case .thinking:  return "Cancel"
        case .answering: return "Stop"
        }
    }

    private var micFillColor: Color {
        switch viewModel.phase {
        case .idle:      return Theme.accentSoft
        case .listening: return Theme.accent
        case .thinking:  return Theme.accentSoft
        case .answering: return Theme.accentSoft
        }
    }

    private var micTextColor: Color {
        viewModel.phase == .listening ? Theme.background : Theme.accent
    }
}
