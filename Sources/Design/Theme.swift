import SwiftUI

/// Minimal design tokens. Dark by default (Info.plist forces it), warm
/// off-white text on near-black ink with a single accent used for the mic
/// button and active states — deliberately quiet so the transcript is the
/// centrepiece.
enum Theme {
    static let background = Color(red: 0x10 / 255, green: 0x12 / 255, blue: 0x14 / 255)
    static let surface = Color(red: 0x1A / 255, green: 0x1D / 255, blue: 0x20 / 255)
    static let hairline = Color(red: 0x2A / 255, green: 0x2E / 255, blue: 0x33 / 255)

    static let textPrimary = Color(red: 0xF0 / 255, green: 0xEC / 255, blue: 0xE4 / 255)
    static let textSecondary = Color(red: 0xF0 / 255, green: 0xEC / 255, blue: 0xE4 / 255).opacity(0.55)
    static let userText = Color(red: 0xB8 / 255, green: 0xC0 / 255, blue: 0xC8 / 255)

    /// Warm sand accent — matches the assets AccentColor.
    static let accent = Color(red: 0x6E / 255, green: 0x9C / 255, blue: 0xB8 / 255)
    static let accentSoft = Color(red: 0x6E / 255, green: 0x9C / 255, blue: 0xB8 / 255).opacity(0.15)

    static let danger = Color(red: 0xE5 / 255, green: 0x53 / 255, blue: 0x3C / 255)
}
