import Foundation
import Observation

@Observable
@MainActor
final class ColdBrewStore {
    nonisolated static let defaultSafetyThresholdC: Double = 92.0
    private static let temperatureUnitDefaultsKey = "coldbrew.temperatureUnit"

    var telemetry: TelemetrySnapshot
    private(set) var activePopoverPage: PopoverPage = .overview
    private(set) var temperatureUnit: TemperatureUnit = .celsius
    private(set) var fanMode: FanMode = .automatic
    private(set) var smartProfile: SmartCurveProfile = .balanced
    var fansSynchronized = true
    var manualTargetRPMs: [Double] = []
    private(set) var isAuthorizing = false
    var authErrorMessage: String?
    private(set) var safetyOverrideActive = false

    let awakeManager: AwakeManager

    private let fanBackend: FanControlBackend
    private let smcClient: SMCClient?
    private let pollIntervalSeconds: TimeInterval
    private let safetyThresholdC: Double
    private let persistPreferences: Bool

    private var pollingTask: Task<Void, Never>?
    private var lastAppliedSmartRPMs: [Int: Double] = [:]
    private var didTakeFanControl = false
    private var hasShutDown = false

    init(
        smcClient: SMCClient? = SMCClient(),
        fanBackend: FanControlBackend = XPCPrivilegedFanController(),
        awakeManager: AwakeManager? = nil,
        initialTelemetry: TelemetrySnapshot? = nil,
        initialTemperatureUnit: TemperatureUnit? = nil,
        pollIntervalSeconds: TimeInterval = 2.0,
        safetyThresholdC: Double = ColdBrewStore.defaultSafetyThresholdC,
        autoStartPolling: Bool = true
    ) {
        self.smcClient = smcClient
        self.fanBackend = fanBackend
        self.awakeManager = awakeManager ?? AwakeManager(startTimer: autoStartPolling)
        self.pollIntervalSeconds = pollIntervalSeconds
        self.safetyThresholdC = safetyThresholdC
        self.persistPreferences = autoStartPolling

        if let initialTemperatureUnit {
            self.temperatureUnit = initialTemperatureUnit
        } else if autoStartPolling,
                  let savedRaw = UserDefaults.standard.string(forKey: Self.temperatureUnitDefaultsKey),
                  let savedUnit = TemperatureUnit(rawValue: savedRaw) {
            self.temperatureUnit = savedUnit
        }

        let initial = initialTelemetry ?? smcClient?.readTelemetrySnapshot() ?? .empty
        self.telemetry = initial
        self.manualTargetRPMs = initial.fans.map { fan in
            max(fan.minRPM, min(fan.currentRPM, fan.maxRPM))
        }

        if autoStartPolling {
            startPolling()
        }
    }

    // MARK: - Computed Telemetry Helpers

    var statusBarTempText: String {
        guard telemetry.isAvailable else { return "--°" }
        return ColdBrewFormatter.temperatureWithDegree(telemetry.cpuTemperatureC, unit: temperatureUnit)
    }

    var statusBarRPMText: String {
        guard !telemetry.fans.isEmpty else { return "--" }
        return ColdBrewFormatter.rpmCompact(telemetry.averageFanRPM)
    }

    var fanSplitSubtitle: String {
        guard !telemetry.fans.isEmpty else { return "Sem ventoinhas detectadas" }
        if telemetry.fans.count == 1 {
            let fan = telemetry.fans[0]
            return "\(fan.shortLabel) \(ColdBrewFormatter.rpmGrouped(fan.currentRPM))"
        }
        return telemetry.fans
            .map { "\($0.shortLabel) \(ColdBrewFormatter.rpmGrouped($0.currentRPM))" }
            .joined(separator: " · ")
    }

    var thermalScaleDescription: String {
        let pct = telemetry.fanLoadPercentage
        switch fanMode {
        case .automatic:
            return "\(pct)% da máx. · controlado pelo macOS"
        case .smart:
            return "\(pct)% da máx. · resfriamento antecipado"
        case .manual:
            return "\(pct)% da máx. · rotação fixa manual"
        }
    }

