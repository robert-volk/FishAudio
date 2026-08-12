import Foundation
import SwiftUI

/// Small persisted preferences — everything here is non-secret (secrets live
/// in Keychain).
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Keys {
        static let hasSeenFirstLaunch = "hasSeenFirstLaunch"
        static let fishVoiceReferenceID = "fishVoiceReferenceID"
    }

    /// No baked-in default: Fish Audio voice `reference_id`s are per-account
    /// hashes; there's no stable "just use the calm-female one" identifier we
    /// can hardcode here. Empty means the app falls back to the on-device
    /// voice even if a Fish Audio key is present, until a real reference_id
    /// is entered in Settings. Look one up at
    /// https://fish.audio (browse voices, filter by female + tone).
    static let defaultFishVoiceReferenceID = ""

    @Published var hasSeenFirstLaunch: Bool {
        didSet { UserDefaults.standard.set(hasSeenFirstLaunch, forKey: Keys.hasSeenFirstLaunch) }
    }

    @Published var fishVoiceReferenceID: String {
        didSet { UserDefaults.standard.set(fishVoiceReferenceID, forKey: Keys.fishVoiceReferenceID) }
    }

    private init() {
        let defaults = UserDefaults.standard
        hasSeenFirstLaunch = defaults.bool(forKey: Keys.hasSeenFirstLaunch)
        fishVoiceReferenceID = defaults.string(forKey: Keys.fishVoiceReferenceID) ?? Self.defaultFishVoiceReferenceID
    }
}
