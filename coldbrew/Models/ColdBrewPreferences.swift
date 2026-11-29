import AppKit
import Carbon.HIToolbox
import Foundation

nonisolated enum AppAppearance: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L10n.tr("appearance.system")
        case .light: return L10n.tr("appearance.light")
        case .dark: return L10n.tr("appearance.dark")
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

nonisolated enum PreferencesTab: String, CaseIterable, Identifiable, Sendable {
    case general
    case smartCurve
    case menuBar
    case awake

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L10n.tr("preferences.tab.general.title")
        case .smartCurve: return L10n.tr("preferences.tab.smart_curve.title")
        case .menuBar: return L10n.tr("preferences.tab.menu_bar.title")
        case .awake: return L10n.tr("preferences.tab.awake.title")
        }
    }

    var subtitle: String {
        switch self {
        case .general: return L10n.tr("preferences.tab.general.subtitle")
        case .smartCurve: return L10n.tr("preferences.tab.smart_curve.subtitle")
        case .menuBar: return L10n.tr("preferences.tab.menu_bar.subtitle")
        case .awake: return L10n.tr("preferences.tab.awake.subtitle")
        }
    }
}

nonisolated enum ReferenceThermalSensor: String, CaseIterable, Codable, Identifiable, Sendable {
    case cpuCoreAverage
    case maxCpuGpu
    case gpuClusterAverage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpuCoreAverage: return "CPU Core Average"
        case .maxCpuGpu: return L10n.tr("sensor.ref.max_cpu_gpu")
        case .gpuClusterAverage: return "GPU Cluster Average"
        }
    }
}

nonisolated enum SmartIdleBehavior: String, CaseIterable, Codable, Identifiable, Sendable {
    case minimumRPM
    case macOSAutomatic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .minimumRPM: return L10n.tr("smart_idle.minimum_rpm")
        case .macOSAutomatic: return L10n.tr("smart_idle.macos_automatic")
        }
    }
}

nonisolated enum MenuBarRPMFormat: String, CaseIterable, Codable, Identifiable, Sendable {
    case compact
    case full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact: return L10n.tr("menu_bar.rpm_format.compact")
        case .full: return L10n.tr("menu_bar.rpm_format.full")
        }
    }
}

nonisolated struct GlobalShortcut: Codable, Equatable, Sendable {
    let keyCode: UInt32
    let modifiers: UInt32

    static let carbonCommandModifier = UInt32(cmdKey)
    static let carbonShiftModifier = UInt32(shiftKey)
    static let carbonOptionModifier = UInt32(optionKey)
    static let carbonControlModifier = UInt32(controlKey)

    static let defaultToggleAwake = GlobalShortcut(
        keyCode: UInt32(kVK_ANSI_C),
        modifiers: carbonControlModifier | carbonOptionModifier
    )

    static let defaultTogglePopover = GlobalShortcut(
        keyCode: UInt32(kVK_ANSI_F),
        modifiers: carbonControlModifier | carbonOptionModifier
    )

    var displayString: String {
        var result = ""
        if (modifiers & Self.carbonControlModifier) != 0 { result += "⌃" }
        if (modifiers & Self.carbonOptionModifier) != 0 { result += "⌥" }
        if (modifiers & Self.carbonShiftModifier) != 0 { result += "⇧" }
        if (modifiers & Self.carbonCommandModifier) != 0 { result += "⌘" }
        result += Self.keyLabel(for: keyCode)
        return result
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var carbon: UInt32 = 0
        if flags.contains(.control) { carbon |= carbonControlModifier }
        if flags.contains(.option) { carbon |= carbonOptionModifier }
        if flags.contains(.shift) { carbon |= carbonShiftModifier }
        if flags.contains(.command) { carbon |= carbonCommandModifier }
        return carbon
    }

    static func from(event: NSEvent) -> GlobalShortcut? {
        let code = UInt32(event.keyCode)
        if modifierOnlyKeyCodes.contains(code) {
            return nil
        }
        let mods = carbonModifiers(from: event.modifierFlags.intersection(.deviceIndependentFlagsMask))
        let requiredMask = carbonControlModifier | carbonOptionModifier | carbonCommandModifier
        guard (mods & requiredMask) != 0 else {
            return nil
        }
        return GlobalShortcut(keyCode: code, modifiers: mods)
    }

    private static let modifierOnlyKeyCodes: Set<UInt32> = [
        54, 55, 56, 57, 58, 59, 60, 61, 62, 63
    ]

    private static func keyLabel(for keyCode: UInt32) -> String {
        keyLabels[keyCode] ?? "#\(keyCode)"
    }

    private static let keyLabels: [UInt32: String] = [
        UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
        UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
        UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
        UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
        UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
        UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
        UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
        UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
        UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
        UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
        UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
        UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
        UInt32(kVK_ANSI_9): "9",
        UInt32(kVK_Space): "Space",
        UInt32(kVK_Return): "↩",
        UInt32(kVK_Tab): "⇥",
        UInt32(kVK_Escape): "⎋",
        UInt32(kVK_Delete): "⌫",
        UInt32(kVK_ForwardDelete): "⌦",
        UInt32(kVK_LeftArrow): "←",
        UInt32(kVK_RightArrow): "→",
        UInt32(kVK_UpArrow): "↑",
        UInt32(kVK_DownArrow): "↓",
        UInt32(kVK_F1): "F1", UInt32(kVK_F2): "F2", UInt32(kVK_F3): "F3",
        UInt32(kVK_F4): "F4", UInt32(kVK_F5): "F5", UInt32(kVK_F6): "F6",
        UInt32(kVK_F7): "F7", UInt32(kVK_F8): "F8", UInt32(kVK_F9): "F9",
        UInt32(kVK_F10): "F10", UInt32(kVK_F11): "F11", UInt32(kVK_F12): "F12",
        UInt32(kVK_ANSI_Minus): "-",
        UInt32(kVK_ANSI_Equal): "=",
        UInt32(kVK_ANSI_LeftBracket): "[",
        UInt32(kVK_ANSI_RightBracket): "]",
        UInt32(kVK_ANSI_Backslash): "\\",
        UInt32(kVK_ANSI_Semicolon): ";",
        UInt32(kVK_ANSI_Quote): "'",
        UInt32(kVK_ANSI_Comma): ",",
        UInt32(kVK_ANSI_Period): ".",
        UInt32(kVK_ANSI_Slash): "/",
        UInt32(kVK_ANSI_Grave): "`"
    ]
}

