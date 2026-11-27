import Foundation

@objc(ColdBrewSMCHelperProtocol)
nonisolated protocol ColdBrewSMCHelperProtocol {
    func getVersion(withReply reply: @escaping (String) -> Void)
    func setFanTargetRPM(fanIndex: Int, rpm: Double, withReply reply: @escaping (Bool, String?) -> Void)
    func setFanAutomatic(fanIndex: Int, withReply reply: @escaping (Bool, String?) -> Void)
    func restoreAllFansAutomatic(withReply reply: @escaping (Bool, String?) -> Void)
}

nonisolated enum FanControlError: Error, LocalizedError, Equatable {
    case userCancelled
    case helperMissingFromBundle
    case invalidBundlePath
    case installationFailed(String)
    case xpcFailed(String)

    var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "Permissão de administrador cancelada."
        case .helperMissingFromBundle:
            return "O ajudante privilegiado do Cold Brew não foi encontrado no pacote do app."
        case .invalidBundlePath:
            return "Caminho inválido do pacote do aplicativo."
        case .installationFailed(let detail):
            return "Não foi possível instalar o serviço de ventoinhas: \(detail)"
        case .xpcFailed(let detail):
            return "Falha ao aplicar rotação nas ventoinhas: \(detail)"
        }
    }
}

nonisolated final class OnceGate: @unchecked Sendable {
    private let lock = NSLock()
    private var didFire = false

    func tryEnter() -> Bool {
        lock.withLock {
            guard !didFire else { return false }
            didFire = true
            return true
        }
    }
}

nonisolated final class WeakReference<Object: AnyObject>: @unchecked Sendable {
    weak var value: Object?

    init(_ value: Object?) {
        self.value = value
    }
}

nonisolated protocol FanControlBackend: Sendable {
    func ensureAuthorized() async throws
    func setFanRPM(fanIndex: Int, rpm: Double) async throws
    func setFanAutomatic(fanIndex: Int) async throws
    func restoreAllAutomatic() async throws
}

