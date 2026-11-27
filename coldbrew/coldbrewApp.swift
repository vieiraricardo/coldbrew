import AppKit
import SwiftUI

@MainActor
final class ColdBrewAppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var didCompleteShutdown = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
        guard !isRunningTests else { return }

        NSApp.setActivationPolicy(.accessory)
        let store = ColdBrewStore()
        menuBarController = MenuBarController(store: store)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !didCompleteShutdown, let controller = menuBarController else {
            return .terminateNow
        }

        Task { @MainActor in
            await controller.shutdown()
            self.didCompleteShutdown = true
            self.menuBarController = nil
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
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
