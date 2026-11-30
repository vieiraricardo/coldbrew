import Foundation
import Observation

@Observable
@MainActor
final class ColdBrewStore {
    nonisolated static let defaultSafetyThresholdC: Double = 92.0

    var telemetry: TelemetrySnapshot
    private(set) var hardwareModelName: String
    private(set) var fanCount: Int
    private(set) var fanMinRPM: Double
    private(set) var fanMaxRPM: Double
    private(set) var fanSpecs: [FanSpec]
    private(set) var preferences: ColdBrewPreferences
    private(set) var activePopoverPage: PopoverPage = .overview
    private(set) var temperatureUnit: TemperatureUnit = .celsius
    private(set) var fanMode: FanMode = .automatic
    private(set) var smartProfile: SmartCurveProfile = .balanced
    private(set) var launchAtLogin = false
    var loginItemErrorMessage: String?
    var fansSynchronized = true
    var manualTargetRPMs: [Double] = []
    private(set) var isAuthorizing = false
    var authErrorMessage: String?
    private(set) var safetyOverrideActive = false
    var onShortcutsChanged: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?

    let awakeManager: AwakeManager

    private let fanBackend: FanControlBackend
    private let loginItemBackend: LoginItemBackend
    private let smcClient: SMCClient?
    private let userDefaults: UserDefaults
    private let persistPreferences: Bool
    private(set) var pollIntervalSeconds: TimeInterval
    private(set) var safetyThresholdC: Double

    private var pollingTask: Task<Void, Never>?
    private var lastAppliedSmartRPMs: [Int: Double] = [:]
    private var didTakeFanControl = false
    private var hasShutDown = false

    init(
        smcClient: SMCClient? = SMCClient(),
        fanBackend: FanControlBackend = XPCPrivilegedFanController(),
        loginItemBackend: LoginItemBackend = SMAppServiceLoginItemBackend(),
        userDefaults: UserDefaults = .standard,
        awakeManager: AwakeManager? = nil,
        initialTelemetry: TelemetrySnapshot? = nil,
        initialPreferences: ColdBrewPreferences? = nil,
        initialTemperatureUnit: TemperatureUnit? = nil,
        pollIntervalSeconds: TimeInterval? = nil,
        safetyThresholdC: Double? = nil,
        autoStartPolling: Bool = true,
        persistPreferences: Bool? = nil
    ) {
        let resolvedPersist = persistPreferences ?? autoStartPolling
        var effectivePreferences = initialPreferences ?? (resolvedPersist ? ColdBrewPreferences.load(from: userDefaults) : .default)
        if let initialTemperatureUnit {
            effectivePreferences.temperatureUnit = initialTemperatureUnit
        }
        if let pollIntervalSeconds {
            effectivePreferences.pollingIntervalSeconds = max(1, pollIntervalSeconds)
        }
        if let safetyThresholdC {
            effectivePreferences.safetyThresholdC = safetyThresholdC
        }

        self.smcClient = smcClient
        self.fanBackend = fanBackend
        self.loginItemBackend = loginItemBackend
        self.userDefaults = userDefaults
        self.persistPreferences = resolvedPersist
        self.preferences = effectivePreferences
        self.temperatureUnit = effectivePreferences.temperatureUnit
        self.smartProfile = effectivePreferences.defaultSmartProfile
        self.pollIntervalSeconds = effectivePreferences.pollingIntervalSeconds
        self.safetyThresholdC = effectivePreferences.safetyThresholdC
        self.launchAtLogin = autoStartPolling ? loginItemBackend.isEnabled : false

        if let awakeManager {
            self.awakeManager = awakeManager
        } else {
            let manager = AwakeManager(startTimer: autoStartPolling)
            manager.selectDuration(effectivePreferences.defaultAwakeDuration)
            manager.setAllowDisplayDim(effectivePreferences.defaultAllowDisplayDim)
            self.awakeManager = manager
        }

        let initial = initialTelemetry ?? smcClient?.readTelemetrySnapshot() ?? .empty
        self.telemetry = initial
        self.hardwareModelName = initial.headerSubtitle
        self.fanCount = initial.fans.count
        self.fanMinRPM = initial.minFanRPM
        self.fanMaxRPM = initial.maxFanRPM
        self.fanSpecs = initial.fans.map(FanSpec.init(reading:))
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
        switch preferences.menuBarRPMFormat {
        case .compact:
            return ColdBrewFormatter.rpmCompact(telemetry.averageFanRPM)
        case .full:
            return ColdBrewFormatter.rpmGrouped(telemetry.averageFanRPM)
        }
    }