nonisolated final class XPCPrivilegedFanController: FanControlBackend, @unchecked Sendable {
    private static let machServiceName = "rvsoftlab.coldbrew.smc-helper"
    private static let expectedVersion = "1.0.0"
    private static let installedHelperPath = "/Library/PrivilegedHelperTools/rvsoftlab.coldbrew.smc-helper"
    private static let launchDaemonPlistPath = "/Library/LaunchDaemons/rvsoftlab.coldbrew.smc-helper.plist"

    private let lock = NSLock()
    private var connection: NSXPCConnection?

    func ensureAuthorized() async throws {
        if await isCurrentHelperReady() {
            return
        }
        try await installHelperWithAdminPrompt()
        guard await isCurrentHelperReady() else {
            throw FanControlError.installationFailed("O serviço instalado não respondeu ao ping inicial.")
        }
    }

    func setFanRPM(fanIndex: Int, rpm: Double) async throws {
        try await callBoolMethod { proxy, reply in
            proxy.setFanTargetRPM(fanIndex: fanIndex, rpm: rpm, withReply: reply)
        }
    }

    func setFanAutomatic(fanIndex: Int) async throws {
        try await callBoolMethod { proxy, reply in
            proxy.setFanAutomatic(fanIndex: fanIndex, withReply: reply)
        }
    }

    func restoreAllAutomatic() async throws {
        try await callBoolMethod(timeoutSeconds: 1.5) { proxy, reply in
            proxy.restoreAllFansAutomatic(withReply: reply)
        }
    }

    // MARK: - XPC & Installation

    private func isCurrentHelperReady() async -> Bool {
        guard FileManager.default.isExecutableFile(atPath: Self.installedHelperPath) else {
            return false
        }
        let version: String? = await withCheckedContinuation { continuation in
            let conn = activeConnection()
            let gate = OnceGate()
            let complete: @Sendable (String?) -> Void = { value in
                guard gate.tryEnter() else { return }
                continuation.resume(returning: value)
            }

            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 1.5) {
                complete(nil)
            }

            let proxy = conn.remoteObjectProxyWithErrorHandler { _ in
                complete(nil)
            } as? ColdBrewSMCHelperProtocol

            guard let proxy else {
                complete(nil)
                return
            }

            proxy.getVersion { version in
                complete(version)
            }
        }
        return version == Self.expectedVersion
    }

    private func callBoolMethod(
        timeoutSeconds: TimeInterval = 2.0,
        _ invoke: @escaping (ColdBrewSMCHelperProtocol, @escaping (Bool, String?) -> Void) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let conn = activeConnection()
            let gate = OnceGate()
            let selfRef = WeakReference(self)
            let complete: @Sendable (Result<Void, Error>, Bool) -> Void = { result, resetOnFinish in
                guard gate.tryEnter() else { return }
                if resetOnFinish {
                    selfRef.value?.resetConnection()
                }
                continuation.resume(with: result)
            }

            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeoutSeconds) {
                complete(
                    .failure(FanControlError.xpcFailed("Tempo esgotado ao comunicar com o serviço de ventoinhas.")),
                    true
                )
            }

            let proxy = conn.remoteObjectProxyWithErrorHandler { error in
                complete(.failure(FanControlError.xpcFailed(error.localizedDescription)), false)
            } as? ColdBrewSMCHelperProtocol

            guard let proxy else {
                complete(.failure(FanControlError.xpcFailed("Interface XPC indisponível.")), false)
                return
            }

            invoke(proxy) { success, message in
                if success {
                    complete(.success(()), false)
                } else {
                    complete(.failure(FanControlError.xpcFailed(message ?? "Erro desconhecido.")), false)
                }
            }
        }
    }

    private func activeConnection() -> NSXPCConnection {
        lock.withLock {
            if let existing = connection {
                return existing
            }
            let conn = NSXPCConnection(machServiceName: Self.machServiceName, options: .privileged)
            conn.remoteObjectInterface = NSXPCInterface(with: ColdBrewSMCHelperProtocol.self)
            conn.invalidationHandler = { [weak self] in
                self?.lock.withLock {
                    self?.connection = nil
                }
            }
            conn.interruptionHandler = { [weak self] in
                self?.lock.withLock {
                    self?.connection = nil
                }
            }
            conn.resume()
            connection = conn
            return conn
        }
    }

    private func resetConnection() {
        lock.withLock {
            connection?.invalidate()
            connection = nil
        }
    }

    @MainActor
    private func installHelperWithAdminPrompt() async throws {
        let bundlePath = Bundle.main.bundlePath
        let helperSource = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/coldbrew-smc-helper")
            .path

        guard helperSource.hasPrefix(bundlePath),
              !helperSource.contains("\0"),
              !helperSource.contains("\n"),
              !helperSource.contains("\r") else {
            throw FanControlError.invalidBundlePath
        }

        guard FileManager.default.isExecutableFile(atPath: helperSource) else {
            throw FanControlError.helperMissingFromBundle
        }

        let plistContent = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(Self.machServiceName)</string>
            <key>ProgramArguments</key>
            <array>
                <string>\(Self.installedHelperPath)</string>
            </array>
            <key>MachServices</key>
            <dict>
                <key>\(Self.machServiceName)</key>
                <true/>
            </dict>
            <key>RunAtLoad</key>
            <false/>
        </dict>
        </plist>
        """

        let tempPlistURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("coldbrew-helper-\(UUID().uuidString).plist")
        try plistContent.write(to: tempPlistURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempPlistURL) }

        let escapedSource = shellSingleQuoted(helperSource)
        let escapedTempPlist = shellSingleQuoted(tempPlistURL.path)
        let escapedTarget = shellSingleQuoted(Self.installedHelperPath)
        let escapedLaunchPlist = shellSingleQuoted(Self.launchDaemonPlistPath)
        let escapedService = shellSingleQuoted("system/\(Self.machServiceName)")

        let shellCommand = [
            "mkdir -p /Library/PrivilegedHelperTools /Library/LaunchDaemons",
            "install -m 755 -o root -g wheel \(escapedSource) \(escapedTarget)",
            "install -m 644 -o root -g wheel \(escapedTempPlist) \(escapedLaunchPlist)",
            "launchctl bootout \(escapedService) >/dev/null 2>&1 || true",
            "launchctl bootstrap system \(escapedLaunchPlist)"
        ].joined(separator: " && ")

        let appleScriptSource = """
        do shell script "\(appleScriptStringEscaped(shellCommand))" with administrator privileges with prompt "O Cold Brew precisa de permissão de administrador para controlar as ventoinhas do Mac."
        """

        guard let script = NSAppleScript(source: appleScriptSource) else {
            throw FanControlError.installationFailed("Falha ao preparar o pedido de autorização.")
        }

        var errorInfo: NSDictionary?
        let result = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int
            if errorNumber == -128 {
                throw FanControlError.userCancelled
            }
            let message = (errorInfo[NSAppleScript.errorMessage] as? String) ?? "Erro \(errorNumber ?? -1)"
            throw FanControlError.installationFailed(message)
        }
        _ = result
        resetConnection()
    }

    private func shellSingleQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func appleScriptStringEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
