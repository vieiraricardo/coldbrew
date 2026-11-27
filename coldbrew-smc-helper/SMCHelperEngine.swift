import Foundation
import IOKit

private let kSMCHandleYPCEvent: UInt32 = 2
private let kSMCReadKey: UInt8 = 5
private let kSMCWriteKey: UInt8 = 6
private let kSMCGetKeyInfo: UInt8 = 9

private typealias SMCBytes = (
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
)

private struct SMCKeyData {
    struct Version {
        var major: UInt8 = 0
        var minor: UInt8 = 0
        var build: UInt8 = 0
        var reserved: UInt8 = 0
        var release: UInt16 = 0
    }

    struct LimitData {
        var version: UInt16 = 0
        var length: UInt16 = 0
        var cpu: UInt32 = 0
        var gpu: UInt32 = 0
        var mem: UInt32 = 0
    }

    struct KeyInfo {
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

enum SMCHelperError: Error, LocalizedError {
    case layoutMismatch
    case openFailed(kern_return_t)
    case invalidFanIndex(Int, Int)
    case keyNotFound(String)
    case unsupportedType(String, String)
    case smcCallFailed(String, kern_return_t, UInt8)

    var errorDescription: String? {
        switch self {
        case .layoutMismatch:
            return "Estrutura SMCKeyData inválida (esperado 80 bytes)."
        case .openFailed(let status):
            return "Falha ao abrir AppleSMC (\(status))."
        case .invalidFanIndex(let index, let total):
            return "Índice de ventoinha inválido: \(index) (total: \(total))."
        case .keyNotFound(let key):
            return "Chave SMC ausente: \(key)."
        case .unsupportedType(let key, let type):
            return "Tipo SMC não suportado em \(key): \(type)."
        case .smcCallFailed(let key, let kr, let result):
            return "Falha SMC em \(key) (kern=\(kr), result=\(result))."
        }
    }
}

final class SMCHelperEngine {
    private let lock = NSLock()
    private var connection: io_connect_t = 0

    init() {}

    deinit {
        closeConnection()
    }

    func setFanTargetRPM(fanIndex: Int, rpm: Double) throws {
        try lock.withLock {
            try ensureOpen()
            let count = try readFanCount()
            guard fanIndex >= 0, fanIndex < count else {
                throw SMCHelperError.invalidFanIndex(fanIndex, count)
            }

            let minRPM = try readRPMKey("F\(fanIndex)Mn")
            let maxRPM = try readRPMKey("F\(fanIndex)Mx")
            let lower = min(minRPM, maxRPM)
            let upper = max(minRPM, maxRPM)
            let clamped = min(max(rpm, lower), upper)

            // Some Intel Macs require Ftst = 1 before manual fan control unlocks
            if hasKey("Ftst") {
                try? writeKey("Ftst", bytes: [1])
            }

            let modeKey = "F\(fanIndex)Md"
            if hasKey(modeKey) {
                try writeKey(modeKey, bytes: [1])
            } else if hasKey("FS! ") {
                let (_, raw) = try readKey("FS! ")
                let currentMask: UInt16 = raw.count >= 2 ? (UInt16(raw[0]) << 8) | UInt16(raw[1]) : 0
                let updatedMask = currentMask | UInt16(1 << fanIndex)
                try writeKey("FS! ", bytes: [UInt8((updatedMask >> 8) & 0xFF), UInt8(updatedMask & 0xFF)])
            }

            let targetKey = "F\(fanIndex)Tg"
            let info = try readKeyInfo(targetKey)
            let typeName = fourCCString(info.dataType)

            switch typeName {
            case "flt ":
                let bits = Float(clamped).bitPattern
                let payload: [UInt8] = [
                    UInt8(bits & 0xFF),
                    UInt8((bits >> 8) & 0xFF),
                    UInt8((bits >> 16) & 0xFF),
                    UInt8((bits >> 24) & 0xFF)
                ]
                try writeKey(targetKey, bytes: payload)
            case "fpe2":
                let scaled = UInt16(min(max((clamped * 4.0).rounded(), 0), Double(UInt16.max)))
                let payload: [UInt8] = [
                    UInt8((scaled >> 8) & 0xFF),
                    UInt8(scaled & 0xFF)
                ]
                try writeKey(targetKey, bytes: payload)
            default:
                throw SMCHelperError.unsupportedType(targetKey, typeName)
            }
        }
    }

    func setFanAutomatic(fanIndex: Int) throws {
        try lock.withLock {
            try ensureOpen()
            let count = try readFanCount()
            guard fanIndex >= 0, fanIndex < count else {
                throw SMCHelperError.invalidFanIndex(fanIndex, count)
            }

            let modeKey = "F\(fanIndex)Md"
            if hasKey(modeKey) {
                try writeKey(modeKey, bytes: [0])
            } else if hasKey("FS! ") {
                let (_, raw) = try readKey("FS! ")
                let currentMask: UInt16 = raw.count >= 2 ? (UInt16(raw[0]) << 8) | UInt16(raw[1]) : 0
                let updatedMask = currentMask & ~UInt16(1 << fanIndex)
                try writeKey("FS! ", bytes: [UInt8((updatedMask >> 8) & 0xFF), UInt8(updatedMask & 0xFF)])
            }
        }
    }

