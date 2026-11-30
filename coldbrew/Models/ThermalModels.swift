import Foundation

nonisolated enum FanMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic
    case smart
    case manual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return L10n.tr("mode.automatic")
        case .smart: return L10n.tr("mode.smart")
        case .manual: return L10n.tr("mode.manual")
        }
    }
}

nonisolated enum SmartCurveProfile: String, CaseIterable, Codable, Sendable, Identifiable {
    case gentle
    case balanced
    case aggressive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gentle: return L10n.tr("profile.gentle")
        case .balanced: return L10n.tr("profile.balanced")
        case .aggressive: return L10n.tr("profile.aggressive")
        }
    }

    var startTemperatureC: Double {
        switch self {
        case .gentle: return 58
        case .balanced: return 52
        case .aggressive: return 46
        }
    }
}

nonisolated enum TemperatureUnit: String, CaseIterable, Codable, Sendable, Identifiable {
    case celsius
    case fahrenheit

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }

    func convert(fromCelsius celsius: Double) -> Double {
        switch self {
        case .celsius: return celsius
        case .fahrenheit: return (celsius * 9.0 / 5.0) + 32.0
        }
    }
}

nonisolated enum PopoverPage: String, Sendable {
    case overview
    case sensors
}

nonisolated enum SensorEmphasis: String, Codable, Sendable {
    case none
    case medium
    case strong
}

nonisolated enum SensorCategory: String, Codable, Sendable {
    case cpu
    case gpu
    case power
    case disk
    case airflow
    case battery
    case wireless
    case trackpad
    case other
}

nonisolated struct TemperatureSensor: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let temperatureC: Double
    let category: SensorCategory
    let emphasis: SensorEmphasis

    var isHighlighted: Bool {
        emphasis != .none
    }

    init(
        id: String,
        name: String,
        temperatureC: Double,
        category: SensorCategory,
        emphasis: SensorEmphasis = .none
    ) {
        self.id = id
        self.name = name
        self.temperatureC = temperatureC
        self.category = category
        self.emphasis = emphasis
    }

    init(
        id: String,
        name: String,
        temperatureC: Double,
        category: SensorCategory,
        isHighlighted: Bool
    ) {
        self.init(
            id: id,
            name: name,
            temperatureC: temperatureC,
            category: category,
            emphasis: isHighlighted ? .strong : .none
        )
    }
}

nonisolated struct FanReading: Identifiable, Equatable, Sendable {
    let id: Int
    let label: String
    let shortLabel: String
    let currentRPM: Double
    let minRPM: Double
    let maxRPM: Double
    let targetRPM: Double
    let isManual: Bool

    static func labels(forIndex index: Int, totalCount: Int) -> (label: String, shortLabel: String) {
        if totalCount <= 1 {
            return (L10n.tr("fan.single.label"), L10n.tr("fan.single.short"))
        }
        if totalCount == 2 {
            return index == 0
                ? (L10n.tr("fan.left.label"), L10n.tr("fan.left.short"))
                : (L10n.tr("fan.right.label"), L10n.tr("fan.right.short"))
        }
        return (L10n.fmt("fan.indexed.label", index + 1), "F\(index + 1)")
    }
}

nonisolated struct FanSpec: Identifiable, Equatable, Sendable {
    let id: Int
    let label: String
    let minRPM: Double
    let maxRPM: Double

    init(reading: FanReading) {
        self.id = reading.id
        self.label = reading.label
        self.minRPM = reading.minRPM
        self.maxRPM = reading.maxRPM
    }
}

nonisolated struct TelemetrySnapshot: Equatable, Sendable {
    let cpuTemperatureC: Double
    let fans: [FanReading]
    let previewSensors: [TemperatureSensor]
    let allSensors: [TemperatureSensor]
    let hardwareModelName: String
    let isAvailable: Bool

    var totalSensorCount: Int {
        allSensors.count
    }

    var averageFanRPM: Double {
        guard !fans.isEmpty else { return 0 }
        return fans.reduce(0) { $0 + $1.currentRPM } / Double(fans.count)
    }

    var minFanRPM: Double {
        fans.min(by: { $0.minRPM < $1.minRPM })?.minRPM ?? 1200
    }

    var maxFanRPM: Double {
        fans.max(by: { $0.maxRPM < $1.maxRPM })?.maxRPM ?? 6000
    }

    var fanLoadPercentage: Int {
        let maxRPM = max(maxFanRPM, 1)
        let pct = (averageFanRPM / maxRPM) * 100.0
        return min(max(Int(pct.rounded()), 0), 100)
    }

    var thermalBarProgress: Double {
        let clamped = min(max((cpuTemperatureC - 40.0) / 55.0, 0.04), 1.0)
        return clamped
    }

    var headerSubtitle: String {
        hardwareModelName
    }

    static let empty = TelemetrySnapshot(
        cpuTemperatureC: 0,
        fans: [],
        previewSensors: [],
        allSensors: [],
        hardwareModelName: "Mac",
        isAvailable: false
    )
}

