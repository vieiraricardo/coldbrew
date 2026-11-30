import AppKit
import IOKit.pwr_mgt
import Observation
import SwiftUI
import Testing
@testable import coldbrew

nonisolated private final class MockFanControlBackend: FanControlBackend, @unchecked Sendable {
    private let lock = NSLock()
    var authError: Error?
    private var _setRPMCalls: [(fanIndex: Int, rpm: Double)] = []
    private var _restoreAllCalls = 0
    private var _automaticCalls: [Int] = []
    private var _ensureAuthCalls = 0

    var setRPMCalls: [(fanIndex: Int, rpm: Double)] {
        lock.withLock { _setRPMCalls }
    }

    var restoreAllCalls: Int {
        lock.withLock { _restoreAllCalls }
    }

    var automaticCalls: [Int] {
        lock.withLock { _automaticCalls }
    }

    var ensureAuthCalls: Int {
        lock.withLock { _ensureAuthCalls }
    }

    func ensureAuthorized() async throws {
        let err: Error? = lock.withLock {
            _ensureAuthCalls += 1
            return authError
        }
        if let err {
            throw err
        }
    }

    func setFanRPM(fanIndex: Int, rpm: Double) async throws {
        lock.withLock {
            _setRPMCalls.append((fanIndex, rpm))
        }
    }

    func setFanAutomatic(fanIndex: Int) async throws {
        lock.withLock {
            _automaticCalls.append(fanIndex)
        }
    }

    func restoreAllAutomatic() async throws {
        lock.withLock {
            _restoreAllCalls += 1
        }
    }
}

private final class MockPowerAssertionBackend: PowerAssertionBackend, @unchecked Sendable {
    struct CreatedAssertion: Equatable {
        let id: UInt32
        let allowDisplayDim: Bool
        let reason: String
    }

    private var nextID: UInt32 = 100
    var created: [CreatedAssertion] = []
    var releasedIDs: [UInt32] = []

    func createAssertion(allowDisplayDim: Bool, reason: String) -> UInt32? {
        nextID += 1
        let id = nextID
        created.append(CreatedAssertion(id: id, allowDisplayDim: allowDisplayDim, reason: reason))
        return id
    }

    func releaseAssertion(id: UInt32) {
        releasedIDs.append(id)
    }
}

nonisolated private final class MockLoginItemBackend: LoginItemBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var _enabled = false
    var errorToThrow: Error?
    private var _setCalls: [Bool] = []

    var isEnabled: Bool {
        lock.withLock { _enabled }
    }

    var setCalls: [Bool] {
        lock.withLock { _setCalls }
    }

    func setEnabled(_ enabled: Bool) throws {
        try lock.withLock {
            _setCalls.append(enabled)
            if let errorToThrow {
                throw errorToThrow
            }
            _enabled = enabled
        }
    }
}

@Suite(.serialized)
struct ColdBrewTests {

    // MARK: - SMC Binary Layout & Codecs

    @Test func smcKeyDataMatches80ByteCABIStruct() {
        #expect(MemoryLayout<SMCKeyData>.size == 80)
        #expect(MemoryLayout<SMCKeyData>.stride == 80)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.key) == 0)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.vers) == 4)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.pLimitData) == 12)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.keyInfo) == 28)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.result) == 40)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.status) == 41)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.data8) == 42)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.data32) == 44)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.bytes) == 48)
    }

    @Test func smcValueCodecHandlesLittleEndianFloatAndBigEndianFPE2AndSP78() {
        #expect(SMCValueCodec.fourCC("F0Ac") == 0x46304163)
        #expect(SMCValueCodec.fourCCString(0x46304163) == "F0Ac")

        let encodedRPM = SMCValueCodec.encodeFloatLE(6800.0)
        #expect(encodedRPM == [0x00, 0x80, 0xD4, 0x45])
        #expect(SMCValueCodec.decodeFloatLE(encodedRPM) == 6800.0)

        let fpe2Bytes = SMCValueCodec.encodeFPE2(3120.0)
        #expect(fpe2Bytes == [0x30, 0xC0])
        #expect(SMCValueCodec.decodeFPE2(fpe2Bytes) == 3120.0)

        // 42.5°C in sp78 = (42 * 256) + 128 = 0x2A80
        #expect(SMCValueCodec.decodeSP78([0x2A, 0x80]) == 42.5)
        // -5.0°C in sp78 = 0xFB00
        #expect(SMCValueCodec.decodeSP78([0xFB, 0x00]) == -5.0)

        // ui32 big-endian (#KEY count = 2429 = 0x0000097D)
        #expect(SMCValueCodec.decodeNumeric(type: "ui32", bytes: [0x00, 0x00, 0x09, 0x7D]) == 2429.0)
    }

    @Test func readOnlyLiveSMCReadsFansAndCPUTemperatureWithoutWriting() {
        let client = SMCClient()
        let snapshot = client.readTelemetrySnapshot()
        client.close()

        #expect(snapshot.isAvailable)
        #expect(!snapshot.fans.isEmpty)
        #expect(snapshot.cpuTemperatureC > 15 && snapshot.cpuTemperatureC < 120)
        #expect(snapshot.previewSensors.count == 4)
        #expect(snapshot.totalSensorCount >= 4)
        #expect(!snapshot.hardwareModelName.isEmpty)
        #expect(snapshot.hardwareModelName != "Mac")
        #expect(snapshot.headerSubtitle == snapshot.hardwareModelName)
        #expect(!snapshot.headerSubtitle.contains("ventoinha"))
        #expect(snapshot.allSensors.first(where: { $0.id == "cpu-core-avg" })?.emphasis == .strong)
        if let gpu = snapshot.allSensors.first(where: { $0.id == "gpu-cluster-avg" }) {
            #expect(gpu.emphasis == .medium)
        }
    }

    @Test func temperatureUnitConversionAndFormattingWork() {
        #expect(TemperatureUnit.celsius.convert(fromCelsius: 68).rounded() == 68)
        #expect(TemperatureUnit.fahrenheit.convert(fromCelsius: 0).rounded() == 32)
        #expect(TemperatureUnit.fahrenheit.convert(fromCelsius: 68).rounded() == 154)
        #expect(TemperatureUnit.fahrenheit.convert(fromCelsius: 95).rounded() == 203)

        #expect(ColdBrewFormatter.temperatureWithDegree(68, unit: .celsius) == "68°")
        #expect(ColdBrewFormatter.temperatureWithDegree(68, unit: .fahrenheit) == "154°")
        #expect(ColdBrewFormatter.temperatureWithUnit(68, unit: .celsius) == "68°C")
        #expect(ColdBrewFormatter.temperatureWithUnit(68, unit: .fahrenheit) == "154°F")
    }

