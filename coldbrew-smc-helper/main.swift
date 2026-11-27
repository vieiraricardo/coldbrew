import Foundation
import Security

final class ColdBrewSMCHelperDelegate: NSObject, NSXPCListenerDelegate, ColdBrewSMCHelperProtocol {
    private let engine = SMCHelperEngine()

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        guard isAuthorizedClient(pid: newConnection.processIdentifier) else {
            return false
        }

        newConnection.exportedInterface = NSXPCInterface(with: ColdBrewSMCHelperProtocol.self)
        newConnection.exportedObject = self
        newConnection.resume()
        return true
    }

    func getVersion(withReply reply: @escaping (String) -> Void) {
        reply(ColdBrewHelperConstants.helperVersion)
    }

    func setFanTargetRPM(fanIndex: Int, rpm: Double, withReply reply: @escaping (Bool, String?) -> Void) {
        do {
            try engine.setFanTargetRPM(fanIndex: fanIndex, rpm: rpm)
            reply(true, nil)
        } catch {
            reply(false, error.localizedDescription)
        }
    }

    func setFanAutomatic(fanIndex: Int, withReply reply: @escaping (Bool, String?) -> Void) {
        do {
            try engine.setFanAutomatic(fanIndex: fanIndex)
            reply(true, nil)
        } catch {
            reply(false, error.localizedDescription)
        }
    }

    func restoreAllFansAutomatic(withReply reply: @escaping (Bool, String?) -> Void) {
        do {
            try engine.restoreAllFansAutomatic()
            reply(true, nil)
        } catch {
            reply(false, error.localizedDescription)
        }
    }

    private func isAuthorizedClient(pid: pid_t) -> Bool {
        let attributes: [String: Any] = [kSecGuestAttributePid as String: pid]
        var guestCode: SecCode?
        guard SecCodeCopyGuestWithAttributes(nil, attributes as CFDictionary, [], &guestCode) == errSecSuccess,
              let guestCode else {
            return false
        }

        let requirementString = """
        identifier "\(ColdBrewHelperConstants.clientBundleIdentifier)" and anchor apple generic and certificate leaf[subject.OU] = "\(ColdBrewHelperConstants.teamIdentifier)"
        """
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(requirementString as CFString, [], &requirement) == errSecSuccess,
              let requirement else {
            return false
        }

        return SecCodeCheckValidity(guestCode, [], requirement) == errSecSuccess
    }
}

let delegate = ColdBrewSMCHelperDelegate()
let listener = NSXPCListener(machServiceName: ColdBrewHelperConstants.machServiceName)
listener.delegate = delegate
listener.resume()
RunLoop.current.run()