    var fanSplitSubtitle: String {
        guard !telemetry.fans.isEmpty else { return L10n.tr("fans.none_detected") }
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
            return L10n.fmt("fan_scale.automatic", pct)
        case .smart:
            return L10n.fmt("fan_scale.smart", pct)
        case .manual:
            return L10n.fmt("fan_scale.manual", pct)
        }
    }

    var referenceTemperatureC: Double {
        let gpuTemp = telemetry.allSensors.first(where: { $0.id == "gpu-cluster-avg" })?.temperatureC
        switch preferences.referenceSensor {
        case .cpuCoreAverage:
            return telemetry.cpuTemperatureC
        case .gpuClusterAverage:
            return gpuTemp ?? telemetry.cpuTemperatureC
        case .maxCpuGpu:
            return max(telemetry.cpuTemperatureC, gpuTemp ?? 0)
        }
    }

    var smartControlTemperatureC: Double {
        referenceTemperatureC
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

    // MARK: - Actions & Preferences

    func openSensors() {
        activePopoverPage = .sensors
    }

    func returnToOverview() {
        activePopoverPage = .overview
    }

    func setTemperatureUnit(_ unit: TemperatureUnit) {
        temperatureUnit = unit
        preferences.temperatureUnit = unit
        savePreferencesIfNeeded()
    }

    func setAppearance(_ appearance: AppAppearance) {
        guard preferences.appearance != appearance else { return }
        preferences.appearance = appearance
        savePreferencesIfNeeded()
        onAppearanceChanged?()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        loginItemErrorMessage = nil
        do {
            try loginItemBackend.setEnabled(enabled)
            launchAtLogin = enabled
        } catch {
            launchAtLogin = loginItemBackend.isEnabled
            loginItemErrorMessage = L10n.fmt("error.login_item_update", error.localizedDescription)
        }
    }

    func setLaunchFanMode(_ mode: FanMode) {
        preferences.launchFanMode = mode
        savePreferencesIfNeeded()
    }

    func setPollingInterval(_ seconds: TimeInterval) {
        let clamped = max(1, seconds)
        preferences.pollingIntervalSeconds = clamped
        pollIntervalSeconds = clamped
        savePreferencesIfNeeded()
        if pollingTask != nil {
            startPolling()
        }
    }

    func setReferenceSensor(_ sensor: ReferenceThermalSensor) {
        preferences.referenceSensor = sensor
        savePreferencesIfNeeded()
        reapplySmartCurveAsyncIfActive()
    }

    func setSafetyThresholdC(_ celsius: Double) {
        preferences.safetyThresholdC = celsius
        safetyThresholdC = celsius
        savePreferencesIfNeeded()
    }

    func setToggleAwakeShortcut(_ shortcut: GlobalShortcut?) {
        preferences.toggleAwakeShortcut = shortcut
        savePreferencesIfNeeded()
        onShortcutsChanged?()
    }

    func setTogglePopoverShortcut(_ shortcut: GlobalShortcut?) {
        preferences.togglePopoverShortcut = shortcut
        savePreferencesIfNeeded()
        onShortcutsChanged?()
    }

    func setDefaultSmartProfile(_ profile: SmartCurveProfile) {
        preferences.defaultSmartProfile = profile
        smartProfile = profile
        savePreferencesIfNeeded()
        reapplySmartCurveAsyncIfActive()
    }

    func setSmartDeadbandRPM(_ deadband: Double) {
        preferences.smartDeadbandRPM = max(10, deadband)
        savePreferencesIfNeeded()
        reapplySmartCurveAsyncIfActive()
    }

    func setSmartIdleBehavior(_ behavior: SmartIdleBehavior) {
        preferences.smartIdleBehavior = behavior
        savePreferencesIfNeeded()
        reapplySmartCurveAsyncIfActive()
    }

    func setShowMenuBarTemperature(_ show: Bool) {
        preferences.showMenuBarTemperature = show
        savePreferencesIfNeeded()
    }

    func setShowMenuBarRPM(_ show: Bool) {
        preferences.showMenuBarRPM = show
        savePreferencesIfNeeded()
    }

    func setShowMenuBarAwakeDot(_ show: Bool) {
        preferences.showMenuBarAwakeDot = show
        savePreferencesIfNeeded()
    }

    func setMenuBarRPMFormat(_ format: MenuBarRPMFormat) {
        preferences.menuBarRPMFormat = format
        savePreferencesIfNeeded()
    }

    func setDefaultAwakeDuration(_ duration: AwakeDuration) {
        preferences.defaultAwakeDuration = duration
        if !awakeManager.isActive {
            awakeManager.selectDuration(duration)
        }
        savePreferencesIfNeeded()
    }

    func setDefaultAllowDisplayDim(_ allow: Bool) {
        preferences.defaultAllowDisplayDim = allow
        if !awakeManager.isActive {
            awakeManager.setAllowDisplayDim(allow)
        }
        savePreferencesIfNeeded()
    }

    func setActivateAwakeOnLaunch(_ activate: Bool) {
        preferences.activateAwakeOnLaunch = activate
        savePreferencesIfNeeded()
    }

    func resetPreferencesToDefaults() {
        let defaults = ColdBrewPreferences.default
        preferences = defaults
        temperatureUnit = defaults.temperatureUnit
        smartProfile = defaults.defaultSmartProfile
        pollIntervalSeconds = defaults.pollingIntervalSeconds
        safetyThresholdC = defaults.safetyThresholdC
        loginItemErrorMessage = nil

        if !awakeManager.isActive {
            awakeManager.selectDuration(defaults.defaultAwakeDuration)
            awakeManager.setAllowDisplayDim(defaults.defaultAllowDisplayDim)
        }

        if launchAtLogin {
            try? loginItemBackend.setEnabled(false)
            launchAtLogin = loginItemBackend.isEnabled
        }

        if pollingTask != nil {
            startPolling()
        }

        savePreferencesIfNeeded()
        onShortcutsChanged?()
        onAppearanceChanged?()
        reapplySmartCurveAsyncIfActive()
    }

    func applyStartupPreferences() async {
        if preferences.activateAwakeOnLaunch {
            awakeManager.setActive(true)
        }
        if preferences.launchFanMode != .automatic {
            await selectFanMode(preferences.launchFanMode)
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
            if targetMode == .smart {
                lastAppliedSmartRPMs.removeAll()
                await applySmartCurveIfNeeded(force: true)
            } else {
                didTakeFanControl = true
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
        preferences.defaultSmartProfile = profile
        savePreferencesIfNeeded()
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
        if telemetry != snapshot {
            telemetry = snapshot
        }
        syncStaticHardwareMetadata(from: snapshot)
        ensureManualArraySized()

        if fanMode == .manual, referenceTemperatureC >= safetyThresholdC {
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

    private func savePreferencesIfNeeded() {
        guard persistPreferences else { return }
        preferences.save(to: userDefaults)
    }

    private func reapplySmartCurveAsyncIfActive() {
        guard fanMode == .smart else { return }
        Task { @MainActor [weak self] in
            await self?.applySmartCurveIfNeeded(force: true)
        }
    }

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

        if preferences.smartIdleBehavior == .macOSAutomatic,
           smartControlTemperatureC <= smartProfile.startTemperatureC {
            if didTakeFanControl || force {
                do {
                    try await fanBackend.restoreAllAutomatic()
                    didTakeFanControl = false
                    lastAppliedSmartRPMs.removeAll()
                    authErrorMessage = nil
                } catch {
                    authErrorMessage = error.localizedDescription
                }
            }
            return
        }

        didTakeFanControl = true
        for fan in telemetry.fans {
            let target = SmartFanCurve.targetRPM(
                temperatureC: smartControlTemperatureC,
                profile: smartProfile,
                minRPM: fan.minRPM,
                maxRPM: fan.maxRPM
            )
            let previous = lastAppliedSmartRPMs[fan.id]
            guard force || SmartFanCurve.shouldApplyUpdate(
                currentTargetRPM: previous,
                proposedRPM: target,
                deadbandRPM: preferences.smartDeadbandRPM
            ) else {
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

    private func syncStaticHardwareMetadata(from snapshot: TelemetrySnapshot) {
        if hardwareModelName != snapshot.headerSubtitle {
            hardwareModelName = snapshot.headerSubtitle
        }
        if fanCount != snapshot.fans.count {
            fanCount = snapshot.fans.count
        }
        let nextMin = snapshot.minFanRPM
        if fanMinRPM != nextMin {
            fanMinRPM = nextMin
        }
        let nextMax = snapshot.maxFanRPM
        if fanMaxRPM != nextMax {
            fanMaxRPM = nextMax
        }
        let specsMatch = fanSpecs.count == snapshot.fans.count
            && zip(fanSpecs, snapshot.fans).allSatisfy { spec, fan in
                spec.id == fan.id
                    && spec.label == fan.label
                    && spec.minRPM == fan.minRPM
                    && spec.maxRPM == fan.maxRPM
            }
        if !specsMatch {
            fanSpecs = snapshot.fans.map(FanSpec.init(reading:))
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
