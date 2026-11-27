import AppKit
import CoreFoundation
import SwiftUI

@MainActor
final class ColdBrewQuitCoordinator {
    private(set) var isQuitting = false
    private(set) var didCompleteShutdown = false

    private let shutdownTimeout: TimeInterval
    private let beginShutdown: @MainActor () -> (@Sendable () async -> Void)?
    private let performTerminate: @MainActor () -> Void
    private let replyToTerminate: @MainActor (Bool) -> Void
    private var waitingForTerminateReply = false

    init(
        shutdownTimeout: TimeInterval = 1.5,
        beginShutdown: @escaping @MainActor () -> (@Sendable () async -> Void)?,
        performTerminate: @escaping @MainActor () -> Void = { NSApp.terminate(nil) },
        replyToTerminate: @escaping @MainActor (Bool) -> Void = { NSApp.reply(toApplicationShouldTerminate: $0) }
    ) {
        self.shutdownTimeout = shutdownTimeout
        self.beginShutdown = beginShutdown
        self.performTerminate = performTerminate
        self.replyToTerminate = replyToTerminate
    }

    func requestQuit() {
        guard !isQuitting else { return }
        isQuitting = true

        guard let restore = beginShutdown() else {
            didCompleteShutdown = true
            performTerminate()
            return
        }

        let timeout = shutdownTimeout
        let selfRef = WeakReference(self)
        Task.detached(priority: .userInitiated) {
            await Self.runBounded(timeout: timeout, operation: restore)
            Self.performOnMainRunLoopCommonModes {
                MainActor.assumeIsolated {
                    guard let coordinator = selfRef.value else { return }
                    coordinator.didCompleteShutdown = true
                    if coordinator.waitingForTerminateReply {
                        coordinator.waitingForTerminateReply = false
                        coordinator.replyToTerminate(true)
                    } else {
                        coordinator.performTerminate()
                    }
                }
            }
        }
    }

    func handleApplicationShouldTerminate() -> NSApplication.TerminateReply {
        if didCompleteShutdown {
            return .terminateNow
        }
        if isQuitting {
            waitingForTerminateReply = true
            return .terminateLater
        }

        isQuitting = true
        guard let restore = beginShutdown() else {
            didCompleteShutdown = true
            return .terminateNow
        }

        let timeout = shutdownTimeout
        let selfRef = WeakReference(self)
        Task.detached(priority: .userInitiated) {
            await Self.runBounded(timeout: timeout, operation: restore)
            Self.performOnMainRunLoopCommonModes {
                MainActor.assumeIsolated {
                    guard let coordinator = selfRef.value else { return }
                    coordinator.didCompleteShutdown = true
                    coordinator.replyToTerminate(true)
                }
            }
        }
        return .terminateLater
    }

    nonisolated static func runBounded(
        timeout: TimeInterval,
        operation: @escaping @Sendable () async -> Void
    ) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let gate = OnceGate()
            let complete: @Sendable () -> Void = {
                guard gate.tryEnter() else { return }
                continuation.resume()
            }

            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + max(timeout, 0.05)) {
                complete()
            }

            Task.detached(priority: .userInitiated) {
                await operation()
                complete()
            }
        }
    }

    nonisolated static func performOnMainRunLoopCommonModes(_ block: @escaping @Sendable () -> Void) {
        let mainRunLoop = CFRunLoopGetMain()
        CFRunLoopPerformBlock(mainRunLoop, CFRunLoopMode.commonModes.rawValue) {
            block()
        }
        CFRunLoopWakeUp(mainRunLoop)
    }
}

@MainActor
final class ColdBrewAppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var quitCoordinator: ColdBrewQuitCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
        guard !isRunningTests else { return }

        NSApp.setActivationPolicy(.accessory)
        let store = ColdBrewStore()
        quitCoordinator = ColdBrewQuitCoordinator(
            beginShutdown: { [weak self] in
                let restore = self?.menuBarController?.beginShutdownAndExtractFanRestore()
                self?.menuBarController = nil
                return restore
            }
        )
        menuBarController = MenuBarController(
            store: store,
            onQuitRequested: { [weak self] in
                self?.quitCoordinator?.requestQuit()
            }
        )
        Task { @MainActor in
            await store.applyStartupPreferences()
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        quitCoordinator?.handleApplicationShouldTerminate() ?? .terminateNow
    }
}

@main
struct ColdBrewApp: App {
    @NSApplicationDelegateAdaptor(ColdBrewAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
