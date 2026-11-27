import AppKit
import SwiftUI

enum ColdBrewTheme {
    static let popoverWidth: CGFloat = 364
    static let popoverRadius: CGFloat = 18

    static let bgBase = Color(hex: 0x0B0D10)
    static let surfaceGlass = Color(red: 18 / 255, green: 22 / 255, blue: 29 / 255, opacity: 0.68)
    static let surfaceElevated = Color.white.opacity(0.12)
    static let borderGlass = Color.white.opacity(0.14)
    static let borderSubtle = Color.white.opacity(0.08)
    static let borderActiveControl = Color.white.opacity(0.18)
    static let borderActiveSegment = Color.white.opacity(0.16)

    static let textPrimary = Color(hex: 0xF2F4F7)
    static let textSecondary = Color(hex: 0x9AA4B2)
    static let textMuted = Color(hex: 0x6E7887)
    static let textMonoMuted = Color(hex: 0x8590A0)

    static let accentCool = Color(hex: 0xE2E8F0)
    static let accentCurve = Color(hex: 0xE8ECF2)
    static let accentBrew = Color(hex: 0xD8C3A5)

    static let wellBackground = Color.white.opacity(0.035)
    static let segmentedTrackFill = Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255, opacity: 0.44)
    static let footerFill = Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255, opacity: 0.26)
    static let chipInactiveFill = Color.white.opacity(0.04)
    static let chipInactiveBorder = Color.white.opacity(0.06)
    static let keycapFill = Color.white.opacity(0.06)
    static let keycapBorder = Color.white.opacity(0.08)
    static let trackFill = Color.white.opacity(0.08)
    static let sliderTrackFill = Color.white.opacity(0.10)
    static let sliderActiveFill = Color(hex: 0xF2F4F7, opacity: 0.84)
    static let toggleActiveTrack = Color(hex: 0xE8ECF2)
    static let toggleActiveKnob = Color(hex: 0x12161D)
}

enum ColdBrewFont {
    private static let hasJetBrainsMono: Bool = {
        NSFontManager.shared.availableFontFamilies.contains("JetBrains Mono")
    }()

    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if hasJetBrainsMono {
            return .custom("JetBrains Mono", size: size).weight(weight).monospacedDigit()
        }
        return .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, opacity: opacity)
    }
}
