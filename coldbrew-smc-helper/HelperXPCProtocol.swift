import Foundation

enum ColdBrewHelperConstants {
    static let machServiceName = "rvsoftlab.coldbrew.smc-helper"
    static let helperVersion = "1.0.0"
    static let clientBundleIdentifier = "rvsoftlab.coldbrew"
    static let teamIdentifier = "L7N8688LFJ"
}

@objc(ColdBrewSMCHelperProtocol)
protocol ColdBrewSMCHelperProtocol {
    func getVersion(withReply reply: @escaping (String) -> Void)
    func setFanTargetRPM(fanIndex: Int, rpm: Double, withReply reply: @escaping (Bool, String?) -> Void)
    func setFanAutomatic(fanIndex: Int, withReply reply: @escaping (Bool, String?) -> Void)
    func restoreAllFansAutomatic(withReply reply: @escaping (Bool, String?) -> Void)
}
