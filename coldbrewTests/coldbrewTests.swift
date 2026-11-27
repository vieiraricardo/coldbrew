import AppKit
import IOKit.pwr_mgt
import SwiftUI
import Testing
@testable import coldbrew

private final class MockFanControlBackend: FanControlBackend, @unchecked Sendable {
    var authError: Error?
    var setRPMCalls: [(fanIndex: Int, rpm: Double)] = []
    var restoreAllCalls = 0
    var automaticCalls: [Int] = []
    var ensureAuthCalls = 0

    func ensureAuthorized() async throws {
        ensureAuthCalls += 1
        if let authError {
            throw authError
        }
    }

    func setFanRPM(fanIndex: Int, rpm: Double) async throws {
        setRPMCalls.append((fanIndex, rpm))
    }

    func setFanAutomatic(fanIndex: Int) async throws {
        automaticCalls.append(fanIndex)
    }

    func restoreAllAutomatic() async throws {
        restoreAllCalls += 1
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
    }

    @Test func manualPresetsScaleAndFormatCorrectly() {
        let presets = ManualFanPreset.presets(minRPM: 1200, maxRPM: 6000)
        #expect(presets.map(\.title) == ["Silêncio", "Médio", "Frio", "Máx."])
        #expect(presets.map(\.rpm) == [1600, 3200, 4600, 6000])

        #expect(ColdBrewFormatter.rpmGrouped(1200) == "1.200")
        #expect(ColdBrewFormatter.rpmGrouped(950) == "950")
        #expect(ColdBrewFormatter.rpmCompact(1200) == "1.2k")
        #expect(ColdBrewFormatter.rpmCompact(3120) == "3.1k")
    }

    // MARK: - Awake / Inactivity Manager

    @Test @MainActor func awakeManagerSwitchesAssertionsAndExpiresOnSchedule() {
        let backend = MockPowerAssertionBackend()
        let awake = AwakeManager(backend: backend, startTimer: false)
        let t0 = Date(timeIntervalSince1970: 1_000_000)

        #expect(!awake.isActive)
        awake.setActive(true, now: t0)
        #expect(awake.isActive)
        #expect(backend.created.count == 1)
        #expect(backend.created[0].allowDisplayDim == false)
        #expect(awake.selectedDuration == .hours2)
        #expect(awake.formattedRemaining == "2h 0m restantes")

        // Enabling allowDisplayDim creates replacement assertion before releasing old one
        awake.setAllowDisplayDim(true)
        #expect(backend.created.count == 2)
        #expect(backend.created[1].allowDisplayDim == true)
        #expect(backend.releasedIDs == [backend.created[0].id])

        // Select 30m duration and advance clock past expiration
        awake.selectDuration(.minutes30, now: t0)
        awake.tick(now: t0.addingTimeInterval(1200))
        #expect(awake.isActive)
        #expect(awake.formattedRemaining == "10m restantes")

        awake.tick(now: t0.addingTimeInterval(1801))
        #expect(!awake.isActive)
        #expect(backend.releasedIDs.contains(backend.created[1].id))

        // Indefinite duration stays active indefinitely
        awake.selectDuration(.indefinite, now: t0)
        awake.setActive(true, now: t0)
        awake.tick(now: t0.addingTimeInterval(86_400))
        #expect(awake.isActive)
        #expect(awake.formattedRemaining == "indefinido")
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

    // MARK: - Visual Snapshot Verification (Only writes PNGs when COLDBREW_SNAPSHOT_DIR is set)

    @Test @MainActor func popoverRendersAllThreeStatesCleanly() async throws {
        let outputDir = ProcessInfo.processInfo.environment["COLDBREW_SNAPSHOT_DIR"]
        let awakeBackend = MockPowerAssertionBackend()

        let autoStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 61, rpm: 1200),
            autoStartPolling: false
        )

        let smartAwake = AwakeManager(backend: awakeBackend, startTimer: false)
        let baseDate = Date(timeIntervalSince1970: 1_000_000)
        smartAwake.setActive(true, now: baseDate)
        smartAwake.tick(now: baseDate.addingTimeInterval(18 * 60)) // 1h 42m remaining

        let smartStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: smartAwake,
            initialTelemetry: Self.sampleTelemetry(tempC: 68, rpm: 3120, rightRPM: 3090),
            autoStartPolling: false
        )
        await smartStore.selectFanMode(.smart)

        let manualStore = ColdBrewStore(
            smcClient: nil,
            fanBackend: MockFanControlBackend(),
            awakeManager: AwakeManager(backend: awakeBackend, startTimer: false),
            initialTelemetry: Self.sampleTelemetry(tempC: 62, rpm: 4600),
            autoStartPolling: false
        )
        await manualStore.selectFanMode(.manual)
        await manualStore.applyManualPreset(ManualFanPreset.presets(minRPM: 1200, maxRPM: 6000)[2])

        let states: [(name: String, store: ColdBrewStore)] = [
            ("automatico", autoStore),
            ("inteligente", smartStore),
            ("personalizado", manualStore)
        ]

        for entry in states {
            let view = ColdBrewPopoverView(
                store: entry.store,
                onQuit: {},
                useLiveGlassBackdrop: false
            )
            .padding(24)
            .background(ColdBrewTheme.bgBase)

            let renderer = ImageRenderer(content: view)
            renderer.scale = 2.0
            let cgImage = renderer.cgImage
            #expect(cgImage != nil)

            if let outputDir, let cgImage {
                let url = URL(fileURLWithPath: outputDir).appendingPathComponent("popover-\(entry.name).png")
                let rep = NSBitmapImageRep(cgImage: cgImage)
                let png = rep.representation(using: .png, properties: [:])
                #expect(png != nil)
                if let png {
                    try png.write(to: url)
                }
            }
        }
    }

    // MARK: - Helpers

    private static func sampleTelemetry(tempC: Double, rpm: Double, rightRPM: Double? = nil) -> TelemetrySnapshot {
        let right = rightRPM ?? rpm
        let fans = [
            FanReading(id: 0, label: "Ventoinha esquerda", shortLabel: "Esq", currentRPM: rpm, minRPM: 1200, maxRPM: 6000, targetRPM: rpm, isManual: false),
            FanReading(id: 1, label: "Ventoinha direita", shortLabel: "Dir", currentRPM: right, minRPM: 1200, maxRPM: 6000, targetRPM: right, isManual: false)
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
}
