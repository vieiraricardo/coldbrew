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

    private static let typeFloatLE: UInt32 = 0x666C7420 // "flt "
    private static let typeFPE2: UInt32 = 0x66706532    // "fpe2"
    private static let typeSP78: UInt32 = 0x73703738    // "sp78"
    private static let typeUI8: UInt32 = 0x75693820     // "ui8 "
    private static let typeUI16: UInt32 = 0x75693136    // "ui16"
    private static let typeUI32: UInt32 = 0x75693332    // "ui32"

    static func decodeNumeric(typeCode: UInt32, bytes: UnsafeRawBufferPointer) -> Double? {
        switch typeCode {
        case typeFloatLE where bytes.count >= 4:
            let bits = UInt32(bytes[0])
                | (UInt32(bytes[1]) << 8)
                | (UInt32(bytes[2]) << 16)
                | (UInt32(bytes[3]) << 24)
            let value = Double(Float(bitPattern: bits))
            return value.isFinite ? value : nil
        case typeFPE2 where bytes.count >= 2:
            let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            return Double(raw) / 4.0
        case typeSP78 where bytes.count >= 2:
            let raw = Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
            return Double(raw) / 256.0
        case typeUI8 where !bytes.isEmpty:
            return Double(bytes[0])
        case typeUI16 where bytes.count >= 2:
            return Double((UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
        case typeUI32 where bytes.count >= 4:
            let raw = (UInt32(bytes[0]) << 24)
                | (UInt32(bytes[1]) << 16)
                | (UInt32(bytes[2]) << 8)
                | UInt32(bytes[3])
            return Double(raw)
        default:
            return nil
        }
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
    private static let keyAlphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")
    private static let excludedIntelCPUKeys: Set<String> = ["TCDX", "TCHP", "TCMb", "TCMz"]

    private enum CachedKeyDescriptor {
        case found(fourCC: UInt32, dataSize: UInt32, dataType: UInt32)
        case missing
    }

    private let lock = NSLock()
    private var connection: io_connect_t = 0
    private var cachedAllTemperatureKeys: [String]?
    private var cachedTrackedKeys: [String] = []
    private var cachedLiveECoreKeys: [String] = []
    private var cachedLivePCoreKeys: [String] = []
    private var cachedLiveGPUKeys: [String] = []
    private var cachedKeyDescriptors: [String: CachedKeyDescriptor] = [:]
    private var cachedFanCount: Int?
    private var cachedFanBounds: [Int: (min: Double, max: Double)] = [:]
    private var cachedUsesPerFanMode: Bool?
    private lazy var cachedHardwareModel: String = Self.queryHardwareModelName()
    private lazy var cachedSSDModel: String = Self.querySSDModelName()

    /// Apple Silicon SMC exposes each E/P core and GPU cluster as consecutive key groups
    /// (e.g., `Tp00`/`Tp01`/`Tp02` or `Tg0W`/`Tg0X`) where only the trailing key tracks live temperature.
    nonisolated static func extractLiveKeys(prefix: String, from keys: [String]) -> [String] {
        let ranked = keys.compactMap { key -> (key: String, rank: Int)? in
            guard key.hasPrefix(prefix), let rank = keyRank(key) else { return nil }
            return (key, rank)
        }
        .sorted { $0.rank < $1.rank }

        var groups: [[String]] = []
        var previousRank: Int?
        for item in ranked {
            if let prev = previousRank, item.rank == prev + 1, !groups.isEmpty {
                groups[groups.count - 1].append(item.key)
            } else {
                groups.append([item.key])
            }
            previousRank = item.rank
        }
        return groups.compactMap(\.last)
    }

    private nonisolated static func keyRank(_ key: String) -> Int? {
        let chars = Array(key)
        guard chars.count == 4,
              let first = keyAlphabet.firstIndex(of: chars[2]),
              let second = keyAlphabet.firstIndex(of: chars[3]) else {
            return nil
        }
        return first * keyAlphabet.count + second
    }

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

    private func keyDescriptor(for name: String) -> (fourCC: UInt32, dataSize: UInt32, dataType: UInt32)? {
        if let cached = cachedKeyDescriptors[name] {
            switch cached {
            case .found(let fourCC, let dataSize, let dataType):
                return (fourCC, dataSize, dataType)
            case .missing:
                return nil
            }
        }
        let fourCC = SMCValueCodec.fourCC(name)
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = fourCC
        input.data8 = kSMCGetKeyInfo
        guard callSMC(input: &input, output: &output) == KERN_SUCCESS,
              output.result == 0,
              output.keyInfo.dataSize > 0 else {
            cachedKeyDescriptors[name] = .missing
            return nil
        }
        cachedKeyDescriptors[name] = .found(
            fourCC: fourCC,
            dataSize: output.keyInfo.dataSize,
            dataType: output.keyInfo.dataType
        )
        return (fourCC, output.keyInfo.dataSize, output.keyInfo.dataType)
    }

    private func readKey(_ name: String) -> (type: String, bytes: [UInt8])? {
        guard let descriptor = keyDescriptor(for: name) else { return nil }
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = descriptor.fourCC
        input.keyInfo.dataSize = descriptor.dataSize
        input.data8 = kSMCReadKey

        guard callSMC(input: &input, output: &output) == KERN_SUCCESS, output.result == 0 else {
            return nil
        }

        var tuple = output.bytes
        let count = min(Int(descriptor.dataSize), 32)
        let bytes = withUnsafeBytes(of: &tuple) { Array($0.prefix(count)) }
        return (SMCValueCodec.fourCCString(descriptor.dataType), bytes)
    }

    private func readDouble(_ name: String) -> Double? {
        guard let descriptor = keyDescriptor(for: name) else { return nil }
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = descriptor.fourCC
        input.keyInfo.dataSize = descriptor.dataSize
        input.data8 = kSMCReadKey

        guard callSMC(input: &input, output: &output) == KERN_SUCCESS, output.result == 0 else {
            return nil
        }

        var tuple = output.bytes
        let count = min(Int(descriptor.dataSize), 32)
        return withUnsafeBytes(of: &tuple) { raw in
            let bounded = UnsafeRawBufferPointer(start: raw.baseAddress, count: count)
            return SMCValueCodec.decodeNumeric(typeCode: descriptor.dataType, bytes: bounded)
        }
    }

    private func readAllFans() -> [FanReading] {
        let count: Int
        if let cachedFanCount {
            count = cachedFanCount
        } else {
            guard let countVal = readDouble("FNum") else { return [] }
            let parsed = Int(countVal)
            guard parsed > 0, parsed <= 8 else { return [] }
            cachedFanCount = parsed
            count = parsed
        }

        let usesPerFanMode: Bool
        if let cachedUsesPerFanMode {
            usesPerFanMode = cachedUsesPerFanMode
        } else {
            let supportsPerFan = keyDescriptor(for: "F0Md") != nil
            cachedUsesPerFanMode = supportsPerFan
            usesPerFanMode = supportsPerFan
        }

        let manualMask: UInt16?
        if usesPerFanMode {
            manualMask = nil
        } else if let (_, bytes) = readKey("FS! "), bytes.count >= 2 {
            manualMask = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
        } else {
            manualMask = nil
        }

        var readings: [FanReading] = []
        readings.reserveCapacity(count)
        for idx in 0..<count {
            let current = readDouble("F\(idx)Ac") ?? 0
            let bounds: (min: Double, max: Double)
            if let cachedBounds = cachedFanBounds[idx] {
                bounds = cachedBounds
            } else {
                let minRPM = readDouble("F\(idx)Mn") ?? 1200
                let maxRPM = readDouble("F\(idx)Mx") ?? 6000
                bounds = (minRPM, maxRPM)
                cachedFanBounds[idx] = bounds
            }
            let target = readDouble("F\(idx)Tg") ?? current

            let isManual: Bool
            if usesPerFanMode, let mode = readDouble("F\(idx)Md") {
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
                    minRPM: bounds.min,
                    maxRPM: bounds.max,
                    targetRPM: target,
                    isManual: isManual
                )
            )
        }
        return readings
    }

    private func discoverTemperatureKeys() -> [String] {
        if cachedAllTemperatureKeys != nil {
            return cachedTrackedKeys
        }
        guard let countDouble = readDouble("#KEY") else { return [] }
        let total = Int(countDouble)
        guard total > 0, total < 10_000 else { return [] }

        var allKeys: [String] = []
        allKeys.reserveCapacity(256)
        for index in 0..<total {
            var input = SMCKeyData()
            var output = SMCKeyData()
            input.data8 = kSMCGetKeyFromIndex
            input.data32 = UInt32(index)
            if callSMC(input: &input, output: &output) == KERN_SUCCESS {
                let name = SMCValueCodec.fourCCString(output.key)
                if name.hasPrefix("T") {
                    allKeys.append(name)
                }
            }
        }

        let liveE = Self.extractLiveKeys(prefix: "Te", from: allKeys)
        let liveP = Self.extractLiveKeys(prefix: "Tp", from: allKeys)
        let liveG = Self.extractLiveKeys(prefix: "Tg", from: allKeys)

        cachedLiveECoreKeys = liveE
        cachedLivePCoreKeys = liveP
        cachedLiveGPUKeys = liveG

        let staticInterest: Set<String> = [
            "TCMb", "TCMz", "TPVD", "TPSP", "TPMP",
            "TB0T", "TB1T", "TB2T",
            "TaLP", "TaLT", "TaRF", "TaRT", "TaTP",
            "TW0P", "Ts0P", "Ts1P"
        ]
        let intelAndAuxiliary = allKeys.filter { key in
            if key.hasPrefix("TC"), !Self.excludedIntelCPUKeys.contains(key) { return true }
            if key.hasPrefix("TG") { return true }
            if key.hasPrefix("TPD") || key.hasPrefix("TRD") || key.hasPrefix("TH0") { return true }
            return staticInterest.contains(key)
        }

        var ordered: [String] = []
        var seen: Set<String> = []
        for key in (liveE + liveP + liveG + intelAndAuxiliary) where seen.insert(key).inserted {
            ordered.append(key)
        }

        cachedAllTemperatureKeys = allKeys
        cachedTrackedKeys = ordered
        return ordered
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

        // CPU Cores (using deduplicated live keys on Apple Silicon; TC* on Intel)
        let appleSiliconECores = cachedLiveECoreKeys.filter { temps[$0] != nil }
        let appleSiliconPCores = cachedLivePCoreKeys.filter { temps[$0] != nil }
        let intelCPUTemps = temps.compactMap { key, value -> Double? in
            guard key.hasPrefix("TC"), !Self.excludedIntelCPUKeys.contains(key) else { return nil }
            return value
        }
        let allLiveCPUTemps = (appleSiliconECores + appleSiliconPCores).compactMap { temps[$0] } + intelCPUTemps

        let cpuAverage: Double?
        if !allLiveCPUTemps.isEmpty {
            cpuAverage = allLiveCPUTemps.reduce(0, +) / Double(allLiveCPUTemps.count)
        } else {
            cpuAverage = temps["TCMz"] ?? temps["TCMb"]
        }
        if let cpuAverage {
            result.append(TemperatureSensor(id: "cpu-core-avg", name: "CPU Core Average", temperatureC: cpuAverage, category: .cpu, emphasis: .strong))
        }

        for (idx, key) in appleSiliconECores.enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "cpu-e-\(idx)", name: "CPU Efficiency Core \(idx + 1)", temperatureC: value, category: .cpu, isHighlighted: false))
            }
        }
        for (idx, key) in appleSiliconPCores.enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "cpu-p-\(idx)", name: "CPU Performance Core \(idx + 1)", temperatureC: value, category: .cpu, isHighlighted: false))
            }
        }

        // GPU Clusters
        let appleSiliconGPUKeys = cachedLiveGPUKeys.filter { temps[$0] != nil }
        let intelGPUKeys = temps.keys.filter { $0.hasPrefix("TG") }.sorted()
        let gpuKeys = !appleSiliconGPUKeys.isEmpty ? appleSiliconGPUKeys : intelGPUKeys
        let gpuTemps = gpuKeys.compactMap { temps[$0] }
        let gpuAverage = gpuTemps.isEmpty ? nil : gpuTemps.reduce(0, +) / Double(gpuTemps.count)

        for (idx, key) in gpuKeys.enumerated() {
            if let value = temps[key] {
                result.append(TemperatureSensor(id: "gpu-cluster-\(idx)", name: "GPU Cluster \(idx + 1)", temperatureC: value, category: .gpu, isHighlighted: false))
            }
        }
        if let gpuAverage {
            result.append(TemperatureSensor(id: "gpu-cluster-avg", name: "GPU Cluster Average", temperatureC: gpuAverage, category: .gpu, emphasis: .medium))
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
        return L10n.tr("sensor.internal_ssd")
    }
}
