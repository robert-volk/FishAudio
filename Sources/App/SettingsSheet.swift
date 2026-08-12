import SwiftUI

/// Keys + Fish Audio voice reference_id. Deliberately small — no notion of a
/// full "settings screen," per the one-screen constraint. Reachable from the
/// gear button in the header and shown once automatically on first launch.
struct SettingsSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var anthropicKey: String = Keychain.load(.anthropicAPIKey) ?? ""
    @State private var fishKey: String = Keychain.load(.fishAudioAPIKey) ?? ""
    @State private var fishReference: String = ""
    @State private var validatingFishKey = false
    @State private var fishKeyStatus: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("sk-ant-…", text: $anthropicKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Anthropic API key")
                } footer: {
                    Text("Required. Every reply is a Claude API call. Stored in the iOS Keychain, never in plain storage. Get one at console.anthropic.com.")
                }

                Section {
                    SecureField("Fish Audio API key", text: $fishKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Voice reference_id", text: $fishReference)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !fishKey.isEmpty {
                        Button {
                            Task { await validateFishKey() }
                        } label: {
                            HStack {
                                if validatingFishKey { ProgressView().scaleEffect(0.7) }
                                Text(validatingFishKey ? "Testing…" : "Test key")
                            }
                        }
                        .disabled(validatingFishKey)
                    }
                    if let status = fishKeyStatus {
                        Text(status).font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                } header: {
                    Text("Fish Audio (voice)")
                } footer: {
                    Text("Optional. Without both a key and a reference_id, the app uses the on-device system voice. Browse voices at fish.audio, filter to female / calm, copy the voice's reference_id, and paste it above. Key is stored in the Keychain.")
                }

                Section {
                    Button("Done") { save() }
                        .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                fishReference = settings.fishVoiceReferenceID
            }
        }
    }

    private func save() {
        let anthropicTrimmed = anthropicKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let fishTrimmed = fishKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let referenceTrimmed = fishReference.trimmingCharacters(in: .whitespacesAndNewlines)

        if anthropicTrimmed.isEmpty {
            Keychain.delete(.anthropicAPIKey)
        } else {
            Keychain.save(anthropicTrimmed, for: .anthropicAPIKey)
        }

        if fishTrimmed.isEmpty {
            Keychain.delete(.fishAudioAPIKey)
        } else {
            Keychain.save(fishTrimmed, for: .fishAudioAPIKey)
        }

        settings.fishVoiceReferenceID = referenceTrimmed
        dismiss()
    }

    private func validateFishKey() async {
        let trimmed = fishKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        validatingFishKey = true
        fishKeyStatus = nil
        let ok = await FishAudioVoice.validate(apiKey: trimmed)
        validatingFishKey = false
        fishKeyStatus = ok ? "Key works." : "That key didn't authenticate."
    }
}
