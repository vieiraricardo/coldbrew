import AppKit
import Carbon.HIToolbox
import Foundation

nonisolated enum PreferencesTab: String, CaseIterable, Identifiable, Sendable {
    case general
    case smartCurve
    case menuBar
    case awake

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "Geral"
        case .smartCurve: return "Curva inteligente"
        case .menuBar: return "Barra de menu"
        case .awake: return "Manter desperto"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "Inicialização, leitura de sensores e proteção térmica"
        case .smartCurve: return "Perfil padrão, visualização da curva e sensibilidade das ventoinhas"
        case .menuBar: return "Informações exibidas ao lado do ícone na barra superior"
        case .awake: return "Duração padrão e comportamento do display ao manter o Mac ativo"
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
        case .maxCpuGpu: return "CPU / GPU (máximo)"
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
        case .minimumRPM: return "Rotação mínima"
        case .macOSAutomatic: return "Controle do macOS"
        }
    }
}

nonisolated enum MenuBarRPMFormat: String, CaseIterable, Codable, Identifiable, Sendable {
    case compact
    case full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact: return "Compacto"
        case .full: return "Completo"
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
