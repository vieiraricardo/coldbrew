import AppKit
import SwiftUI

private final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

private final class ColdBrewFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MenuBarController: NSObject {
    private let store: ColdBrewStore
    private let statusItem: NSStatusItem
    private let statusHostingView: PassthroughHostingView<MenuBarStatusView>
    private let popoverPanel: ColdBrewFloatingPanel
    private let popoverHostingController: NSHostingController<AnyView>

    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var frameObserver: NSObjectProtocol?
    private var observationTask: Task<Void, Never>?
    private var isPopoverOpen = false

    init(store: ColdBrewStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusHostingView = PassthroughHostingView(
            rootView: MenuBarStatusView(store: store, isPopoverOpen: false)
        )

        self.popoverPanel = ColdBrewFloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: ColdBrewTheme.popoverWidth, height: 622),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.popoverHostingController = NSHostingController(rootView: AnyView(EmptyView()))

        super.init()

        popoverHostingController.rootView = AnyView(
            ColdBrewPopoverView(
                store: store,
                onQuit: { [weak self] in
                    self?.quitApplication()
                }
            )
        )

        configureStatusButton()
        configurePopoverPanel()
        observeUIState()
    }

    func shutdown() async {
        observationTask?.cancel()
        observationTask = nil
        removeEventMonitors()
        if let frameObserver {
            NotificationCenter.default.removeObserver(frameObserver)
            self.frameObserver = nil
        }
        await store.shutdown()
    }

    // MARK: - Setup

    private func configureStatusButton() {
        guard let button = statusItem.button else { return }
        button.title = ""
        button.image = nil
        button.target = self
        button.action = #selector(handleStatusBarClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        statusHostingView.translatesAutoresizingMaskIntoConstraints = true
        button.addSubview(statusHostingView)
        updateStatusItemLayout()
    }

    private func configurePopoverPanel() {
        popoverPanel.isOpaque = false
        popoverPanel.backgroundColor = .clear
        popoverPanel.level = .statusBar
        popoverPanel.hasShadow = true
        popoverPanel.isFloatingPanel = true
        popoverPanel.hidesOnDeactivate = false
        popoverPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        popoverPanel.contentViewController = popoverHostingController
        popoverHostingController.view.wantsLayer = true
        popoverHostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
    }

    private func observeUIState() {
        observationTask = Task { [weak self] in
            var lastSnapshot = ""
            while !Task.isCancelled {
                guard let self else { break }
                let signature = "\(self.store.statusBarTempText)|\(self.store.statusBarRPMText)|\(self.store.awakeManager.isActive)|\(self.store.fanMode.rawValue)|\(self.store.telemetry.fans.count)|\(self.store.telemetry.previewSensors.count)|\(self.store.authErrorMessage ?? "")|\(self.store.isAuthorizing)|\(self.store.safetyOverrideActive)"
                if signature != lastSnapshot {
                    lastSnapshot = signature
                    self.updateStatusItemLayout()
                    if self.isPopoverOpen {
                        self.resizeAndRepositionPanel()
                    }
                }
                try? await Task.sleep(for: .milliseconds(120))
            }
        }
    }

    private func updateStatusItemLayout() {
        statusHostingView.rootView = MenuBarStatusView(store: store, isPopoverOpen: isPopoverOpen)
        let fittingSize = statusHostingView.fittingSize
        let width = max(fittingSize.width, 44)
        statusItem.length = width

        if let button = statusItem.button {
            let yOffset = max((button.bounds.height - fittingSize.height) / 2.0, 0)
            statusHostingView.frame = NSRect(x: 0, y: yOffset, width: width, height: fittingSize.height)
        }
    }

    // MARK: - Popover Presentation

    @objc private func handleStatusBarClick() {
        if isPopoverOpen {
            closePopover()
        } else {
            openPopover()
        }
    }

    private func openPopover() {
        isPopoverOpen = true
        updateStatusItemLayout()
        resizeAndRepositionPanel()
        popoverPanel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: false)
        installEventMonitors()
    }

    private func closePopover() {
        guard isPopoverOpen else { return }
        isPopoverOpen = false
        popoverPanel.orderOut(nil)
        removeEventMonitors()
        updateStatusItemLayout()
    }

    private func resizeAndRepositionPanel() {
        popoverHostingController.view.layoutSubtreeIfNeeded()
        let fittingSize = popoverHostingController.view.fittingSize
        let width = ColdBrewTheme.popoverWidth
        let height = max(fittingSize.height, 200)

        guard let button = statusItem.button,
              let buttonWindow = button.window else {
            return
        }

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let rawX = buttonRectOnScreen.maxX - width
        let minX = screenFrame.minX + 8
        let maxX = screenFrame.maxX - width - 8
        let originX = min(max(rawX, minX), maxX)
        let originY = buttonRectOnScreen.minY - height - 8

        let targetFrame = NSRect(x: originX, y: originY, width: width, height: height)
        popoverPanel.setFrame(targetFrame, display: true, animate: false)
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.closePopover()
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc
                self.closePopover()
                return nil
            }
            if event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command),
               event.charactersIgnoringModifiers?.lowercased() == "q" {
                self.quitApplication()
                return nil
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func quitApplication() {
        Task { @MainActor in
            await shutdown()
            NSApp.terminate(nil)
        }
    }
}