    var smartControlTemperatureC: Double {
        let gpuTemp = telemetry.allSensors.first(where: { $0.id == "gpu-cluster-avg" })?.temperatureC ?? 0
        return max(telemetry.cpuTemperatureC, gpuTemp)
    }

    var smartDeltaRPM: Double {
        let minRPM = telemetry.minFanRPM
        let maxRPM = telemetry.maxFanRPM
        let proactive = SmartFanCurve.targetRPM(
            temperatureC: smartControlTemperatureC,
            profile: smartProfile,
            minRPM: minRPM,
            maxRPM: maxRPM
        )
        let baseline = SmartFanCurve.macOSBaselineRPM(
            temperatureC: smartControlTemperatureC,
            minRPM: minRPM,
            maxRPM: maxRPM
        )
        return max(0, proactive - baseline)
    }

    // MARK: - Actions

    func openSensors() {
        activePopoverPage = .sensors
    }

    func returnToOverview() {
        activePopoverPage = .overview
    }

    func setTemperatureUnit(_ unit: TemperatureUnit) {
        temperatureUnit = unit
        if persistPreferences {
            UserDefaults.standard.set(unit.rawValue, forKey: Self.temperatureUnitDefaultsKey)
        }
    }

    func selectFanMode(_ targetMode: FanMode) async {
        guard targetMode != fanMode else { return }
        authErrorMessage = nil
        safetyOverrideActive = false

        if targetMode == .automatic {
            fanMode = .automatic
            lastAppliedSmartRPMs.removeAll()
            if didTakeFanControl {
                do {
                    try await fanBackend.restoreAllAutomatic()
                    didTakeFanControl = false
                } catch {
                    authErrorMessage = error.localizedDescription
                }
            }
            return
        }

        isAuthorizing = true
        defer { isAuthorizing = false }

        do {
            try await fanBackend.ensureAuthorized()
            fanMode = targetMode
            didTakeFanControl = true
            if targetMode == .smart {
                lastAppliedSmartRPMs.removeAll()
                await applySmartCurveIfNeeded(force: true)
            } else {
                syncManualTargetsIfNeeded()
                await applyAllManualTargets()
            }
        } catch {
            fanMode = .automatic
            authErrorMessage = error.localizedDescription
        }
    }

    func selectSmartProfile(_ profile: SmartCurveProfile) async {
        smartProfile = profile
        guard fanMode == .smart else { return }
        await applySmartCurveIfNeeded(force: true)
    }

    func setFansSynchronized(_ synchronized: Bool) async {
        fansSynchronized = synchronized
        if synchronized, let first = manualTargetRPMs.first {
            manualTargetRPMs = telemetry.fans.map { fan in
                min(max(first, fan.minRPM), fan.maxRPM)
            }
            if fanMode == .manual {
                await applyAllManualTargets()
            }
        }
    }

    func updateManualTargetDraft(fanIndex: Int, rpm: Double) {
        ensureManualArraySized()
        guard fanIndex >= 0, fanIndex < manualTargetRPMs.count else { return }

        if fansSynchronized {
            for idx in manualTargetRPMs.indices {
                let bounds = telemetry.fans[safe: idx]
                let low = bounds?.minRPM ?? 1200
                let high = bounds?.maxRPM ?? 6000
                manualTargetRPMs[idx] = min(max(rpm, low), high)
            }
        } else {
            let bounds = telemetry.fans[safe: fanIndex]
            let low = bounds?.minRPM ?? 1200
            let high = bounds?.maxRPM ?? 6000
            manualTargetRPMs[fanIndex] = min(max(rpm, low), high)
        }
    }

    func commitManualTarget(fanIndex: Int, rpm: Double) async {
        updateManualTargetDraft(fanIndex: fanIndex, rpm: rpm)
        guard fanMode == .manual else { return }
        await applyAllManualTargets()
    }

