import Foundation
import IOKit.pwr_mgt
import Observation

nonisolated protocol PowerAssertionBackend: Sendable {
    func createAssertion(allowDisplayDim: Bool, reason: String) -> UInt32?
    func releaseAssertion(id: UInt32)
}

nonisolated struct IOPMAssertionBackend: PowerAssertionBackend {
    func createAssertion(allowDisplayDim: Bool, reason: String) -> UInt32? {
        let assertionType = (allowDisplayDim
            ? kIOPMAssertionTypePreventUserIdleSystemSleep
            : kIOPMAssertionTypePreventUserIdleDisplaySleep) as CFString

        var assertionID: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            assertionType,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        return status == kIOReturnSuccess ? assertionID : nil
    }

    func releaseAssertion(id: UInt32) {
        IOPMAssertionRelease(id)
    }
}

@Observable
@MainActor
final class AwakeManager {
    private(set) var isActive = false
    private(set) var selectedDuration: AwakeDuration = .hours2
    private(set) var allowDisplayDim = false
    private(set) var expiresAt: Date?
    private(set) var remainingSeconds: TimeInterval?

    private let backend: PowerAssertionBackend
    private let autoStartTimer: Bool
    private var activeAssertionID: UInt32?
    private var timerTask: Task<Void, Never>?

    var hasActiveTimerForTesting: Bool {
        timerTask != nil
    }

    init(backend: PowerAssertionBackend = IOPMAssertionBackend(), startTimer: Bool = true) {
        self.backend = backend
        self.autoStartTimer = startTimer
    }

    var formattedRemaining: String {
        ColdBrewFormatter.remainingDuration(remainingSeconds)
    }

    var activeAssertionReason: String {
        L10n.tr("awake.assertion_reason")
    }

    func setActive(_ active: Bool, now: Date = Date()) {
        if active {
            guard !isActive else { return }
            guard let newID = backend.createAssertion(allowDisplayDim: allowDisplayDim, reason: activeAssertionReason) else {
                isActive = false
                return
            }
            activeAssertionID = newID
            isActive = true
            applyExpiration(for: selectedDuration, now: now)
        } else {
            deactivate()
        }
    }

    func toggle(now: Date = Date()) {
        setActive(!isActive, now: now)
    }

    func selectDuration(_ duration: AwakeDuration, now: Date = Date()) {
        selectedDuration = duration
        if isActive {
            applyExpiration(for: duration, now: now)
        }
    }

    func setAllowDisplayDim(_ allow: Bool) {
        guard allowDisplayDim != allow else { return }
        allowDisplayDim = allow
        guard isActive else { return }

        // Create the replacement assertion before releasing the previous one to avoid an unprotected gap
        let previousID = activeAssertionID
        if let replacementID = backend.createAssertion(allowDisplayDim: allow, reason: activeAssertionReason) {
            activeAssertionID = replacementID
            if let previousID {
                backend.releaseAssertion(id: previousID)
            }
        }
    }

    func tick(now: Date = Date()) {
        guard isActive, let expiresAt else { return }
        let remaining = expiresAt.timeIntervalSince(now)
        if remaining <= 0 {
            deactivate()
        } else {
            remainingSeconds = remaining
        }
    }

    func shutdown() {
        timerTask?.cancel()
        timerTask = nil
        deactivate()
    }

    private func applyExpiration(for duration: AwakeDuration, now: Date) {
        if let seconds = duration.seconds {
            expiresAt = now.addingTimeInterval(seconds)
            remainingSeconds = seconds
        } else {
            expiresAt = nil
            remainingSeconds = nil
        }
        rescheduleTimerIfNeeded()
    }

    private func rescheduleTimerIfNeeded() {
        timerTask?.cancel()
        timerTask = nil

        guard autoStartTimer, isActive, expiresAt != nil else { return }

        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isActive, let deadline = self.expiresAt else { break }
                let now = Date()
                let remaining = deadline.timeIntervalSince(now)
                if remaining <= 0 {
                    self.tick(now: now)
                    break
                }

                let sleepSeconds: TimeInterval
                if remaining < 60 {
                    sleepSeconds = max(remaining, 0.05)
                } else {
                    let nextBoundary = Double(Int(remaining.rounded(.down)) / 60) * 60.0
                    sleepSeconds = min(remaining, max(remaining - nextBoundary + 0.05, 0.5))
                }

                try? await Task.sleep(for: .seconds(sleepSeconds))
                guard !Task.isCancelled else { break }
                self.tick(now: Date())
            }
        }
    }

    private func deactivate() {
        timerTask?.cancel()
        timerTask = nil
        isActive = false
        expiresAt = nil
        remainingSeconds = nil
        if let id = activeAssertionID {
            backend.releaseAssertion(id: id)
            activeAssertionID = nil
        }
    }
}
