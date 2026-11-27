import Foundation
import IOKit

nonisolated private let kSMCHandleYPCEvent: UInt32 = 2
nonisolated private let kSMCReadKey: UInt8 = 5
nonisolated private let kSMCGetKeyFromIndex: UInt8 = 8
nonisolated private let kSMCGetKeyInfo: UInt8 = 9

typealias SMCBytes = (
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
)

nonisolated struct SMCKeyData: Sendable {
    struct Version: Sendable {
        var major: UInt8 = 0
        var minor: UInt8 = 0
        var build: UInt8 = 0
        var reserved: UInt8 = 0
        var release: UInt16 = 0
    }

    struct LimitData: Sendable {
        var version: UInt16 = 0
        var length: UInt16 = 0
        var cpu: UInt32 = 0
        var gpu: UInt32 = 0
        var mem: UInt32 = 0
    }

    struct KeyInfo: Sendable {
        var dataSize: UInt32 = 0
        var dataType: UInt32 = 0
        var dataAttributes: UInt8 = 0
        private var padding1: UInt8 = 0
        private var padding2: UInt8 = 0
        private var padding3: UInt8 = 0
    }

    var key: UInt32 = 0
    var vers = Version()
    private var versPadding: UInt16 = 0
    var pLimitData = LimitData()
    var keyInfo = KeyInfo()
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    private var data8Padding: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: SMCBytes = (
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    )
}

