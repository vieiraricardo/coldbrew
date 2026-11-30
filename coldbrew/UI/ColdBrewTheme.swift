import AppKit
import SwiftUI

nonisolated struct ColdBrewPalette: Equatable, Sendable {
    let bgBase: Color
    let surfaceGlass: Color
    let surfaceGlassSnapshot: Color
    let surfaceElevated: Color
    let wellBackground: Color
    let segmentedTrackFill: Color
    let footerFill: Color
    let preferencesSidebarFill: Color
    let preferencesSidebarSnapshotFill: Color
    let preferencesContentOverlay: Color

    let borderGlass: Color
    let topInnerHighlight: Color
    let preferencesTopInnerHighlight: Color
    let borderSubtle: Color
    let borderActiveControl: Color
    let borderActiveSegment: Color
    let preferencesActiveSegmentBorder: Color

    let elevatedShadowColor: Color
    let elevatedShadowRadius: CGFloat
    let elevatedShadowY: CGFloat
    let chipShadowColor: Color
    let chipShadowRadius: CGFloat
    let chipShadowY: CGFloat

    let textPrimary: Color
    let textSecondary: Color
    let textMuted: Color
    let textMonoMuted: Color

    let accentCool: Color
    let accentCurve: Color
    let accentBrew: Color

    let curveAreaTop: Color
    let curveBaseline: Color
    let curveGridLine: Color
    let curveGridBase: Color
    let curveDeltaLine: Color
    let curveActiveDotFill: Color
    let curveActiveDotStroke: Color
    let curveActiveHalo: Color

    let trackFill: Color
    let thermalBarGradientStart: Color
    let thermalBarGradientEnd: Color
    let sliderTrackFill: Color
    let sliderActiveFill: Color
    let sliderThumbFill: Color
    let sliderThumbBorder: Color
    let sliderThumbShadow: Color
    let sliderHaloColor: Color

    let toggleActiveTrack: Color
    let toggleActiveKnob: Color
    let toggleInactiveTrackRegular: Color
    let toggleInactiveTrackCompact: Color
    let toggleInactiveTrackHoverDelta: Double
    let toggleInactiveTrackBase: Color
    let toggleInactiveKnobRegular: Color
    let toggleInactiveKnobCompact: Color
    let toggleActiveKnobShadow: Color
    let toggleInactiveKnobShadow: Color

    let chipInactiveFill: Color
    let chipInactiveBorder: Color
    let controlFill: Color
    let controlBorder: Color
    let controlRecordingFill: Color
    let badgeFill: Color
    let badgeBorder: Color
    let badgeSubtleFill: Color
    let badgeSubtleBorder: Color
    let awakeBadgeInactiveFill: Color
    let awakeBadgeInactiveBorder: Color
    let awakeBadgeActiveFill: Color
    let awakeBadgeActiveBorder: Color
    let resetButtonFill: Color
    let resetButtonBorder: Color
    let keycapFill: Color
    let keycapBorder: Color

    let interactiveOverlayBase: Color
    let hoverBrightnessLift: Double
    let ghostHoverBrightnessLift: Double

    let sensorZebraFill: Color
    let sensorStrongFill: Color
    let sensorHoverFill: Color
    let sensorStrongHoverFill: Color

    let menuBarPreviewFill: Color
    let menuBarPreviewBorder: Color
    let menuBarActivePillFill: Color
    let menuBarActivePillBorder: Color

    let brandPrimary: Color
    let brandOutline: Color
    let brandSecondary: Color
    let slidersKnobCenter: Color

    let windowControlPrimaryFill: Color
    let windowControlPrimaryBorder: Color
    let windowControlSecondaryFill: Color
    let windowControlSecondaryBorder: Color

    static let dark = ColdBrewPalette(
        bgBase: Color(hex: 0x0B0D10),
        surfaceGlass: Color(red: 18 / 255, green: 22 / 255, blue: 29 / 255, opacity: 0.46),
        surfaceGlassSnapshot: Color(red: 18 / 255, green: 22 / 255, blue: 29 / 255, opacity: 0.84),
        surfaceElevated: Color.white.opacity(0.12),
        wellBackground: Color.white.opacity(0.035),
        segmentedTrackFill: Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255, opacity: 0.34),
        footerFill: Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255, opacity: 0.18),
        preferencesSidebarFill: Color(red: 9 / 255, green: 12 / 255, blue: 16 / 255, opacity: 0.24),
        preferencesSidebarSnapshotFill: Color(red: 9 / 255, green: 12 / 255, blue: 16 / 255, opacity: 0.30),
        preferencesContentOverlay: .clear,
        borderGlass: Color.white.opacity(0.14),
        topInnerHighlight: Color.white.opacity(0.18),
        preferencesTopInnerHighlight: Color.white.opacity(0.16),
        borderSubtle: Color.white.opacity(0.08),
        borderActiveControl: Color.white.opacity(0.18),
        borderActiveSegment: Color.white.opacity(0.16),
        preferencesActiveSegmentBorder: Color.white.opacity(0.14),
        elevatedShadowColor: Color.black.opacity(0.28),
        elevatedShadowRadius: 4,
        elevatedShadowY: 2,
        chipShadowColor: .clear,
        chipShadowRadius: 0,
        chipShadowY: 0,
        textPrimary: Color(hex: 0xF2F4F7),
        textSecondary: Color(hex: 0x9AA4B2),
        textMuted: Color(hex: 0x6E7887),
        textMonoMuted: Color(hex: 0x8590A0),
        accentCool: Color(hex: 0xE2E8F0),
        accentCurve: Color(hex: 0xE8ECF2),
        accentBrew: Color(hex: 0xD8C3A5),
        curveAreaTop: Color(hex: 0xE8ECF2, opacity: 0.18),
        curveBaseline: Color(hex: 0x6E7887),
        curveGridLine: Color.white.opacity(0.06),
        curveGridBase: Color.white.opacity(0.08),
        curveDeltaLine: Color(hex: 0xF2F4F7, opacity: 0.40),
        curveActiveDotFill: Color(hex: 0xF2F4F7),
        curveActiveDotStroke: Color(hex: 0x12161D),
        curveActiveHalo: Color(hex: 0xF2F4F7, opacity: 0.18),
        trackFill: Color.white.opacity(0.08),
        thermalBarGradientStart: Color(hex: 0xF2F4F7, opacity: 0.42),
        thermalBarGradientEnd: Color(hex: 0xF2F4F7, opacity: 0.92),
        sliderTrackFill: Color.white.opacity(0.10),
        sliderActiveFill: Color(hex: 0xF2F4F7, opacity: 0.84),
        sliderThumbFill: Color(hex: 0xF2F4F7),
        sliderThumbBorder: .clear,
        sliderThumbShadow: Color.black.opacity(0.55),
        sliderHaloColor: Color.white,
        toggleActiveTrack: Color(hex: 0xE8ECF2),
        toggleActiveKnob: Color(hex: 0x12161D),
        toggleInactiveTrackRegular: Color.white.opacity(0.14),
        toggleInactiveTrackCompact: Color.white.opacity(0.12),
        toggleInactiveTrackHoverDelta: 0.04,
        toggleInactiveTrackBase: Color.white,
        toggleInactiveKnobRegular: Color(hex: 0xF2F4F7, opacity: 0.78),
        toggleInactiveKnobCompact: Color(hex: 0xF2F4F7, opacity: 0.72),
        toggleActiveKnobShadow: Color.black.opacity(0.35),
        toggleInactiveKnobShadow: .clear,
        chipInactiveFill: Color.white.opacity(0.04),
        chipInactiveBorder: Color.white.opacity(0.06),
        controlFill: Color.white.opacity(0.07),
        controlBorder: Color.white.opacity(0.12),
        controlRecordingFill: Color.white.opacity(0.13),
        badgeFill: Color.white.opacity(0.08),
        badgeBorder: Color.white.opacity(0.14),
        badgeSubtleFill: Color.white.opacity(0.05),
        badgeSubtleBorder: Color.white.opacity(0.08),
        awakeBadgeInactiveFill: Color.white.opacity(0.05),
        awakeBadgeInactiveBorder: Color.white.opacity(0.09),
        awakeBadgeActiveFill: Color.white.opacity(0.08),
        awakeBadgeActiveBorder: Color.white.opacity(0.14),
        resetButtonFill: Color.white.opacity(0.06),
        resetButtonBorder: Color.white.opacity(0.11),
        keycapFill: Color.white.opacity(0.06),
        keycapBorder: Color.white.opacity(0.08),
        interactiveOverlayBase: Color.white,
        hoverBrightnessLift: 0.03,
        ghostHoverBrightnessLift: 0.08,
        sensorZebraFill: Color.white.opacity(0.024),
        sensorStrongFill: Color.white.opacity(0.055),
        sensorHoverFill: Color.white.opacity(0.065),
        sensorStrongHoverFill: Color.white.opacity(0.095),
        menuBarPreviewFill: Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255, opacity: 0.34),
        menuBarPreviewBorder: Color.white.opacity(0.08),
        menuBarActivePillFill: Color.white.opacity(0.13),
        menuBarActivePillBorder: Color.white.opacity(0.12),
        brandPrimary: Color(hex: 0xF2F4F7),
        brandOutline: Color(hex: 0xE2E8F0),
        brandSecondary: Color(hex: 0xB8C0CC),
        slidersKnobCenter: Color(hex: 0x12161D),
        windowControlPrimaryFill: Color.white.opacity(0.18),
        windowControlPrimaryBorder: Color.white.opacity(0.10),
        windowControlSecondaryFill: Color.white.opacity(0.14),
        windowControlSecondaryBorder: Color.white.opacity(0.08)
    )

    static let light = ColdBrewPalette(
        bgBase: Color(hex: 0xDCE2EA),
        surfaceGlass: Color(red: 248 / 255, green: 250 / 255, blue: 252 / 255, opacity: 0.50),
        surfaceGlassSnapshot: Color(red: 248 / 255, green: 250 / 255, blue: 252 / 255, opacity: 0.84),
        surfaceElevated: Color.white.opacity(0.88),
        wellBackground: Color(hex: 0x0F172A, opacity: 0.045),
        segmentedTrackFill: Color(hex: 0x0F172A, opacity: 0.055),
        footerFill: Color(hex: 0x0F172A, opacity: 0.035),
        preferencesSidebarFill: Color(red: 226 / 255, green: 232 / 255, blue: 240 / 255, opacity: 0.34),
        preferencesSidebarSnapshotFill: Color(red: 226 / 255, green: 232 / 255, blue: 240 / 255, opacity: 0.68),
        preferencesContentOverlay: Color(red: 250 / 255, green: 251 / 255, blue: 253 / 255, opacity: 0.14),
        borderGlass: Color(hex: 0x0F172A, opacity: 0.12),
        topInnerHighlight: Color.white.opacity(0.85),
        preferencesTopInnerHighlight: Color.white.opacity(0.85),
        borderSubtle: Color(hex: 0x0F172A, opacity: 0.08),
        borderActiveControl: Color(hex: 0x0F172A, opacity: 0.11),
        borderActiveSegment: Color(hex: 0x0F172A, opacity: 0.10),
        preferencesActiveSegmentBorder: Color(hex: 0x0F172A, opacity: 0.10),
        elevatedShadowColor: Color(hex: 0x0F172A, opacity: 0.10),
        elevatedShadowRadius: 3,
        elevatedShadowY: 1,
        chipShadowColor: Color(hex: 0x0F172A, opacity: 0.10),
        chipShadowRadius: 3,
        chipShadowY: 1,
        textPrimary: Color(hex: 0x11161F),
        textSecondary: Color(hex: 0x525D6E),
        textMuted: Color(hex: 0x6B7688),
        textMonoMuted: Color(hex: 0x6B7688),
        accentCool: Color(hex: 0x1B222C),
        accentCurve: Color(hex: 0x1B222C),
        accentBrew: Color(hex: 0x9A6B3F),
        curveAreaTop: Color(hex: 0x1B222C, opacity: 0.14),
        curveBaseline: Color(hex: 0x8E98A8),
        curveGridLine: Color(hex: 0x0F172A, opacity: 0.07),
        curveGridBase: Color(hex: 0x0F172A, opacity: 0.10),
        curveDeltaLine: Color(hex: 0x1B222C, opacity: 0.35),
        curveActiveDotFill: Color(hex: 0x1B222C),
        curveActiveDotStroke: .white,
        curveActiveHalo: Color(hex: 0x1B222C, opacity: 0.14),
        trackFill: Color(hex: 0x0F172A, opacity: 0.12),
        thermalBarGradientStart: Color(hex: 0x1B222C, opacity: 0.52),
        thermalBarGradientEnd: Color(hex: 0x1B222C),
        sliderTrackFill: Color(hex: 0x0F172A, opacity: 0.12),
        sliderActiveFill: Color(hex: 0x1B222C),
        sliderThumbFill: .white,
        sliderThumbBorder: Color(hex: 0x0F172A, opacity: 0.16),
        sliderThumbShadow: Color(hex: 0x0F172A, opacity: 0.20),
        sliderHaloColor: Color(hex: 0x1B222C),
        toggleActiveTrack: Color(hex: 0x1B222C),
        toggleActiveKnob: .white,
        toggleInactiveTrackRegular: Color(hex: 0x0F172A, opacity: 0.14),
        toggleInactiveTrackCompact: Color(hex: 0x0F172A, opacity: 0.14),
        toggleInactiveTrackHoverDelta: 0.05,
        toggleInactiveTrackBase: Color(hex: 0x0F172A),
        toggleInactiveKnobRegular: .white,
        toggleInactiveKnobCompact: .white,
        toggleActiveKnobShadow: Color(hex: 0x0F172A, opacity: 0.22),
        toggleInactiveKnobShadow: Color(hex: 0x0F172A, opacity: 0.16),
        chipInactiveFill: Color(hex: 0x0F172A, opacity: 0.04),
        chipInactiveBorder: Color(hex: 0x0F172A, opacity: 0.07),
        controlFill: Color.white.opacity(0.68),
        controlBorder: Color(hex: 0x0F172A, opacity: 0.11),
        controlRecordingFill: Color.white.opacity(0.92),
        badgeFill: Color.white.opacity(0.72),
        badgeBorder: Color(hex: 0x0F172A, opacity: 0.10),
        badgeSubtleFill: Color(hex: 0x0F172A, opacity: 0.045),
        badgeSubtleBorder: Color(hex: 0x0F172A, opacity: 0.08),
        awakeBadgeInactiveFill: Color.white.opacity(0.54),
        awakeBadgeInactiveBorder: Color(hex: 0x0F172A, opacity: 0.09),
        awakeBadgeActiveFill: Color.white.opacity(0.82),
        awakeBadgeActiveBorder: Color(hex: 0x0F172A, opacity: 0.12),
        resetButtonFill: Color.white.opacity(0.72),
        resetButtonBorder: Color(hex: 0x0F172A, opacity: 0.11),
        keycapFill: Color(hex: 0x0F172A, opacity: 0.055),
        keycapBorder: Color(hex: 0x0F172A, opacity: 0.10),
        interactiveOverlayBase: Color(hex: 0x0F172A),
        hoverBrightnessLift: 0,
        ghostHoverBrightnessLift: 0,
        sensorZebraFill: Color(hex: 0x0F172A, opacity: 0.03),
        sensorStrongFill: Color(hex: 0x0F172A, opacity: 0.06),
        sensorHoverFill: Color(hex: 0x0F172A, opacity: 0.055),
        sensorStrongHoverFill: Color(hex: 0x0F172A, opacity: 0.09),
        menuBarPreviewFill: Color(red: 245 / 255, green: 247 / 255, blue: 250 / 255, opacity: 0.52),
        menuBarPreviewBorder: Color(hex: 0x0F172A, opacity: 0.10),
        menuBarActivePillFill: Color(hex: 0x0F172A, opacity: 0.08),
        menuBarActivePillBorder: Color(hex: 0x0F172A, opacity: 0.10),
        brandPrimary: Color(hex: 0x11161F),
        brandOutline: Color(hex: 0x1B222C),
        brandSecondary: Color(hex: 0x525D6E),
        slidersKnobCenter: Color(hex: 0xF4F7FA),
        windowControlPrimaryFill: Color(hex: 0x0F172A, opacity: 0.20),
        windowControlPrimaryBorder: Color(hex: 0x0F172A, opacity: 0.10),
        windowControlSecondaryFill: Color(hex: 0x0F172A, opacity: 0.13),
        windowControlSecondaryBorder: Color(hex: 0x0F172A, opacity: 0.08)
    )
}