    func applyManualPreset(_ preset: ManualFanPreset) async {
        ensureManualArraySized()
        for idx in manualTargetRPMs.indices {
            let bounds = telemetry.fans[safe: idx]
            let low = bounds?.minRPM ?? 1200
            let high = bounds?.maxRPM ?? 6000
            manualTargetRPMs[idx] = min(max(preset.rpm, low), high)
        }
        guard fanMode == .manual else { return }
        await applyAllManualTargets()
    }

    func ingestTelemetry(_ snapshot: TelemetrySnapshot) async {
        telemetry = snapshot
        ensureManualArraySized()

        if fanMode == .manual, snapshot.cpuTemperatureC >= safetyThresholdC {
            safetyOverrideActive = true
            fanMode = .automatic
            lastAppliedSmartRPMs.removeAll()
            do {
                try await fanBackend.restoreAllAutomatic()
                didTakeFanControl = false
            } catch {
                authErrorMessage = error.localizedDescription
            }
            return
        }

        if fanMode == .smart {
            await applySmartCurveIfNeeded(force: false)
        }
    }

    func refreshOnce() async {
        guard let smcClient else { return }
        let snapshot = await Task.detached(priority: .utility) {
            smcClient.readTelemetrySnapshot()
        }.value
        await ingestTelemetry(snapshot)
    }

    func beginShutdownAndExtractFanRestore() -> (@Sendable () async -> Void)? {
        guard !hasShutDown else { return nil }
        hasShutDown = true
        pollingTask?.cancel()
        pollingTask = nil
        awakeManager.shutdown()
        smcClient?.close()

        guard didTakeFanControl else { return nil }
        didTakeFanControl = false
        let backend = fanBackend
        return {
            try? await backend.restoreAllAutomatic()
        }
    }

    func shutdown() async {
        if let restore = beginShutdownAndExtractFanRestore() {
            await restore()
        }
    }

    // MARK: - Private Control Loop

    private func startPolling() {
        pollingTask?.cancel()
        let interval = pollIntervalSeconds
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled, let self else { break }
                await self.refreshOnce()
            }
        }
    }

    private func applySmartCurveIfNeeded(force: Bool) async {
        guard !telemetry.fans.isEmpty else { return }
        for fan in telemetry.fans {
            let target = SmartFanCurve.targetRPM(
                temperatureC: smartControlTemperatureC,
                profile: smartProfile,
                minRPM: fan.minRPM,
                maxRPM: fan.maxRPM
            )
            let previous = lastAppliedSmartRPMs[fan.id]
            guard force || SmartFanCurve.shouldApplyUpdate(currentTargetRPM: previous, proposedRPM: target) else {
                continue
            }
            do {
                try await fanBackend.setFanRPM(fanIndex: fan.id, rpm: target)
                lastAppliedSmartRPMs[fan.id] = target
                authErrorMessage = nil
            } catch {
                authErrorMessage = error.localizedDescription
            }
        }
    }

    private func applyAllManualTargets() async {
        ensureManualArraySized()
        for (idx, fan) in telemetry.fans.enumerated() {
            let target = manualTargetRPMs[safe: idx] ?? fan.currentRPM
            do {
                try await fanBackend.setFanRPM(fanIndex: fan.id, rpm: target)
                authErrorMessage = nil
            } catch {
                authErrorMessage = error.localizedDescription
            }
        }
    }

    private func ensureManualArraySized() {
        guard manualTargetRPMs.count != telemetry.fans.count else { return }
        manualTargetRPMs = telemetry.fans.map { fan in
            max(fan.minRPM, min(fan.currentRPM, fan.maxRPM))
        }
    }

    private func syncManualTargetsIfNeeded() {
        ensureManualArraySized()
        if fansSynchronized, let first = manualTargetRPMs.first {
            manualTargetRPMs = telemetry.fans.map { fan in
                min(max(first, fan.minRPM), fan.maxRPM)
            }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