nonisolated struct ManualFanPreset: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let rpm: Double

    static func presets(minRPM: Double, maxRPM: Double) -> [ManualFanPreset] {
        let lower = min(minRPM, maxRPM)
        let upper = max(minRPM, maxRPM)
        let span = max(0, upper - lower)

        func round100(_ value: Double) -> Double {
            (value / 100.0).rounded() * 100.0
        }

        let silence = min(max(round100(lower + span * 0.08), lower), upper)
        let medium = min(max(round100(lower + span * 0.42), silence), upper)
        let cool = min(max(round100(lower + span * 0.71), medium), upper)
        let maximum = upper

        return [
            ManualFanPreset(id: "silence", title: L10n.tr("preset.silence"), rpm: silence),
            ManualFanPreset(id: "medium", title: L10n.tr("preset.medium"), rpm: medium),
            ManualFanPreset(id: "cool", title: L10n.tr("preset.cool"), rpm: cool),
            ManualFanPreset(id: "max", title: L10n.tr("preset.max"), rpm: maximum)
        ]
    }
}

nonisolated enum AwakeDuration: String, CaseIterable, Codable, Sendable, Identifiable {
    case indefinite
    case minutes30
    case hours1
    case hours2

    var id: String { rawValue }

    var title: String {
        switch self {
        case .indefinite: return L10n.tr("awake.duration.indefinite")
        case .minutes30: return "30m"
        case .hours1: return "1h"
        case .hours2: return "2h"
        }
    }

    var seconds: TimeInterval? {
        switch self {
        case .indefinite: return nil
        case .minutes30: return 30 * 60
        case .hours1: return 60 * 60
        case .hours2: return 2 * 60 * 60
        }
    }
}

nonisolated enum ColdBrewFormatter {
    static func rpmGrouped(_ rpm: Double) -> String {
        let rounded = max(0, Int(rpm.rounded()))
        let thousands = rounded / 1000
        let remainder = rounded % 1000
        if thousands > 0 {
            let separator = L10n.tr("formatter.thousands_separator")
            return "\(thousands)\(separator)" + String(format: "%03d", remainder)
        }
        return "\(rounded)"
    }

    static func rpmCompact(_ rpm: Double) -> String {
        let clamped = max(0, rpm)
        if clamped >= 1000 {
            let kilo = clamped / 1000.0
            let tenths = (kilo * 10).rounded() / 10.0
            return String(format: "%.1fk", tenths)
        }
        return "\(Int(clamped.rounded()))"
    }

    static func temperatureWhole(_ celsius: Double, unit: TemperatureUnit = .celsius) -> String {
        "\(Int(unit.convert(fromCelsius: celsius).rounded()))"
    }

    static func temperatureWithDegree(_ celsius: Double, unit: TemperatureUnit = .celsius) -> String {
        "\(temperatureWhole(celsius, unit: unit))°"
    }

    static func temperatureWithUnit(_ celsius: Double, unit: TemperatureUnit = .celsius) -> String {
        "\(temperatureWhole(celsius, unit: unit))\(unit.symbol)"
    }

    static func remainingDuration(_ remainingSeconds: TimeInterval?) -> String {
        guard let remainingSeconds else {
            return L10n.tr("formatter.remaining.indefinite")
        }
        let totalSeconds = max(0, Int(remainingSeconds.rounded(.down)))
        if totalSeconds < 60 {
            return L10n.tr("formatter.remaining.under_one_minute")
        }
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        if hours > 0 {
            return L10n.fmt("formatter.remaining.hours_minutes", hours, minutes)
        }
        return L10n.fmt("formatter.remaining.minutes", minutes)
    }
}