    @Test @MainActor func storeNavigatesToSensorsAndSwitchesTemperatureUnit() {
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120),
            initialTemperatureUnit: .celsius,
            autoStartPolling: false
        )

        #expect(store.activePopoverPage == .overview)
        #expect(store.statusBarTempText == "68°")

        store.openSensors()
        #expect(store.activePopoverPage == .sensors)

        store.setTemperatureUnit(.fahrenheit)
        #expect(store.temperatureUnit == .fahrenheit)
        #expect(store.statusBarTempText == "154°")

        store.returnToOverview()
        #expect(store.activePopoverPage == .overview)
    }

    @Test func headerSubtitleExcludesFanCountWhenMultipleFansPresent() {
        let sample = Self.sampleTelemetry(tempC: 61, rpm: 1200)
        #expect(sample.fans.count == 2)
        #expect(sample.headerSubtitle == "MacBook Pro")
    }

    // MARK: - Smart Curve & Presets

    @Test func smartCurveIsMonotonicAndProactiveOverMacOSBaseline() {
        let minRPM = 1200.0
        let maxRPM = 6000.0

        #expect(SmartFanCurve.targetRPM(temperatureC: 45, profile: .balanced, minRPM: minRPM, maxRPM: maxRPM) == minRPM)
        #expect(SmartFanCurve.targetRPM(temperatureC: 50, profile: .aggressive, minRPM: minRPM, maxRPM: maxRPM) > minRPM)
        #expect(SmartFanCurve.targetRPM(temperatureC: 50, profile: .gentle, minRPM: minRPM, maxRPM: maxRPM) == minRPM)
        #expect(SmartFanCurve.targetRPM(temperatureC: 95, profile: .balanced, minRPM: minRPM, maxRPM: maxRPM) == maxRPM)

        let rpm68Balanced = SmartFanCurve.targetRPM(temperatureC: 68, profile: .balanced, minRPM: minRPM, maxRPM: maxRPM)
        let baseline68 = SmartFanCurve.macOSBaselineRPM(temperatureC: 68, minRPM: minRPM, maxRPM: maxRPM)
        #expect(rpm68Balanced > baseline68 + 1000)

        let rpm68Aggressive = SmartFanCurve.targetRPM(temperatureC: 68, profile: .aggressive, minRPM: minRPM, maxRPM: maxRPM)
        let rpm68Gentle = SmartFanCurve.targetRPM(temperatureC: 68, profile: .gentle, minRPM: minRPM, maxRPM: maxRPM)
        #expect(rpm68Aggressive > rpm68Balanced)
        #expect(rpm68Balanced > rpm68Gentle)
        #expect(rpm68Balanced > baseline68 + 1500)

        for profile in SmartCurveProfile.allCases {
            var previousFraction = -1.0
            for temp in 40...95 {
                let t = Double(temp)
                let fraction = SmartFanCurve.proactiveFraction(temperatureC: t, profile: profile)
                let baseline = SmartFanCurve.macOSBaselineFraction(temperatureC: t)
                #expect(fraction >= baseline)
                #expect(fraction >= previousFraction)
                previousFraction = fraction
            }
        }

        // M2 Pro hardware bounds (2317...6800 RPM) under moderate 60°C load
        let m2Balanced60 = SmartFanCurve.targetRPM(temperatureC: 60, profile: .balanced, minRPM: 2317, maxRPM: 6800)
        let m2Gentle60 = SmartFanCurve.targetRPM(temperatureC: 60, profile: .gentle, minRPM: 2317, maxRPM: 6800)
        #expect(m2Balanced60 >= 2900)
        #expect(m2Gentle60 > 2410)
    }

    @Test func smcLiveKeyExtractionDeduplicatesAppleSiliconTripletsAndPairs() {
        let sampleKeys = [
            "Tp00", "Tp01", "Tp02",
            "Tp08", "Tp09", "Tp0A",
            "Tp1A", "Tp1B", "Tp1C",
            "Tg0W", "Tg0X", "Tg0e", "Tg0f"
        ]
        #expect(SMCClient.extractLiveKeys(prefix: "Tp", from: sampleKeys) == ["Tp02", "Tp0A", "Tp1C"])
        #expect(SMCClient.extractLiveKeys(prefix: "Tg", from: sampleKeys) == ["Tg0X", "Tg0f"])

        let spacedKeys = ["Tp01", "Tp05", "Tp09"]
        #expect(SMCClient.extractLiveKeys(prefix: "Tp", from: spacedKeys) == ["Tp01", "Tp05", "Tp09"])
    }

    @Test func manualPresetsScaleAndFormatCorrectly() {
        ColdBrewLocalization.$languageOverride.withValue("en") {
            let presets = ManualFanPreset.presets(minRPM: 1200, maxRPM: 6000)
            #expect(presets.map(\.title) == ["Quiet", "Medium", "Cool", "Max"])
            #expect(presets.map(\.rpm) == [1600, 3200, 4600, 6000])

            #expect(ColdBrewFormatter.rpmGrouped(1200) == "1,200")
            #expect(ColdBrewFormatter.rpmGrouped(950) == "950")
            #expect(ColdBrewFormatter.rpmCompact(1200) == "1.2k")
            #expect(ColdBrewFormatter.rpmCompact(3120) == "3.1k")
        }

        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            let presets = ManualFanPreset.presets(minRPM: 1200, maxRPM: 6000)
            #expect(presets.map(\.title) == ["Silêncio", "Médio", "Frio", "Máx."])
            #expect(ColdBrewFormatter.rpmGrouped(1200) == "1.200")
            #expect(ColdBrewFormatter.rpmGrouped(950) == "950")
        }
    }

    // MARK: - Awake / Inactivity Manager

    @Test @MainActor func awakeManagerSwitchesAssertionsAndExpiresOnSchedule() {
        let backend = MockPowerAssertionBackend()
        let awake = AwakeManager(backend: backend, startTimer: false)
        let t0 = Date(timeIntervalSince1970: 1_000_000)

        ColdBrewLocalization.$languageOverride.withValue("en") {
            #expect(!awake.isActive)
            awake.setActive(true, now: t0)
            #expect(awake.isActive)
            #expect(backend.created.count == 1)
            #expect(backend.created[0].allowDisplayDim == false)
            #expect(awake.selectedDuration == .hours2)
            #expect(awake.formattedRemaining == "2h 0m left")
            #expect(awake.activeAssertionReason == "Cold Brew keeping Mac awake")
        }

        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            #expect(awake.formattedRemaining == "2h 0m restantes")
            #expect(awake.activeAssertionReason == "Cold Brew mantendo o Mac desperto")
        }

        // Enabling allowDisplayDim creates replacement assertion before releasing old one
        awake.setAllowDisplayDim(true)
        #expect(backend.created.count == 2)
        #expect(backend.created[1].allowDisplayDim == true)
        #expect(backend.releasedIDs == [backend.created[0].id])

        // Select 30m duration and advance clock past expiration
        awake.selectDuration(.minutes30, now: t0)
        awake.tick(now: t0.addingTimeInterval(1200))
        #expect(awake.isActive)
        ColdBrewLocalization.$languageOverride.withValue("en") {
            #expect(awake.formattedRemaining == "10m left")
        }
        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            #expect(awake.formattedRemaining == "10m restantes")
        }

        awake.tick(now: t0.addingTimeInterval(1801))
        #expect(!awake.isActive)
        #expect(backend.releasedIDs.contains(backend.created[1].id))

        // Indefinite duration stays active indefinitely
        awake.selectDuration(.indefinite, now: t0)
        awake.setActive(true, now: t0)
        awake.tick(now: t0.addingTimeInterval(86_400))
        #expect(awake.isActive)
        ColdBrewLocalization.$languageOverride.withValue("en") {
            #expect(awake.formattedRemaining == "indefinite")
        }
        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            #expect(awake.formattedRemaining == "indefinido")
        }
    }

    // MARK: - ColdBrewStore Mode Authorization & Thermal Safety

    @Test @MainActor func storeRevertsToAutomaticWhenAdminAuthIsCancelled() async {
        let backend = MockFanControlBackend()
        backend.authError = FanControlError.userCancelled
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: backend,
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 61, rpm: 1200),
            autoStartPolling: false
        )

        await store.selectFanMode(.smart)
        #expect(backend.ensureAuthCalls == 1)
        #expect(store.fanMode == .automatic)
        #expect(store.authErrorMessage == FanControlError.userCancelled.localizedDescription)
    }

    @Test @MainActor func storeRestoresAutomaticAboveThermalSafetyThreshold() async {
        let backend = MockFanControlBackend()
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: backend,
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 4600),
            autoStartPolling: false
        )

        await store.selectFanMode(.manual)
        #expect(store.fanMode == .manual)
        #expect(backend.setRPMCalls.count == 2)

        // Spike CPU temperature to 93°C -> triggers automatic thermal protection
        await store.ingestTelemetry(Self.sampleTelemetry(tempC: 93, rpm: 4600))
        #expect(store.fanMode == .automatic)
        #expect(store.safetyOverrideActive)
        #expect(backend.restoreAllCalls == 1)
    }

    // MARK: - Shutdown & Quit Coordination

    @Test @MainActor func storeShutdownIsIdempotentAndRestoresFansOnce() async {
        let backend = MockFanControlBackend()
        let awakeBackend = MockPowerAssertionBackend()
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: backend,
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 3200),
            autoStartPolling: false
        )

        await store.selectFanMode(.smart)
        store.awakeManager.setActive(true)
        #expect(store.awakeManager.isActive)

        await store.shutdown()
        await store.shutdown()

        #expect(backend.restoreAllCalls == 1)
        #expect(!store.awakeManager.isActive)
        #expect(awakeBackend.releasedIDs.count == 1)
    }

    @Test @MainActor func quitCoordinatorTerminatesImmediatelyWhenNoFanControlActive() {
        var terminateCalls = 0
        var replies: [Bool] = []
        let coordinator = ColdBrewQuitCoordinator(
            shutdownTimeout: 0.2,
            beginShutdown: { nil },
            performTerminate: { terminateCalls += 1 },
            replyToTerminate: { replies.append($0) }
        )

        coordinator.requestQuit()
        #expect(coordinator.didCompleteShutdown)
        #expect(terminateCalls == 1)
        #expect(coordinator.handleApplicationShouldTerminate() == .terminateNow)
        #expect(replies.isEmpty)

        var externalReplies: [Bool] = []
        let externalCoordinator = ColdBrewQuitCoordinator(
            shutdownTimeout: 0.2,
            beginShutdown: { nil },
            performTerminate: {},
            replyToTerminate: { externalReplies.append($0) }
        )
        #expect(externalCoordinator.handleApplicationShouldTerminate() == .terminateNow)
        #expect(externalCoordinator.didCompleteShutdown)
        #expect(externalReplies.isEmpty)
    }

    @Test @MainActor func quitCoordinatorTimesOutAndTerminatesEvenWhenFanRestoreHangs() async {
        var terminateCalls = 0
        let coordinator = ColdBrewQuitCoordinator(
            shutdownTimeout: 0.15,
            beginShutdown: {
                { try? await Task.sleep(for: .seconds(10)) }
            },
            performTerminate: { terminateCalls += 1 },
            replyToTerminate: { _ in }
        )

        let startedAt = Date()
        coordinator.requestQuit()

        let deadline = Date().addingTimeInterval(1.5)
        while terminateCalls == 0 && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }

        let elapsed = Date().timeIntervalSince(startedAt)
        #expect(terminateCalls == 1)
        #expect(coordinator.didCompleteShutdown)
        #expect(elapsed < 1.0)
    }

    @Test @MainActor func quitCoordinatorExternalTerminateLaterRepliesOnCommonRunLoopEvenWhenRestoreHangs() {
        var replies: [Bool] = []
        let coordinator = ColdBrewQuitCoordinator(
            shutdownTimeout: 0.15,
            beginShutdown: {
                { try? await Task.sleep(for: .seconds(10)) }
            },
            performTerminate: {},
            replyToTerminate: { replies.append($0) }
        )

        let reply = coordinator.handleApplicationShouldTerminate()
        #expect(reply == .terminateLater)

        let deadline = Date().addingTimeInterval(1.5)
        while replies.isEmpty && Date() < deadline {
            RunLoop.main.run(mode: .modalPanel, before: Date().addingTimeInterval(0.02))
        }

        #expect(replies == [true])
        #expect(coordinator.didCompleteShutdown)
    }

    // MARK: - Preferences

    @Test @MainActor func preferencesPersistMigrateAndResetToDefaults() async {
        let suiteName = "com.rvsoftlab.coldbrew.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Legacy migration from standalone temperature unit key
        defaults.set(TemperatureUnit.fahrenheit.rawValue, forKey: ColdBrewPreferences.legacyTemperatureUnitKey)
        let migrated = ColdBrewPreferences.load(from: defaults)
        #expect(migrated.temperatureUnit == .fahrenheit)

        // Full preferences persistence roundtrip
        let customShortcut = GlobalShortcut(keyCode: 40, modifiers: GlobalShortcut.carbonCommandModifier | GlobalShortcut.carbonShiftModifier)
        var modified = ColdBrewPreferences.default
        modified.launchFanMode = .smart
        modified.temperatureUnit = .fahrenheit
        modified.pollingIntervalSeconds = 5
        modified.referenceSensor = .maxCpuGpu
        modified.safetyThresholdC = 88
        modified.toggleAwakeShortcut = customShortcut
        modified.togglePopoverShortcut = nil
        modified.defaultSmartProfile = .aggressive
        modified.smartDeadbandRPM = 100
        modified.smartIdleBehavior = .macOSAutomatic
        modified.showMenuBarTemperature = false
        modified.showMenuBarRPM = false
        modified.showMenuBarAwakeDot = false
        modified.menuBarRPMFormat = .full
        modified.defaultAwakeDuration = .minutes30
        modified.defaultAllowDisplayDim = true
        modified.activateAwakeOnLaunch = true
        modified.save(to: defaults)

        let reloaded = ColdBrewPreferences.load(from: defaults)
        #expect(reloaded == modified)

        // Store loads persisted preferences automatically and resets cleanly to defaults
        let loginBackend = MockLoginItemBackend()
        let configuredStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: loginBackend,
            userDefaults: defaults,
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 60, rpm: 2400),
            autoStartPolling: false,
            persistPreferences: true
        )
        #expect(configuredStore.preferences == modified)
        #expect(configuredStore.temperatureUnit == .fahrenheit)
        #expect(configuredStore.smartProfile == .aggressive)
        #expect(configuredStore.pollIntervalSeconds == 5)
        #expect(configuredStore.safetyThresholdC == 88)
        configuredStore.setLaunchAtLogin(true)
        #expect(configuredStore.launchAtLogin)

        var shortcutCallbackCount = 0
        configuredStore.onShortcutsChanged = { shortcutCallbackCount += 1 }
        configuredStore.resetPreferencesToDefaults()

        #expect(configuredStore.preferences == .default)
        #expect(configuredStore.temperatureUnit == .celsius)
        #expect(configuredStore.smartProfile == .balanced)
        #expect(configuredStore.pollIntervalSeconds == 2)
        #expect(configuredStore.safetyThresholdC == 92)
        #expect(!configuredStore.launchAtLogin)
        #expect(shortcutCallbackCount == 1)
        #expect(ColdBrewPreferences.load(from: defaults) == .default)
    }

    @Test @MainActor func storeAppliesPreferencesLiveForSafetyThresholdSmartIdleReferenceSensorMenuBarAndLoginItem() async {
        let fanBackend = MockFanControlBackend()
        let loginBackend = MockLoginItemBackend()
        let awakeBackend = MockPowerAssertionBackend()
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: fanBackend,
            loginItemBackend: loginBackend,
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 48, rpm: 3120),
            autoStartPolling: false
        )

        // Menu bar RPM formatting toggle
        #expect(store.statusBarRPMText == "3.1k")
        store.setMenuBarRPMFormat(.full)
        ColdBrewLocalization.$languageOverride.withValue("en") {
            #expect(store.statusBarRPMText == "3,120")
        }
        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            #expect(store.statusBarRPMText == "3.120")
        }

        // Reference sensor selection (CPU vs GPU vs max)
        let splitTelemetry = TelemetrySnapshot(
            cpuTemperatureC: 50,
            fans: Self.sampleTelemetry(tempC: 50, rpm: 3000).fans,
            previewSensors: [],
            allSensors: [
                TemperatureSensor(id: "cpu-core-avg", name: "CPU Core Average", temperatureC: 50, category: .cpu, emphasis: .strong),
                TemperatureSensor(id: "gpu-cluster-avg", name: "GPU Cluster Average", temperatureC: 66, category: .gpu, emphasis: .medium)
            ],
            hardwareModelName: "MacBook Pro",
            isAvailable: true
        )
        await store.ingestTelemetry(splitTelemetry)
        #expect(store.referenceTemperatureC == 50)
        store.setReferenceSensor(.gpuClusterAverage)
        #expect(store.referenceTemperatureC == 66)
        store.setReferenceSensor(.maxCpuGpu)
        #expect(store.referenceTemperatureC == 66)

        // Smart idle behavior: macOSAutomatic hands back control when below startTemperatureC (52°C)
        await store.selectFanMode(.smart)
        #expect(fanBackend.setRPMCalls.count == 2) // 66°C is above 52°C
        store.setSmartIdleBehavior(.macOSAutomatic)
        store.setReferenceSensor(.cpuCoreAverage) // now 50°C <= 52°C
        await store.ingestTelemetry(splitTelemetry)
        #expect(fanBackend.restoreAllCalls == 1)

        // Configurable safety threshold triggers manual override at 86°C when set to 85°C
        store.setSafetyThresholdC(85)
        await store.selectFanMode(.manual)
        await store.ingestTelemetry(Self.sampleTelemetry(tempC: 86, rpm: 4000))
        #expect(store.fanMode == .automatic)
        #expect(store.safetyOverrideActive)
        #expect(fanBackend.restoreAllCalls == 2)

        // Launch at login error propagation
        loginBackend.errorToThrow = FanControlError.xpcFailed("Permissão negada")
        store.setLaunchAtLogin(true)
        #expect(!store.launchAtLogin)
        #expect(store.loginItemErrorMessage != nil)
    }

    @Test func globalShortcutFormatsDefaultAndCustomCombosCorrectly() {
        #expect(GlobalShortcut.defaultToggleAwake.displayString == "⌃⌥C")
        #expect(GlobalShortcut.defaultTogglePopover.displayString == "⌃⌥F")

        let cmdShiftK = GlobalShortcut(
            keyCode: 40,
            modifiers: GlobalShortcut.carbonCommandModifier | GlobalShortcut.carbonShiftModifier
        )
        #expect(cmdShiftK.displayString == "⇧⌘K")
    }

    @Test @MainActor func preferencesWindowOpensCenteredAtExactDimensionsWithoutTitlebarOverflow() {
        let mainVisible = NSRect(x: 0, y: 64, width: 1800, height: 1066)
        let ultrawideVisible = NSRect(x: -886, y: 1169, width: 3440, height: 1440)

        #expect(
            PreferencesWindowController.centeredWindowFrame(in: mainVisible)
                == NSRect(x: 590, y: 407, width: 620, height: 380)
        )
        #expect(
            PreferencesWindowController.centeredWindowFrame(in: ultrawideVisible)
                == NSRect(x: 524, y: 1699, width: 620, height: 380)
        )

        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: MockLoginItemBackend(),
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 2400),
            autoStartPolling: false
        )
        let controller = PreferencesWindowController(store: store)
        let frame = controller.prepareWindowForTesting(in: mainVisible)

        #expect(frame == NSRect(x: 590, y: 407, width: 620, height: 380))
        #expect(controller.windowLevelForTesting == .normal)
        let sizeConstraints = controller.windowSizeConstraintsForTesting
        #expect(sizeConstraints?.min == NSSize(width: 620, height: 380))
        #expect(sizeConstraints?.max == NSSize(width: 620, height: 380))

        let scrollMetrics = controller.scrollMetricsForTesting
        #expect(scrollMetrics != nil)
        #expect((scrollMetrics?.viewportHeight ?? 0) > 200)
        #expect((scrollMetrics?.contentHeight ?? 0) > (scrollMetrics?.viewportHeight ?? 0) + 100)
    }

    @Test @MainActor func appearancePreferencePersistsMigratesLegacyV1JSONAndUpdatesCallback() throws {
        let suiteName = "com.rvsoftlab.coldbrew.appearance.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Simulate legacy v1 JSON saved before the 'appearance' field existed
        let legacyV1JSON = #"{"launchFanMode":"smart","temperatureUnit":"celsius","pollingIntervalSeconds":2,"referenceSensor":"cpuCoreAverage","safetyThresholdC":92,"defaultSmartProfile":"balanced","smartDeadbandRPM":60,"smartIdleBehavior":"minimumRPM","showMenuBarTemperature":true,"showMenuBarRPM":true,"showMenuBarAwakeDot":true,"menuBarRPMFormat":"compact","defaultAwakeDuration":"hours2","defaultAllowDisplayDim":false,"activateAwakeOnLaunch":false}"#
        defaults.set(Data(legacyV1JSON.utf8), forKey: ColdBrewPreferences.defaultsKey)

        let migrated = ColdBrewPreferences.load(from: defaults)
        #expect(migrated.appearance == .system)
        #expect(migrated.launchFanMode == .smart)

        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: MockLoginItemBackend(),
            userDefaults: defaults,
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 60, rpm: 2400),
            autoStartPolling: false,
            persistPreferences: true
        )

        var appearanceCallbacks = 0
        store.onAppearanceChanged = { appearanceCallbacks += 1 }
        store.setAppearance(.light)

        #expect(store.preferences.appearance == .light)
        #expect(appearanceCallbacks == 1)
        #expect(ColdBrewPreferences.load(from: defaults).appearance == .light)

        store.resetPreferencesToDefaults()
        #expect(store.preferences.appearance == .system)
        #expect(appearanceCallbacks == 2)
    }

    @Test func lightAndDarkPalettesExposeExpectedOpticalTokens() {
        #expect(VisualEffectGlassBackground.material(for: .dark) == .hudWindow)
        #expect(VisualEffectGlassBackground.material(for: .light) == .hudWindow)

        #expect(ColdBrewPalette.light.bgBase == Color(hex: 0xDCE2EA))
        #expect(ColdBrewPalette.light.surfaceGlass == Color(red: 248 / 255, green: 250 / 255, blue: 252 / 255, opacity: 0.50))
        #expect(ColdBrewPalette.light.preferencesSidebarFill == Color(red: 226 / 255, green: 232 / 255, blue: 240 / 255, opacity: 0.34))
        #expect(ColdBrewPalette.light.preferencesContentOverlay == Color(red: 250 / 255, green: 251 / 255, blue: 253 / 255, opacity: 0.14))
        #expect(ColdBrewPalette.light.textPrimary == Color(hex: 0x11161F))
        #expect(ColdBrewPalette.light.textSecondary == Color(hex: 0x525D6E))
        #expect(ColdBrewPalette.light.accentCurve == Color(hex: 0x1B222C))
        #expect(ColdBrewPalette.light.accentBrew == Color(hex: 0x9A6B3F))
        #expect(ColdBrewPalette.light.sliderThumbFill == .white)
        #expect(ColdBrewPalette.light.brandPrimary == Color(hex: 0x11161F))
        #expect(ColdBrewPalette.light.brandOutline == Color(hex: 0x1B222C))
        #expect(ColdBrewPalette.light.brandSecondary == Color(hex: 0x525D6E))

        #expect(ColdBrewPalette.dark.bgBase == Color(hex: 0x0B0D10))
        #expect(ColdBrewPalette.dark.surfaceGlass == Color(red: 18 / 255, green: 22 / 255, blue: 29 / 255, opacity: 0.46))
        #expect(ColdBrewPalette.dark.preferencesSidebarFill == Color(red: 9 / 255, green: 12 / 255, blue: 16 / 255, opacity: 0.24))
        #expect(ColdBrewPalette.dark.textPrimary == Color(hex: 0xF2F4F7))
        #expect(ColdBrewPalette.dark.accentCurve == Color(hex: 0xE8ECF2))
        #expect(ColdBrewPalette.dark.accentBrew == Color(hex: 0xD8C3A5))
        #expect(ColdBrewPalette.dark.brandPrimary == Color(hex: 0xF2F4F7))
        #expect(ColdBrewPalette.dark.brandOutline == Color(hex: 0xE2E8F0))
        #expect(ColdBrewPalette.dark.brandSecondary == Color(hex: 0xB8C0CC))
    }

    @Test @MainActor func coldBrewLogoIconsMatchPaperGeometryAndRenderCleanly() throws {
        #expect(!ColdBrewLogoStyle.header.isCompact)
        #expect(ColdBrewLogoStyle.header.strokeWidth == 1.3)
        #expect(!ColdBrewLogoStyle.header.usesUniformCubes)

        #expect(ColdBrewLogoStyle.sidebar.isCompact)
        #expect(ColdBrewLogoStyle.sidebar.strokeWidth == 1.35)
        #expect(!ColdBrewLogoStyle.sidebar.usesUniformCubes)

        #expect(ColdBrewLogoStyle.menuBar.isCompact)
        #expect(ColdBrewLogoStyle.menuBar.strokeWidth == 1.35)
        #expect(ColdBrewLogoStyle.menuBar.usesUniformCubes)

        let canvasBounds = CGRect(x: 0, y: 0, width: 16, height: 16)
        let paths = [
            ColdBrewLogoIcon.strawPath(),
            ColdBrewLogoIcon.cupPath(),
            ColdBrewLogoIcon.upperIceCubePath(compact: false),
            ColdBrewLogoIcon.upperIceCubePath(compact: true),
            ColdBrewLogoIcon.lowerIceCubePath(compact: false),
            ColdBrewLogoIcon.lowerIceCubePath(compact: true)
        ]
        for path in paths {
            #expect(!path.isEmpty)
            #expect(canvasBounds.contains(path.boundingRect))
        }

        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]

        let comparisonView = VStack(spacing: 16) {
            ForEach([ColorScheme.dark, ColorScheme.light], id: \.self) { scheme in
                let palette = ColdBrewTheme.palette(for: scheme)
                HStack(spacing: 18) {
                    ColdBrewLogoIcon(size: 13, style: .menuBar)
                    ColdBrewLogoIcon(size: 32, style: .menuBar)
                    ColdBrewLogoIcon(size: 16, style: .header)
                    ColdBrewLogoIcon(size: 32, style: .header)
                    ColdBrewLogoIcon(size: 13, style: .sidebar)
                    ColdBrewLogoIcon(size: 32, style: .sidebar)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.bgBase))
                .environment(\.colorScheme, scheme)
            }
        }
        .padding(16)
        .background(Color(hex: 0x20242B))

        try Self.assertAndOptionallyWriteSnapshot(
            view: comparisonView,
            fileName: "logo-icons-comparison.png",
            outputDir: outputDir
        )

        let awakeBackend = MockPowerAssertionBackend()
        let menuBarStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120),
            autoStartPolling: false
        )

        for (scheme, name) in [(ColorScheme.dark, "menubar-dark.png"), (.light, "menubar-light.png")] {
            let palette = ColdBrewTheme.palette(for: scheme)
            let pill = MenuBarStatusView(store: menuBarStore, isPopoverOpen: true, previewAwakeDot: true)
                .environment(\.colorScheme, scheme)
                .padding(10)
                .background(palette.bgBase)

            try Self.assertAndOptionallyWriteSnapshot(
                view: pill,
                fileName: name,
                outputDir: outputDir
            )
        }
    }

    @Test @MainActor func appBundleIncludesCompiledAppIcon() {
        let iconName = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconName") as? String
        #expect(iconName == "AppIcon")

        let appIcon = NSImage(named: NSImage.Name("AppIcon"))
        #expect(appIcon != nil)
        #expect((appIcon?.size.width ?? 0) > 0)
        #expect((appIcon?.size.height ?? 0) > 0)
    }

    @Test @MainActor func preferencesViewRendersAllFourTabsCleanly() throws {
        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]
        let awakeBackend = MockPowerAssertionBackend()
        let loginBackend = MockLoginItemBackend()
        try loginBackend.setEnabled(true)

        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: loginBackend,
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120),
            autoStartPolling: false
        )
        store.setLaunchFanMode(.smart)
        store.setLaunchAtLogin(true)
        store.setAppearance(.dark)

        let tabs: [(name: String, tab: PreferencesTab)] = [
            ("geral", .general),
            ("curva", .smartCurve),
            ("barra", .menuBar),
            ("desperto", .awake)
        ]

        for entry in tabs {
            let view = ColdBrewPreferencesView(
                store: store,
                initialTab: entry.tab,
                useLiveGlassBackdrop: false,
                showMockWindowControls: true
            )
            .environment(\.colorScheme, .dark)
            .padding(24)
            .background(ColdBrewPalette.dark.bgBase)

            try Self.assertAndOptionallyWriteHostedSnapshot(
                view: view,
                size: CGSize(width: 668, height: 428),
                colorScheme: .dark,
                fileName: "preferences-\(entry.name).png",
                outputDir: outputDir
            )
        }
    }

    // MARK: - Visual Snapshot Verification (Only writes PNGs when COLDBREW_SNAPSHOT_DIR is set)

    @Test @MainActor func popoverRendersAllThreeStatesCleanly() async throws {
        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]
        let (autoStore, smartStore, manualStore, sensorsStore) = await Self.makePopoverSnapshotStores(appearance: .dark)

        let states: [(name: String, store: ColdBrewStore)] = [
            ("automatico", autoStore),
            ("inteligente", smartStore),
            ("personalizado", manualStore),
            ("sensores", sensorsStore)
        ]

        for entry in states {
            let view = ColdBrewPopoverView(
                store: entry.store,
                onQuit: {},
                useLiveGlassBackdrop: false
            )
            .environment(\.colorScheme, .dark)
            .padding(24)
            .background(ColdBrewPalette.dark.bgBase)

            try Self.assertAndOptionallyWriteSnapshot(
                view: view,
                fileName: "popover-\(entry.name).png",
                outputDir: outputDir
            )
        }
    }

    @Test @MainActor func lightModeRendersAllPopoverStatesAndPreferencesTabsCleanly() async throws {
        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]
        let (autoStore, smartStore, manualStore, sensorsStore) = await Self.makePopoverSnapshotStores(appearance: .light)

        let popoverStates: [(name: String, store: ColdBrewStore)] = [
            ("automatico", autoStore),
            ("inteligente", smartStore),
            ("personalizado", manualStore),
            ("sensores", sensorsStore)
        ]

        for entry in popoverStates {
            let view = ColdBrewPopoverView(
                store: entry.store,
                onQuit: {},
                useLiveGlassBackdrop: false
            )
            .environment(\.colorScheme, .light)
            .padding(24)
            .background(ColdBrewPalette.light.bgBase)

            try Self.assertAndOptionallyWriteSnapshot(
                view: view,
                fileName: "popover-light-\(entry.name).png",
                outputDir: outputDir
            )
        }

        let loginBackend = MockLoginItemBackend()
        try loginBackend.setEnabled(true)
        let prefStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: loginBackend,
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120),
            autoStartPolling: false
        )
        prefStore.setLaunchFanMode(.smart)
        prefStore.setLaunchAtLogin(true)
        prefStore.setAppearance(.light)

        let tabs: [(name: String, tab: PreferencesTab)] = [
            ("geral", .general),
            ("curva", .smartCurve),
            ("barra", .menuBar),
            ("desperto", .awake)
        ]

        for entry in tabs {
            let view = ColdBrewPreferencesView(
                store: prefStore,
                initialTab: entry.tab,
                useLiveGlassBackdrop: false,
                showMockWindowControls: true
            )
            .environment(\.colorScheme, .light)
            .padding(24)
            .background(ColdBrewPalette.light.bgBase)

            try Self.assertAndOptionallyWriteHostedSnapshot(
                view: view,
                size: CGSize(width: 668, height: 428),
                colorScheme: .light,
                fileName: "preferences-light-\(entry.name).png",
                outputDir: outputDir
            )
        }
    }

    // MARK: - Localization

    @Test @MainActor func localizationResolvesSystemLanguagesAndLoadsAllKeysInEnglishAndPortuguese() throws {
        // Primary language starting with "pt" resolves to pt-BR; everything else falls back to English
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["pt-BR", "en-US"]) == "pt-BR")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["pt-PT"]) == "pt-BR")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["pt_BR"]) == "pt-BR")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["pt"]) == "pt-BR")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["en-BR", "pt-BR"]) == "en")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["en-US", "pt-BR"]) == "en")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["es-ES"]) == "en")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["fr-FR"]) == "en")
        #expect(ColdBrewLocalization.resolvedLanguage(for: ["ja-JP"]) == "en")
        #expect(ColdBrewLocalization.resolvedLanguage(for: []) == "en")

        let enURL = try #require(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"))
        let ptURL = try #require(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "pt-BR"))
        let enStrings = try #require(NSDictionary(contentsOf: enURL) as? [String: String])
        let ptStrings = try #require(NSDictionary(contentsOf: ptURL) as? [String: String])

        #expect(!enStrings.isEmpty)
        #expect(Set(enStrings.keys) == Set(ptStrings.keys))
        for (key, value) in enStrings {
            #expect(!value.isEmpty)
            #expect(value != key, "English entry should resolve copy instead of raw key '\(key)'")
        }
        for (key, value) in ptStrings {
            #expect(!value.isEmpty)
            #expect(value != key, "Portuguese entry should resolve copy instead of raw key '\(key)'")
        }

        ColdBrewLocalization.$languageOverride.withValue("en") {
            #expect(FanMode.allCases.map(\.title) == ["Automatic", "Smart", "Custom"])
            #expect(SmartCurveProfile.allCases.map(\.title) == ["Gentle", "Balanced", "Aggressive"])
            #expect(PreferencesTab.allCases.map(\.title) == ["General", "Smart Curve", "Menu Bar", "Keep Awake"])
            #expect(FanReading.labels(forIndex: 0, totalCount: 2).label == "Left Fan")
            #expect(FanReading.labels(forIndex: 0, totalCount: 2).shortLabel == "Left")
            #expect(FanControlError.userCancelled.localizedDescription == "Administrator permission was cancelled.")
            #expect(ColdBrewFormatter.remainingDuration(3900) == "1h 5m left")
        }

        ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
            #expect(FanMode.allCases.map(\.title) == ["Automático", "Inteligente", "Personalizado"])
            #expect(SmartCurveProfile.allCases.map(\.title) == ["Suave", "Equilibrada", "Agressiva"])
            #expect(PreferencesTab.allCases.map(\.title) == ["Geral", "Curva inteligente", "Barra de menu", "Manter desperto"])
            #expect(FanReading.labels(forIndex: 0, totalCount: 2).label == "Ventoinha esquerda")
            #expect(FanReading.labels(forIndex: 0, totalCount: 2).shortLabel == "Esq")
            #expect(FanControlError.userCancelled.localizedDescription == "Permissão de administrador cancelada.")
            #expect(ColdBrewFormatter.remainingDuration(3900) == "1h 5m restantes")
        }

        ColdBrewLocalization.$languageOverride.withValue("es-ES") {
            #expect(FanMode.allCases.map(\.title) == ["Automatic", "Smart", "Custom"])
        }
    }

    @Test @MainActor func localizationRendersEnglishAndPortugueseSnapshotsCleanly() async throws {
        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]

        let specs: [(code: String, slug: String)] = [
            ("en", "en"),
            ("pt-BR", "pt")
        ]

        for spec in specs {
            let (_, smartStore, _, sensorsStore) = await ColdBrewLocalization.$languageOverride.withValue(spec.code) {
                await Self.makePopoverSnapshotStores(appearance: .dark)
            }

            try ColdBrewLocalization.$languageOverride.withValue(spec.code) {
                #expect(smartStore.thermalScaleDescription.contains(spec.code == "en" ? "proactive cooling" : "resfriamento antecipado"))

                let smartPopover = ColdBrewPopoverView(
                    store: smartStore,
                    onQuit: {},
                    useLiveGlassBackdrop: false
                )
                .environment(\.colorScheme, .dark)
                .padding(24)
                .background(ColdBrewPalette.dark.bgBase)

                try Self.assertAndOptionallyWriteSnapshot(
                    view: smartPopover,
                    fileName: "popover-\(spec.slug)-inteligente.png",
                    outputDir: outputDir
                )

                let sensorsPopover = ColdBrewPopoverView(
                    store: sensorsStore,
                    onQuit: {},
                    useLiveGlassBackdrop: false
                )
                .environment(\.colorScheme, .dark)
                .padding(24)
                .background(ColdBrewPalette.dark.bgBase)

                try Self.assertAndOptionallyWriteSnapshot(
                    view: sensorsPopover,
                    fileName: "sensors-\(spec.slug)-todos.png",
                    outputDir: nil
                )
            }

            let loginBackend = MockLoginItemBackend()
            try loginBackend.setEnabled(true)
            let prefStore = ColdBrewLocalization.$languageOverride.withValue(spec.code) {
                let s = ColdBrewStore(
                    smcClient: nil,
                    fanBackend: MockFanControlBackend(),
                    loginItemBackend: loginBackend,
                    awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
                    initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120),
                    autoStartPolling: false
                )
                s.setLaunchFanMode(.smart)
                s.setLaunchAtLogin(true)
                s.setAppearance(.dark)
                return s
            }

            try ColdBrewLocalization.$languageOverride.withValue(spec.code) {
                let prefView = ColdBrewPreferencesView(
                    store: prefStore,
                    initialTab: .general,
                    useLiveGlassBackdrop: false,
                    showMockWindowControls: true
                )
                .environment(\.colorScheme, .dark)
                .padding(24)
                .background(ColdBrewPalette.dark.bgBase)

                try Self.assertAndOptionallyWriteHostedSnapshot(
                    view: prefView,
                    size: CGSize(width: 668, height: 428),
                    colorScheme: .dark,
                    fileName: "preferences-\(spec.slug)-geral.png",
                    outputDir: outputDir
                )
            }
        }
    }

    @MainActor
    private static func makePopoverSnapshotStores(
        appearance: AppAppearance
    ) async -> (ColdBrewStore, ColdBrewStore, ColdBrewStore, ColdBrewStore) {
        let awakeBackend = MockPowerAssertionBackend()

        let autoStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 61, rpm: 1200),
            autoStartPolling: false
        )
        autoStore.setAppearance(appearance)

        let smartAwake = AwakeManager(backend: awakeBackend, startTimer: false)
        let baseDate = Date(timeIntervalSince1970: 1_000_000)
        smartAwake.setActive(true, now: baseDate)
        smartAwake.tick(now: baseDate.addingTimeInterval(18 * 60))

        let smartStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: smartAwake,
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120, rightRPM: 3090),
            autoStartPolling: false
        )
        smartStore.setAppearance(appearance)
        await smartStore.selectFanMode(.smart)

        let manualStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 4600),
            autoStartPolling: false
        )
        manualStore.setAppearance(appearance)
        await manualStore.selectFanMode(.manual)
        await manualStore.applyManualPreset(ManualFanPreset.presets(minRPM: 1200, maxRPM: 6000)[2])

        let sensorsStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleFullSensorsTelemetry(),
            autoStartPolling: false
        )
        sensorsStore.setAppearance(appearance)
        sensorsStore.openSensors()

        return (autoStore, smartStore, manualStore, sensorsStore)
    }

    @MainActor
    private static func assertAndOptionallyWriteHostedSnapshot<Content: View>(
        view: Content,
        size: CGSize,
        colorScheme: ColorScheme,
        fileName: String,
        outputDir: String?
    ) throws {
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = NSRect(origin: .zero, size: size)
        hostingView.wantsLayer = true

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        window.contentView = hostingView

        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        hostingView.layoutSubtreeIfNeeded()
        hostingView.displayIfNeeded()

        guard let rep = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) else {
            Issue.record("Failed to allocate NSBitmapImageRep for \(fileName)")
            return
        }
        hostingView.cacheDisplay(in: hostingView.bounds, to: rep)
        let png = rep.representation(using: .png, properties: [:])
        #expect(png != nil)

        if let outputDir, let png {
            let url = URL(fileURLWithPath: outputDir).appendingPathComponent(fileName)
            try png.write(to: url)
        }
    }

    @MainActor
    private static func assertAndOptionallyWriteSnapshot<Content: View>(
        view: Content,
        fileName: String,
        outputDir: String?
    ) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        let cgImage = renderer.cgImage
        #expect(cgImage != nil)

        if let outputDir, let cgImage {
            let url = URL(fileURLWithPath: outputDir).appendingPathComponent(fileName)
            let rep = NSBitmapImageRep(cgImage: cgImage)
            let png = rep.representation(using: .png, properties: [:])
            #expect(png != nil)
            if let png {
                try png.write(to: url)
            }
        }
    }

    // MARK: - CPU & Resource Lifecycle Optimizations

    @Test @MainActor func menuBarStatusItemRendererDrawsCleanImagesAndSkipsUnchangedRedraws() async {
        let states: [MenuBarRenderState] = [
            MenuBarRenderState(tempText: nil, rpmText: nil, showsAwakeDot: false, isPopoverOpen: false),
            MenuBarRenderState(tempText: "61°", rpmText: nil, showsAwakeDot: false, isPopoverOpen: false),
            MenuBarRenderState(tempText: "68°", rpmText: "3.1k", showsAwakeDot: true, isPopoverOpen: true)
        ]
        for appearanceName in [NSAppearance.Name.darkAqua, .aqua] {
            let appearance = NSAppearance(named: appearanceName)
            for state in states {
                let image = MenuBarStatusItemRenderer.makeImage(for: state)
                #expect(image.size.height == 22)
                #expect(image.size.width >= 44)
                var rendered: CGImage?
                appearance?.performAsCurrentDrawingAppearance {
                    rendered = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
                }
                #expect(rendered != nil)
            }
        }

        var prefs = ColdBrewPreferences.default
        prefs.showMenuBarTemperature = true
        prefs.showMenuBarRPM = false
        prefs.showMenuBarAwakeDot = true

        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: MockLoginItemBackend(),
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 61.1, rpm: 2400),
            initialPreferences: prefs,
            autoStartPolling: false,
            persistPreferences: false
        )
        let controller = MenuBarController(store: store, hotKeyBackend: NoOpHotKeyBackend())
        defer { controller.prepareForTermination() }

        let initialRenderCount = controller.statusBarRenderCountForTesting
        #expect(initialRenderCount == 1)
        #expect(!controller.isPopoverContentMountedForTesting)

        await store.ingestTelemetry(Self.sampleTelemetry(tempC: 61.3, rpm: 3100))
        try? await Task.sleep(for: .milliseconds(60))
        #expect(controller.statusBarRenderCountForTesting == initialRenderCount)
        #expect(!controller.isPopoverContentMountedForTesting)

        await store.ingestTelemetry(Self.sampleTelemetry(tempC: 62.0, rpm: 3100))
        let deadline = Date().addingTimeInterval(0.5)
        while controller.statusBarRenderCountForTesting < initialRenderCount + 1 && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        #expect(controller.statusBarRenderCountForTesting == initialRenderCount + 1)

        controller.openPopoverForTesting()
        #expect(controller.isPopoverContentMountedForTesting)

        controller.closePopoverForTesting(animated: false)
        #expect(!controller.isPopoverContentMountedForTesting)
    }

    @Test @MainActor func awakeManagerOnlyRunsTimerForFiniteActiveDurations() {
        let awake = AwakeManager(backend: MockPowerAssertionBackend(), startTimer: true)
        defer { awake.shutdown() }

        #expect(!awake.hasActiveTimerForTesting)

        awake.selectDuration(.indefinite)
        awake.setActive(true)
        #expect(awake.isActive)
        #expect(!awake.hasActiveTimerForTesting)

        awake.selectDuration(.minutes30)
        #expect(awake.hasActiveTimerForTesting)

        awake.setActive(false)
        #expect(!awake.isActive)
        #expect(!awake.hasActiveTimerForTesting)

        awake.setActive(true)
        #expect(awake.hasActiveTimerForTesting)

        awake.shutdown()
        #expect(!awake.hasActiveTimerForTesting)
    }

    @Test @MainActor func preferencesWindowControllerReleasesWindowOnClose() {
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: MockLoginItemBackend(),
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 2400),
            autoStartPolling: false,
            persistPreferences: false
        )
        let controller = PreferencesWindowController(store: store)
        let visibleFrame = NSRect(x: 0, y: 0, width: 1440, height: 900)

        #expect(!controller.hasAllocatedWindowForTesting)

        _ = controller.prepareWindowForTesting(in: visibleFrame)
        #expect(controller.hasAllocatedWindowForTesting)

        controller.close()
        #expect(!controller.hasAllocatedWindowForTesting)

        _ = controller.prepareWindowForTesting(in: visibleFrame)
        #expect(controller.hasAllocatedWindowForTesting)

        controller.close()
        #expect(!controller.hasAllocatedWindowForTesting)
    }

    @Test func localizationCacheRespectsLanguageOverrides() {
        for _ in 0..<3 {
            ColdBrewLocalization.$languageOverride.withValue("en") {
                #expect(ColdBrewLocalization.activeLanguage() == "en")
                #expect(L10n.tr("mode.smart") == "Smart")
                #expect(L10n.fmt("fan_scale.smart", 42) == "42% of max · proactive cooling")
            }

            ColdBrewLocalization.$languageOverride.withValue("pt-BR") {
                #expect(ColdBrewLocalization.activeLanguage() == "pt-BR")
                #expect(L10n.tr("mode.smart") == "Inteligente")
                #expect(L10n.fmt("fan_scale.smart", 42) == "42% da máx. · resfriamento antecipado")
            }
        }
    }

    @Test @MainActor func storeKeepsStaticHardwareMetadataStableAcrossTelemetryPolls() async {
        let store = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            loginItemBackend: MockLoginItemBackend(),
            awakeManager: AwakeManager(backend: MockPowerAssertionBackend(), startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 60, rpm: 2400),
            autoStartPolling: false,
            persistPreferences: false
        )

        #expect(store.hardwareModelName == "MacBook Pro")
        #expect(store.fanCount == 2)
        #expect(store.fanMinRPM == 1200)
        #expect(store.fanMaxRPM == 6000)
        #expect(store.fanSpecs.count == 2)

        final class Flag: @unchecked Sendable {
            var didChange = false
        }
        let flag = Flag()

        withObservationTracking {
            _ = store.hardwareModelName
            _ = store.fanCount
            _ = store.fanMinRPM
            _ = store.fanMaxRPM
            _ = store.fanSpecs
        } onChange: {
            flag.didChange = true
        }

        await store.ingestTelemetry(Self.sampleTelemetry(tempC: 67.5, rpm: 3450))
        #expect(!flag.didChange)
    }

    // MARK: - Helpers

    private static func sampleTelemetry(tempC: Double, rpm: Double, rightRPM: Double? = nil) -> TelemetrySnapshot {
        let right = rightRPM ?? rpm
        let leftLabels = FanReading.labels(forIndex: 0, totalCount: 2)
        let rightLabels = FanReading.labels(forIndex: 1, totalCount: 2)
        let fans = [
            FanReading(id: 0, label: leftLabels.label, shortLabel: leftLabels.shortLabel, currentRPM: rpm, minRPM: 1200, maxRPM: 6000, targetRPM: rpm, isManual: false),
            FanReading(id: 1, label: rightLabels.label, shortLabel: rightLabels.shortLabel, currentRPM: right, minRPM: 1200, maxRPM: 6000, targetRPM: right, isManual: false)
        ]
        let sensors = [
            TemperatureSensor(id: "cpu-core-avg", name: "CPU Core Average", temperatureC: tempC, category: .cpu, isHighlighted: true),
            TemperatureSensor(id: "gpu-cluster-avg", name: "GPU Cluster Average", temperatureC: tempC - 4, category: .gpu, isHighlighted: false),
            TemperatureSensor(id: "power-manager-die-avg", name: "Power Manager Die Average", temperatureC: tempC - 16, category: .power, isHighlighted: false),
            TemperatureSensor(id: "ssd-primary", name: "APPLE SSD AP1024Z", temperatureC: 34, category: .disk, isHighlighted: false)
        ]
        return TelemetrySnapshot(
            cpuTemperatureC: tempC,
            fans: fans,
            previewSensors: sensors,
            allSensors: sensors + (0..<19).map {
                TemperatureSensor(id: "extra-\($0)", name: "Sensor \($0)", temperatureC: 35, category: .other, isHighlighted: false)
            },
            hardwareModelName: "MacBook Pro",
            isAvailable: true
        )
    }

    private static func sampleFullSensorsTelemetry() -> TelemetrySnapshot {
        let all: [TemperatureSensor] = [
            TemperatureSensor(id: "airflow-left", name: "Airflow Left", temperatureC: 35, category: .airflow),
            TemperatureSensor(id: "airflow-right", name: "Airflow Right", temperatureC: 35, category: .airflow),
            TemperatureSensor(id: "airport-proximity", name: "Airport Proximity", temperatureC: 35, category: .wireless),
            TemperatureSensor(id: "battery-main", name: "Battery", temperatureC: 31, category: .battery),
            TemperatureSensor(id: "battery-gauge", name: "Battery Gas Gauge", temperatureC: 31, category: .battery),
            TemperatureSensor(id: "cpu-core-avg", name: "CPU Core Average", temperatureC: 68, category: .cpu, emphasis: .strong),
            TemperatureSensor(id: "cpu-e-0", name: "CPU Efficiency Core 1", temperatureC: 56, category: .cpu),
            TemperatureSensor(id: "cpu-e-1", name: "CPU Efficiency Core 2", temperatureC: 55, category: .cpu),
            TemperatureSensor(id: "cpu-p-0", name: "CPU Performance Core 1", temperatureC: 69, category: .cpu),
            TemperatureSensor(id: "cpu-p-1", name: "CPU Performance Core 2", temperatureC: 68, category: .cpu),
            TemperatureSensor(id: "gpu-cluster-0", name: "GPU Cluster 1", temperatureC: 64, category: .gpu),
            TemperatureSensor(id: "gpu-cluster-1", name: "GPU Cluster 2", temperatureC: 63, category: .gpu),
            TemperatureSensor(id: "gpu-cluster-avg", name: "GPU Cluster Average", temperatureC: 64, category: .gpu, emphasis: .medium),
            TemperatureSensor(id: "power-manager-die-avg", name: "Power Manager Die Average", temperatureC: 52, category: .power),
            TemperatureSensor(id: "power-supply-proximity", name: "Power Supply Proximity", temperatureC: 46, category: .power),
            TemperatureSensor(id: "trackpad", name: "Trackpad", temperatureC: 30, category: .trackpad),
            TemperatureSensor(id: "trackpad-actuator", name: "Trackpad Actuator", temperatureC: 29, category: .trackpad),
            TemperatureSensor(id: "ssd-primary", name: "APPLE SSD AP1024Z", temperatureC: 38, category: .disk)
        ]
        let preview = [
            all[5],
            all[12],
            all[13],
            all[17]
        ]
        let leftLabels = FanReading.labels(forIndex: 0, totalCount: 2)
        let rightLabels = FanReading.labels(forIndex: 1, totalCount: 2)
        return TelemetrySnapshot(
            cpuTemperatureC: 68,
            fans: [
                FanReading(id: 0, label: leftLabels.label, shortLabel: leftLabels.shortLabel, currentRPM: 3120, minRPM: 1200, maxRPM: 6000, targetRPM: 3120, isManual: false),
                FanReading(id: 1, label: rightLabels.label, shortLabel: rightLabels.shortLabel, currentRPM: 3090, minRPM: 1200, maxRPM: 6000, targetRPM: 3090, isManual: false)
            ],
            previewSensors: preview,
            allSensors: all,
            hardwareModelName: "MacBook Pro",
            isAvailable: true
        )
    }
}