nonisolated enum SMCValueCodec {
    static func fourCC(_ s: String) -> UInt32 {
        s.utf8.prefix(4).reduce(0) { ($0 << 8) | UInt32($1) }
    }

    static func fourCCString(_ code: UInt32) -> String {
        let chars: [UInt8] = [
            UInt8((code >> 24) & 0xFF),
            UInt8((code >> 16) & 0xFF),
            UInt8((code >> 8) & 0xFF),
            UInt8(code & 0xFF)
        ]
        return String(bytes: chars, encoding: .ascii) ?? ""
    }

    static func decodeFloatLE(_ bytes: [UInt8]) -> Double? {
        guard bytes.count >= 4 else { return nil }
        let bits = UInt32(bytes[0])
            | (UInt32(bytes[1]) << 8)
            | (UInt32(bytes[2]) << 16)
            | (UInt32(bytes[3]) << 24)
        let value = Double(Float(bitPattern: bits))
        return value.isFinite ? value : nil
    }

    static func encodeFloatLE(_ value: Double) -> [UInt8] {
        let bits = Float(value).bitPattern
        return [
            UInt8(bits & 0xFF),
            UInt8((bits >> 8) & 0xFF),
            UInt8((bits >> 16) & 0xFF),
            UInt8((bits >> 24) & 0xFF)
        ]
    }

    static func decodeFPE2(_ bytes: [UInt8]) -> Double? {
        guard bytes.count >= 2 else { return nil }
        let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
        return Double(raw) / 4.0
    }

    static func encodeFPE2(_ rpm: Double) -> [UInt8] {
        let raw = UInt16(min(max((rpm * 4.0).rounded(), 0), Double(UInt16.max)))
        return [UInt8((raw >> 8) & 0xFF), UInt8(raw & 0xFF)]
    }

    static func decodeSP78(_ bytes: [UInt8]) -> Double? {
        guard bytes.count >= 2 else { return nil }
        let raw = Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
        return Double(raw) / 256.0
    }

    static func decodeNumeric(type: String, bytes: [UInt8]) -> Double? {
        switch type {
        case "flt ":
            return decodeFloatLE(bytes)
        case "fpe2":
            return decodeFPE2(bytes)
        case "sp78":
            return decodeSP78(bytes)
        case "ui8 " where !bytes.isEmpty:
            return Double(bytes[0])
        case "ui16" where bytes.count >= 2:
            return Double((UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
        case "ui32" where bytes.count >= 4:
            let raw = (UInt32(bytes[0]) << 24)
                | (UInt32(bytes[1]) << 16)
                | (UInt32(bytes[2]) << 8)
                | UInt32(bytes[3])
            return Double(raw)
        default:
            return nil
        }
    }
}

nonisolated final class SMCClient {
    private let lock = NSLock()
    private var connection: io_connect_t = 0
    private var cachedTemperatureKeys: [String]?
    private var cachedKeyInfo: [String: SMCKeyData.KeyInfo] = [:]
    private lazy var cachedHardwareModel: String = Self.queryHardwareModelName()
    private lazy var cachedSSDModel: String = Self.querySSDModelName()

    deinit {
        close()
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        if connection != 0 {
            IOServiceClose(connection)
            connection = 0
        }
    }

    func readTelemetrySnapshot() -> TelemetrySnapshot {
        lock.withLock {
            guard ensureOpen() else {
                return .empty
            }

            let fans = readAllFans()
            let rawTemps = readAllValidTemperatures()
            let sensors = buildCuratedSensors(from: rawTemps)

            let cpuTemp = sensors.first(where: { $0.id == "cpu-core-avg" })?.temperatureC
                ?? rawTemps["TCMz"]
                ?? rawTemps["TCMb"]
                ?? rawTemps["TC0P"]
                ?? 0

            let previewIDs = ["cpu-core-avg", "gpu-cluster-avg", "power-manager-die-avg", "ssd-primary"]
            let previewSensors = previewIDs.compactMap { id in
                sensors.first(where: { $0.id == id })
            }

            return TelemetrySnapshot(
                cpuTemperatureC: cpuTemp,
                fans: fans,
                previewSensors: previewSensors,
                allSensors: sensors,
                hardwareModelName: cachedHardwareModel,
                isAvailable: !fans.isEmpty || !sensors.isEmpty
            )
        }
    }

    // MARK: - Private SMC Access

    private func ensureOpen() -> Bool {
        guard MemoryLayout<SMCKeyData>.size == 80 else {
            return false
        }
        if connection != 0 {
            return true
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }

        var conn: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &conn) == KERN_SUCCESS else {
            return false
        }
        connection = conn
        return true
    }

    private func callSMC(input: inout SMCKeyData, output: inout SMCKeyData) -> kern_return_t {
        var outputSize = MemoryLayout<SMCKeyData>.size
        return IOConnectCallStructMethod(
            connection,
            kSMCHandleYPCEvent,
            &input,
            MemoryLayout<SMCKeyData>.size,
            &output,
            &outputSize
        )
    }

    private func keyInfo(for name: String) -> SMCKeyData.KeyInfo? {
        if let cached = cachedKeyInfo[name] {
            return cached
        }
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = SMCValueCodec.fourCC(name)
        input.data8 = kSMCGetKeyInfo
        guard callSMC(input: &input, output: &output) == KERN_SUCCESS,
              output.result == 0,
              output.keyInfo.dataSize > 0 else {
            return nil
        }
        cachedKeyInfo[name] = output.keyInfo
        return output.keyInfo
    }

    private func readKey(_ name: String) -> (type: String, bytes: [UInt8])? {
        guard let info = keyInfo(for: name) else { return nil }
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = SMCValueCodec.fourCC(name)
        input.keyInfo.dataSize = info.dataSize
        input.data8 = kSMCReadKey

        guard callSMC(input: &input, output: &output) == KERN_SUCCESS, output.result == 0 else {
            return nil
        }

        var tuple = output.bytes
        let count = min(Int(info.dataSize), 32)
        let bytes = withUnsafeBytes(of: &tuple) { Array($0.prefix(count)) }
        return (SMCValueCodec.fourCCString(info.dataType), bytes)
    }

    private func readDouble(_ name: String) -> Double? {
        guard let (type, bytes) = readKey(name) else { return nil }
        return SMCValueCodec.decodeNumeric(type: type, bytes: bytes)
    }

    private func readAllFans() -> [FanReading] {
        guard let countVal = readDouble("FNum") else { return [] }
        let count = Int(countVal)
        guard count > 0, count <= 8 else { return [] }

        let manualMask: UInt16? = {
            guard let (_, bytes) = readKey("FS! "), bytes.count >= 2 else { return nil }
            return (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
        }()

        var readings: [FanReading] = []
        for idx in 0..<count {
            let current = readDouble("F\(idx)Ac") ?? 0
            let minRPM = readDouble("F\(idx)Mn") ?? 1200
            let maxRPM = readDouble("F\(idx)Mx") ?? 6000
            let target = readDouble("F\(idx)Tg") ?? current

            let isManual: Bool
            if let mode = readDouble("F\(idx)Md") {
                isManual = Int(mode) == 1
            } else if let mask = manualMask {
                isManual = (mask & UInt16(1 << idx)) != 0
            } else {
                isManual = false
            }

            let labels = FanReading.labels(forIndex: idx, totalCount: count)
            readings.append(
                FanReading(
                    id: idx,
                    label: labels.label,
                    shortLabel: labels.shortLabel,
                    currentRPM: current,
                    minRPM: minRPM,
                    maxRPM: maxRPM,
                    targetRPM: target,
                    isManual: isManual
                )
            )
        }
        return readings
    }

    private func discoverTemperatureKeys() -> [String] {
        if let cachedTemperatureKeys {
            return cachedTemperatureKeys
        }
        guard let countDouble = readDouble("#KEY") else { return [] }
        let total = Int(countDouble)
        guard total > 0, total < 10_000 else { return [] }

        var keys: [String] = []
        keys.reserveCapacity(256)
        for index in 0..<total {
            var input = SMCKeyData()
            var output = SMCKeyData()
            input.data8 = kSMCGetKeyFromIndex
            input.data32 = UInt32(index)
            if callSMC(input: &input, output: &output) == KERN_SUCCESS {
                let name = SMCValueCodec.fourCCString(output.key)
                if name.hasPrefix("T") {
                    keys.append(name)
                }
            }
        }
        cachedTemperatureKeys = keys
        return keys
    }

    private func readAllValidTemperatures() -> [String: Double] {
        let keys = discoverTemperatureKeys()
        var values: [String: Double] = [:]
        values.reserveCapacity(keys.count)

        for key in keys {
            guard let temp = readDouble(key), temp >= 15.0, temp <= 125.0 else {
                continue
            }
            values[key] = temp
        }
        return values
    }

    private func buildCuratedSensors(from temps: [String: Double]) -> [TemperatureSensor] {
        var result: [TemperatureSensor] = []

        func average(prefixes: [String], excluding: [String] = []) -> Double? {
            let matching = temps.compactMap { key, value -> Double? in
                guard prefixes.contains(where: { key.hasPrefix($0) }),
                      !excluding.contains(where: { key.hasPrefix($0) }) else {
                    return nil
                }
                return value
            }
            guard !matching.isEmpty else { return nil }
            return matching.reduce(0, +) / Double(matching.count)
        }

        // Airflow
        if let left = temps["TaLP"] ?? temps["TaLT"] {
            result.append(TemperatureSensor(id: "airflow-left", name: "Airflow Left", temperatureC: left, category: .airflow, isHighlighted: false))
        }
        if let right = temps["TaRF"] ?? temps["TaRT"] {
            result.append(TemperatureSensor(id: "airflow-right", name: "Airflow Right", temperatureC: right, category: .airflow, isHighlighted: false))
        }

        // Wireless / Airport
        if let airport = temps["TW0P"] {
            result.append(TemperatureSensor(id: "airport-proximity", name: "Airport Proximity", temperatureC: airport, category: .wireless, isHighlighted: false))
        }

        // Battery
        if let battery = temps["TB0T"] {
            result.append(TemperatureSensor(id: "battery-main", name: "Battery", temperatureC: battery, category: .battery, isHighlighted: false))
        }
        if let batteryGauge = temps["TB1T"] ?? temps["TB2T"] {
            result.append(TemperatureSensor(id: "battery-gauge", name: "Battery Gas Gauge", temperatureC: batteryGauge, category: .battery, isHighlighted: false))
        }

        // CPU Cores
        let cpuKeys = temps.keys.filter {
            $0.hasPrefix("Tp") || $0.hasPrefix("Te") || $0.hasPrefix("TC")
        }.sorted()
        let appleSiliconPCores = cpuKeys.filter { $0.hasPrefix("Tp") }
        let appleSiliconECores = cpuKeys.filter { $0.hasPrefix("Te") }

        let cpuAverage = average(prefixes: ["Tp", "Te", "TC"], excluding: ["TCDX", "TCHP"])
            ?? temps["TCMz"]
            ?? temps["TCMb"]
        if let cpuAverage {
            result.append(TemperatureSensor(id: "cpu-core-avg", name: "CPU Core Average", temperatureC: cpuAverage, category: .cpu, isHighlighted: true))
        }

        for (idx, key) in appleSiliconECores.prefix(4).enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "cpu-e-\(idx)", name: "CPU Efficiency Core \(idx + 1)", temperatureC: value, category: .cpu, isHighlighted: false))
            }
        }
        for (idx, key) in appleSiliconPCores.prefix(8).enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "cpu-p-\(idx)", name: "CPU Performance Core \(idx + 1)", temperatureC: value, category: .cpu, isHighlighted: false))
            }
        }

        // GPU Clusters
        let gpuKeys = temps.keys.filter { $0.hasPrefix("Tg") || $0.hasPrefix("TG") }.sorted()
        let gpuAverage = average(prefixes: ["Tg", "TG"])
        for (idx, key) in gpuKeys.prefix(4).enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "gpu-cluster-\(idx)", name: "GPU Cluster \(idx + 1)", temperatureC: value, category: .gpu, isHighlighted: false))
            }
        }
        if let gpuAverage {
            result.append(TemperatureSensor(id: "gpu-cluster-avg", name: "GPU Cluster Average", temperatureC: gpuAverage, category: .gpu, isHighlighted: true))
        }

        // Power Manager & Supply
        let powerDieAvg = average(prefixes: ["TPD", "TRD"]) ?? temps["TPVD"]
        if let powerDieAvg {
            result.append(TemperatureSensor(id: "power-manager-die-avg", name: "Power Manager Die Average", temperatureC: powerDieAvg, category: .power, isHighlighted: false))
        }
        if let powerSupply = temps["TPSP"] ?? temps["TPMP"] {
            result.append(TemperatureSensor(id: "power-supply-proximity", name: "Power Supply Proximity", temperatureC: powerSupply, category: .power, isHighlighted: false))
        }

        // Trackpad
        if let trackpad = temps["Ts0P"] ?? temps["Ts1P"] {
            result.append(TemperatureSensor(id: "trackpad", name: "Trackpad", temperatureC: trackpad, category: .trackpad, isHighlighted: false))
        }
        if let actuator = temps["TaTP"] ?? temps["Ts1P"] {
            result.append(TemperatureSensor(id: "trackpad-actuator", name: "Trackpad Actuator", temperatureC: actuator, category: .trackpad, isHighlighted: false))
        }

        // SSD / NAND
        if let ssdTemp = average(prefixes: ["TH0"]) {
            result.append(TemperatureSensor(id: "ssd-primary", name: cachedSSDModel, temperatureC: ssdTemp, category: .disk, isHighlighted: false))
        }

        return result
    }

    private static func queryHardwareModelName() -> String {
        let deviceTreeProduct = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        if deviceTreeProduct != 0 {
            defer { IOObjectRelease(deviceTreeProduct) }
            if let name = readStringProperty("product-name", from: deviceTreeProduct) {
                return name
            }
        }

        let platformService = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        if platformService != 0 {
            defer { IOObjectRelease(platformService) }
            if let name = readStringProperty("product-name", from: platformService) {
                return name
            }
        }

        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var raw = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &raw, &size, nil, 0)
        let identifier = String(cString: raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return identifier.isEmpty ? "Mac" : identifier
    }

    private static func readStringProperty(_ key: String, from entry: io_registry_entry_t) -> String? {
        guard let rawValue = IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        if let string = rawValue as? String {
            let trimmed = string.trimmingCharacters(in: .controlCharacters.union(.whitespacesAndNewlines))
            return trimmed.isEmpty ? nil : trimmed
        }
        if let data = rawValue as? Data,
           let decoded = String(data: data, encoding: .utf8) {
            let trimmed = decoded.trimmingCharacters(in: .controlCharacters.union(.whitespacesAndNewlines))
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    private static func querySSDModelName() -> String {
        var iterator: io_iterator_t = 0
        let kr = IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleNVMeController"), &iterator)
        guard kr == KERN_SUCCESS else { return "SSD Interno" }
        defer { IOObjectRelease(iterator) }

        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            if let model = IORegistryEntrySearchCFProperty(
                entry,
                kIOServicePlane,
                "Model Number" as CFString,
                kCFAllocatorDefault,
                IOOptionBits(kIORegistryIterateRecursively)
            ) as? String {
                let cleaned = model.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    return cleaned
                }
            }
        }
        return "SSD Interno"
    }
}