enum ColdBrewTheme {
    static let popoverWidth: CGFloat = 364
    static let popoverRadius: CGFloat = 18

    nonisolated static func palette(for colorScheme: ColorScheme) -> ColdBrewPalette {
        colorScheme == .light ? .light : .dark
    }

    static let bgBase = ColdBrewPalette.dark.bgBase
    static let surfaceGlass = ColdBrewPalette.dark.surfaceGlass
    static let surfaceElevated = ColdBrewPalette.dark.surfaceElevated
    static let borderGlass = ColdBrewPalette.dark.borderGlass
    static let borderSubtle = ColdBrewPalette.dark.borderSubtle
    static let borderActiveControl = ColdBrewPalette.dark.borderActiveControl
    static let borderActiveSegment = ColdBrewPalette.dark.borderActiveSegment

    static let textPrimary = ColdBrewPalette.dark.textPrimary
    static let textSecondary = ColdBrewPalette.dark.textSecondary
    static let textMuted = ColdBrewPalette.dark.textMuted
    static let textMonoMuted = ColdBrewPalette.dark.textMonoMuted

    static let accentCool = ColdBrewPalette.dark.accentCool
    static let accentCurve = ColdBrewPalette.dark.accentCurve
    static let accentBrew = ColdBrewPalette.dark.accentBrew