    func restoreAllFansAutomatic() throws {
        try lock.withLock {
            try ensureOpen()
            let count = try readFanCount()
            var lastError: Error?

            for fanIndex in 0..<count {
                do {
                    let modeKey = "F\(fanIndex)Md"
                    if hasKey(modeKey) {
                        try writeKey(modeKey, bytes: [0])
                    } else if hasKey("FS! ") {
                        try writeKey("FS! ", bytes: [0, 0])
                    }
                } catch {
                    lastError = error
                }
            }

            if hasKey("Ftst") {
                try? writeKey("Ftst", bytes: [0])
            }

            if let lastError {
                throw lastError
            }
        }
    }

    // MARK: - Private SMC Operations

    private func ensureOpen() throws {
        guard MemoryLayout<SMCKeyData>.size == 80 else {
            throw SMCHelperError.layoutMismatch
        }
        if connection != 0 {
            return
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else {
            throw SMCHelperError.openFailed(KERN_FAILURE)
        }
        defer { IOObjectRelease(service) }

        var conn: io_connect_t = 0
        let kr = IOServiceOpen(service, mach_task_self_, 0, &conn)
        guard kr == KERN_SUCCESS else {
            throw SMCHelperError.openFailed(kr)
        }
        connection = conn
    }

    private func closeConnection() {
        lock.lock()
        defer { lock.unlock() }
        if connection != 0 {
            IOServiceClose(connection)
            connection = 0
        }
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

    private func hasKey(_ name: String) -> Bool {
        (try? readKeyInfo(name)) != nil
    }

    private func readKeyInfo(_ name: String) throws -> SMCKeyData.KeyInfo {
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = fourCC(name)
        input.data8 = kSMCGetKeyInfo
        let kr = callSMC(input: &input, output: &output)
        guard kr == KERN_SUCCESS, output.result == 0, output.keyInfo.dataSize > 0 else {
            throw SMCHelperError.keyNotFound(name)
        }
        return output.keyInfo
    }

    private func readKey(_ name: String) throws -> (type: String, bytes: [UInt8]) {
        let info = try readKeyInfo(name)
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = fourCC(name)
        input.keyInfo.dataSize = info.dataSize
        input.data8 = kSMCReadKey

        let kr = callSMC(input: &input, output: &output)
        guard kr == KERN_SUCCESS, output.result == 0 else {
            throw SMCHelperError.smcCallFailed(name, kr, output.result)
        }

        var tuple = output.bytes
        let count = min(Int(info.dataSize), 32)
        let bytes = withUnsafeBytes(of: &tuple) { Array($0.prefix(count)) }
        return (fourCCString(info.dataType), bytes)
    }

    private func writeKey(_ name: String, bytes: [UInt8]) throws {
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = fourCC(name)
        input.data8 = kSMCWriteKey
        input.keyInfo.dataSize = UInt32(bytes.count)
        input.bytes = makeBytes(bytes)

        let kr = callSMC(input: &input, output: &output)
        guard kr == KERN_SUCCESS, output.result == 0 else {
            throw SMCHelperError.smcCallFailed(name, kr, output.result)
        }
    }

    private func readFanCount() throws -> Int {
        let (_, bytes) = try readKey("FNum")
        guard let first = bytes.first else {
            throw SMCHelperError.keyNotFound("FNum")
        }
        return Int(first)
    }

    private func readRPMKey(_ name: String) throws -> Double {
        let (type, bytes) = try readKey(name)
        switch type {
        case "flt " where bytes.count >= 4:
            let bits = UInt32(bytes[0])
                | (UInt32(bytes[1]) << 8)
                | (UInt32(bytes[2]) << 16)
                | (UInt32(bytes[3]) << 24)
            return Double(Float(bitPattern: bits))
        case "fpe2" where bytes.count >= 2:
            let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            return Double(raw) / 4.0
        default:
            throw SMCHelperError.unsupportedType(name, type)
        }
    }

    private func fourCC(_ s: String) -> UInt32 {
        s.utf8.prefix(4).reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private func fourCCString(_ code: UInt32) -> String {
        let chars: [UInt8] = [
            UInt8((code >> 24) & 0xFF),
            UInt8((code >> 16) & 0xFF),
            UInt8((code >> 8) & 0xFF),
            UInt8(code & 0xFF)
        ]
        return String(bytes: chars, encoding: .ascii) ?? ""
    }

    private func makeBytes(_ data: [UInt8]) -> SMCBytes {
        var tuple: SMCBytes = (
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        )
        withUnsafeMutableBytes(of: &tuple) { raw in
            for i in 0..<min(data.count, 32) {
                raw[i] = data[i]
            }
        }
        return tuple
    }
}