nonisolated struct ColdBrewPreferences: Codable, Equatable, Sendable {
    var appearance: AppAppearance = .system
    var launchFanMode: FanMode = .automatic
    var temperatureUnit: TemperatureUnit = .celsius
    var pollingIntervalSeconds: TimeInterval = 2.0
    var referenceSensor: ReferenceThermalSensor = .cpuCoreAverage
    var safetyThresholdC: Double = 92.0
    var toggleAwakeShortcut: GlobalShortcut? = .defaultToggleAwake
    var togglePopoverShortcut: GlobalShortcut? = .defaultTogglePopover

    var defaultSmartProfile: SmartCurveProfile = .balanced
    var smartDeadbandRPM: Double = 60.0
    var smartIdleBehavior: SmartIdleBehavior = .minimumRPM

    var showMenuBarTemperature: Bool = true
    var showMenuBarRPM: Bool = true
    var showMenuBarAwakeDot: Bool = true
    var menuBarRPMFormat: MenuBarRPMFormat = .compact

    var defaultAwakeDuration: AwakeDuration = .hours2
    var defaultAllowDisplayDim: Bool = false
    var activateAwakeOnLaunch: Bool = false

    static let `default` = ColdBrewPreferences()

    static let pollingIntervalOptions: [TimeInterval] = [1, 2, 3, 5, 10]
    static let safetyThresholdOptionsC: [Double] = [85, 88, 90, 92, 95, 98]
    static let smartDeadbandOptionsRPM: [Double] = [40, 60, 100, 150]

    static let defaultsKey = "coldbrew.preferences.v1"
    static let legacyTemperatureUnitKey = "coldbrew.temperatureUnit"

    private enum CodingKeys: String, CodingKey {
        case appearance
        case launchFanMode
        case temperatureUnit
        case pollingIntervalSeconds
        case referenceSensor
        case safetyThresholdC
        case toggleAwakeShortcut
        case togglePopoverShortcut
        case defaultSmartProfile
        case smartDeadbandRPM
        case smartIdleBehavior
        case showMenuBarTemperature
        case showMenuBarRPM
        case showMenuBarAwakeDot
        case menuBarRPMFormat
        case defaultAwakeDuration
        case defaultAllowDisplayDim
        case activateAwakeOnLaunch
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self.default
        appearance = try container.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? defaults.appearance
        launchFanMode = try container.decodeIfPresent(FanMode.self, forKey: .launchFanMode) ?? defaults.launchFanMode
        temperatureUnit = try container.decodeIfPresent(TemperatureUnit.self, forKey: .temperatureUnit) ?? defaults.temperatureUnit
        pollingIntervalSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .pollingIntervalSeconds) ?? defaults.pollingIntervalSeconds
        referenceSensor = try container.decodeIfPresent(ReferenceThermalSensor.self, forKey: .referenceSensor) ?? defaults.referenceSensor
        safetyThresholdC = try container.decodeIfPresent(Double.self, forKey: .safetyThresholdC) ?? defaults.safetyThresholdC
        toggleAwakeShortcut = container.contains(.toggleAwakeShortcut)
            ? try container.decodeIfPresent(GlobalShortcut.self, forKey: .toggleAwakeShortcut)
            : defaults.toggleAwakeShortcut
        togglePopoverShortcut = container.contains(.togglePopoverShortcut)
            ? try container.decodeIfPresent(GlobalShortcut.self, forKey: .togglePopoverShortcut)
            : defaults.togglePopoverShortcut
        defaultSmartProfile = try container.decodeIfPresent(SmartCurveProfile.self, forKey: .defaultSmartProfile) ?? defaults.defaultSmartProfile
        smartDeadbandRPM = try container.decodeIfPresent(Double.self, forKey: .smartDeadbandRPM) ?? defaults.smartDeadbandRPM
        smartIdleBehavior = try container.decodeIfPresent(SmartIdleBehavior.self, forKey: .smartIdleBehavior) ?? defaults.smartIdleBehavior
        showMenuBarTemperature = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarTemperature) ?? defaults.showMenuBarTemperature
        showMenuBarRPM = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarRPM) ?? defaults.showMenuBarRPM
        showMenuBarAwakeDot = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarAwakeDot) ?? defaults.showMenuBarAwakeDot
        menuBarRPMFormat = try container.decodeIfPresent(MenuBarRPMFormat.self, forKey: .menuBarRPMFormat) ?? defaults.menuBarRPMFormat
        defaultAwakeDuration = try container.decodeIfPresent(AwakeDuration.self, forKey: .defaultAwakeDuration) ?? defaults.defaultAwakeDuration
        defaultAllowDisplayDim = try container.decodeIfPresent(Bool.self, forKey: .defaultAllowDisplayDim) ?? defaults.defaultAllowDisplayDim
        activateAwakeOnLaunch = try container.decodeIfPresent(Bool.self, forKey: .activateAwakeOnLaunch) ?? defaults.activateAwakeOnLaunch
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(appearance, forKey: .appearance)
        try container.encode(launchFanMode, forKey: .launchFanMode)
        try container.encode(temperatureUnit, forKey: .temperatureUnit)
        try container.encode(pollingIntervalSeconds, forKey: .pollingIntervalSeconds)
        try container.encode(referenceSensor, forKey: .referenceSensor)
        try container.encode(safetyThresholdC, forKey: .safetyThresholdC)
        try container.encode(toggleAwakeShortcut, forKey: .toggleAwakeShortcut)
        try container.encode(togglePopoverShortcut, forKey: .togglePopoverShortcut)
        try container.encode(defaultSmartProfile, forKey: .defaultSmartProfile)
        try container.encode(smartDeadbandRPM, forKey: .smartDeadbandRPM)
        try container.encode(smartIdleBehavior, forKey: .smartIdleBehavior)
        try container.encode(showMenuBarTemperature, forKey: .showMenuBarTemperature)
        try container.encode(showMenuBarRPM, forKey: .showMenuBarRPM)
        try container.encode(showMenuBarAwakeDot, forKey: .showMenuBarAwakeDot)
        try container.encode(menuBarRPMFormat, forKey: .menuBarRPMFormat)
        try container.encode(defaultAwakeDuration, forKey: .defaultAwakeDuration)
        try container.encode(defaultAllowDisplayDim, forKey: .defaultAllowDisplayDim)
        try container.encode(activateAwakeOnLaunch, forKey: .activateAwakeOnLaunch)
    }

    static func load(from defaults: UserDefaults = .standard) -> ColdBrewPreferences {
        if let data = defaults.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(ColdBrewPreferences.self, from: data) {
            return decoded
        }

        var prefs = ColdBrewPreferences.default
        if let legacyRaw = defaults.string(forKey: legacyTemperatureUnitKey),
           let legacyUnit = TemperatureUnit(rawValue: legacyRaw) {
            prefs.temperatureUnit = legacyUnit
        }
        return prefs
    }

    func save(to defaults: UserDefaults = .standard) {
        if let encoded = try? JSONEncoder().encode(self) {
            defaults.set(encoded, forKey: Self.defaultsKey)
        }
        defaults.set(temperatureUnit.rawValue, forKey: Self.legacyTemperatureUnitKey)
    }
}