    static let wellBackground = ColdBrewPalette.dark.wellBackground
    static let segmentedTrackFill = ColdBrewPalette.dark.segmentedTrackFill
    static let footerFill = ColdBrewPalette.dark.footerFill
    static let chipInactiveFill = ColdBrewPalette.dark.chipInactiveFill
    static let chipInactiveBorder = ColdBrewPalette.dark.chipInactiveBorder
    static let keycapFill = ColdBrewPalette.dark.keycapFill
    static let keycapBorder = ColdBrewPalette.dark.keycapBorder
    static let trackFill = ColdBrewPalette.dark.trackFill
    static let sliderTrackFill = ColdBrewPalette.dark.sliderTrackFill
    static let sliderActiveFill = ColdBrewPalette.dark.sliderActiveFill
    static let toggleActiveTrack = ColdBrewPalette.dark.toggleActiveTrack
    static let toggleActiveKnob = ColdBrewPalette.dark.toggleActiveKnob
}

extension AppAppearance {
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct ColdBrewAppearanceModifier: ViewModifier {
    let appearance: AppAppearance

    func body(content: Content) -> some View {
        if let preferredColorScheme = appearance.preferredColorScheme {
            content.environment(\.colorScheme, preferredColorScheme)
        } else {
            content
        }
    }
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

    static func nsMono(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        if hasJetBrainsMono {
            let descriptor = NSFontDescriptor(fontAttributes: [
                .family: "JetBrains Mono",
                .traits: [NSFontDescriptor.TraitKey.weight: weight]
            ])
            if let font = NSFont(descriptor: descriptor, size: size) {
                return font
            }
        }
        return NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    }
}

extension Color {
    nonisolated init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, opacity: opacity)
    }
}
