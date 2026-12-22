// Flås "Night ride" theme. Mirrors theme/tokens.json.
// Font names assume the static Exo 2 files from Google Fonts are added to the
// watch target and listed under "Fonts provided by application" (UIAppFonts).

import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum FlasColor {
    static let ground   = Color(hex: 0x04070C)
    static let panel    = Color(hex: 0x0C1826)
    static let line     = Color(hex: 0x1B2C40)
    static let idle     = Color(hex: 0x23435C)
    static let dim      = Color(hex: 0x8DA3B8)
    static let white    = Color(hex: 0xEAF6FF)
    static let ice      = Color(hex: 0x6FE3FF)
    static let iceLight = Color(hex: 0xB9F1FF)
    static let iceGlow  = Color(hex: 0x35C8FF)
    static let steel    = Color(hex: 0x4F7DB3)
    static let amber    = Color(hex: 0xFFB347)
    static let red      = Color(hex: 0xFF5A6E)
    /// Outline of a neutral header chip (CONTROL, ENGINE).
    static let chipLine = Color(hex: 0x2A405A)
}

// ZoneState lives in FlasCore; its colour is in Components.swift.

enum FlasFont {
    /// Numbers that move: Extra Bold Italic.
    static func number(_ size: CGFloat) -> Font { .custom("Exo2-ExtraBoldItalic", size: size) }
    /// Labels: Semi Bold, set in capitals with wide tracking.
    /// 11 pt is the floor: anything smaller can't be read mid-ride.
    static func label(_ size: CGFloat = 11) -> Font { .custom("Exo2-SemiBold", size: size) }
    /// Sentences.
    static func body(_ size: CGFloat = 14) -> Font { .custom("Exo2-Medium", size: size) }
}

extension View {
    /// The one glow a screen is allowed: apply only to the live in-zone value.
    func flasGlow(_ on: Bool = true) -> some View {
        shadow(color: on ? FlasColor.iceGlow.opacity(0.65) : .clear, radius: 9)
    }

    func flasLabel() -> some View {
        font(FlasFont.label()).tracking(0.8).textCase(.uppercase).foregroundStyle(FlasColor.dim)
    }

    /// A list row on the theme's navy panel, so lists, tiles and option rows read as one surface.
    func flasRow() -> some View {
        listRowBackground(RoundedRectangle(cornerRadius: 14).fill(FlasColor.panel))
    }
}
