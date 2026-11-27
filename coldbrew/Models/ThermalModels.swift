import Foundation

nonisolated enum FanMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic
    case smart
    case manual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Automático"
        case .smart: return "Inteligente"
        case .manual: return "Personalizado"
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
        case .gentle: return "Suave"
        case .balanced: return "Equilibrada"
        case .aggressive: return "Agressiva"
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
    let isHighlighted: Bool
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
            return ("Ventoinha", "Fan")
        }
        if totalCount == 2 {
            return index == 0
                ? ("Ventoinha esquerda", "Esq")
                : ("Ventoinha direita", "Dir")
        }
        return ("Ventoinha \(index + 1)", "F\(index + 1)")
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
        return fans.map(\.currentRPM).reduce(0, +) / Double(fans.count)
    }

    var minFanRPM: Double {
        fans.map(\.minRPM).min() ?? 1200
    }

    var maxFanRPM: Double {
        fans.map(\.maxRPM).max() ?? 6000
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
            ManualFanPreset(id: "silence", title: "Silêncio", rpm: silence),
            ManualFanPreset(id: "medium", title: "Médio", rpm: medium),
            ManualFanPreset(id: "cool", title: "Frio", rpm: cool),
            ManualFanPreset(id: "max", title: "Máx.", rpm: maximum)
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
        case .indefinite: return "Indefinido"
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
            return String(format: "%d.%03d", thousands, remainder)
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

    static func temperatureWhole(_ celsius: Double) -> String {
        "\(Int(celsius.rounded()))"
    }

    static func remainingDuration(_ remainingSeconds: TimeInterval?) -> String {
        guard let remainingSeconds else {
            return "indefinido"
        }
        let totalSeconds = max(0, Int(remainingSeconds.rounded(.down)))
        if totalSeconds < 60 {
            return "< 1m restante"
        }
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m restantes"
        }
        return "\(minutes)m restantes"
    }
}
