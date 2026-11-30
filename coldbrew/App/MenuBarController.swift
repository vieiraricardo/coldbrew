import AppKit
import Observation
import QuartzCore
import SwiftUI

private final class ColdBrewFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private struct PopoverLayoutSignature: Equatable {
    let activePopoverPage: PopoverPage
    let fanMode: FanMode
    let isAwakeActive: Bool
    let fanCount: Int
    let previewSensorCount: Int
    let totalSensorCount: Int
    let authErrorMessage: String?
    let isAuthorizing: Bool
    let safetyOverrideActive: Bool
}

@MainActor
final class MenuBarController: NSObject {
    private let store: ColdBrewStore
    private let hotKeyBackend: GlobalHotKeyBackend
    private let preferencesWindowController: PreferencesWindowController
    private let onQuitRequested: (() -> Void)?
    private let statusItem: NSStatusItem
    private let popoverPanel: ColdBrewFloatingPanel
    private let popoverHostingController: NSHostingController<AnyView>

    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var isPopoverOpen = false
    private var isPopoverContentMounted = false
    private var isObservationActive = false
    private var isObservationRefreshScheduled = false
    private var observationGeneration: UInt64 = 0
    private var lastMenuBarState: MenuBarRenderState?
    private var lastPopoverLayoutSignature: PopoverLayoutSignature?
    private var presentationToken = 0
    private var didRemoveStatusItem = false
    private var targetPanelFrame: NSRect = .zero

    private(set) var statusBarRenderCountForTesting = 0

    var isPopoverContentMountedForTesting: Bool {
        isPopoverContentMounted
    }

    init(
        store: ColdBrewStore,
        hotKeyBackend: GlobalHotKeyBackend = CarbonHotKeyBackend(),
        onQuitRequested: (() -> Void)? = nil
    ) {
        self.store = store
        self.hotKeyBackend = hotKeyBackend
        self.preferencesWindowController = PreferencesWindowController(store: store)
        self.onQuitRequested = onQuitRequested
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        self.popoverPanel = ColdBrewFloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: ColdBrewTheme.popoverWidth, height: 622),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.popoverHostingController = NSHostingController(rootView: AnyView(EmptyView()))

        super.init()

        store.onShortcutsChanged = { [weak self] in
            self?.registerGlobalHotKeys()
        }
        store.onAppearanceChanged = { [weak self] in
            self?.applyAppearance()
        }

        configureStatusButton()
        configurePopoverPanel()
        registerGlobalHotKeys()
        startObservingUIState()
    }

    func prepareForTermination() {
        isObservationActive = false
        isObservationRefreshScheduled = false
        observationGeneration &+= 1
        hotKeyBackend.unregisterAll()
        preferencesWindowController.close()
        removeEventMonitors()
        presentationToken &+= 1
        isPopoverOpen = false
        targetPanelFrame = .zero
        popoverPanel.orderOut(nil)
        popoverPanel.close()
        unmountPopoverContent()
        if !didRemoveStatusItem {
            didRemoveStatusItem = true
            NSStatusBar.system.removeStatusItem(statusItem)
        }
    }

    func beginShutdownAndExtractFanRestore() -> (@Sendable () async -> Void)? {
        prepareForTermination()
        return store.beginShutdownAndExtractFanRestore()
    }

    func shutdown() async {
        if let restore = beginShutdownAndExtractFanRestore() {
            await restore()
        }
    }

    func openPopoverForTesting() {
        openPopover()
    }

    func closePopoverForTesting(animated: Bool = false) {
        closePopover(animated: animated)
    }

    // MARK: - Setup

    private func configureStatusButton() {
        guard let button = statusItem.button else { return }
        button.title = ""
        button.image = nil
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.target = self
        button.action = #selector(handleStatusBarClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func configurePopoverPanel() {
        popoverPanel.isOpaque = false
        popoverPanel.backgroundColor = .clear
        popoverPanel.level = .statusBar
        popoverPanel.hasShadow = true
        popoverPanel.isFloatingPanel = true
        popoverPanel.hidesOnDeactivate = false
        popoverPanel.acceptsMouseMovedEvents = true
        popoverPanel.becomesKeyOnlyIfNeeded = false
        popoverPanel.appearance = store.preferences.appearance.nsAppearance
        popoverPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        popoverPanel.contentViewController = popoverHostingController
        popoverHostingController.view.wantsLayer = true
        popoverHostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
    }

    private func startObservingUIState() {
        isObservationActive = true
        refreshObservedUIState()
    }

    private func currentPopoverLayoutSignature() -> PopoverLayoutSignature {
        PopoverLayoutSignature(
            activePopoverPage: store.activePopoverPage,
            fanMode: store.fanMode,
            isAwakeActive: store.awakeManager.isActive,
            fanCount: store.telemetry.fans.count,
            previewSensorCount: store.telemetry.previewSensors.count,
            totalSensorCount: store.telemetry.totalSensorCount,
            authErrorMessage: store.authErrorMessage,
            isAuthorizing: store.isAuthorizing,
            safetyOverrideActive: store.safetyOverrideActive
        )
    }

    private func refreshObservedUIState() {
        guard isObservationActive, !didRemoveStatusItem else { return }
        isObservationRefreshScheduled = false
        observationGeneration &+= 1
        let generation = observationGeneration

        var capturedMenuBarState: MenuBarRenderState?
        var capturedPopoverSignature: PopoverLayoutSignature?

        withObservationTracking {
            let prefs = store.preferences
            capturedMenuBarState = MenuBarRenderState(
                tempText: prefs.showMenuBarTemperature ? store.statusBarTempText : nil,
                rpmText: prefs.showMenuBarRPM ? store.statusBarRPMText : nil,
                showsAwakeDot: prefs.showMenuBarAwakeDot && store.awakeManager.isActive,
                isPopoverOpen: isPopoverOpen
            )
            if isPopoverOpen {
                capturedPopoverSignature = currentPopoverLayoutSignature()
            }
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleObservedUIRefresh(generation: generation)
            }
        }

        if let menuBarState = capturedMenuBarState, menuBarState != lastMenuBarState {
            lastMenuBarState = menuBarState
            let image = MenuBarStatusItemRenderer.makeImage(for: menuBarState)
            statusItem.button?.image = image
            statusBarRenderCountForTesting += 1
            if abs(statusItem.length - image.size.width) > 0.5 {
                statusItem.length = image.size.width
            }
        }

        if let popoverSig = capturedPopoverSignature {
            if popoverSig != lastPopoverLayoutSignature {
                lastPopoverLayoutSignature = popoverSig
                scheduleAnimatedPanelResize()
            }
        } else {
            lastPopoverLayoutSignature = nil
        }
    }

    private func scheduleObservedUIRefresh(generation: UInt64) {
        guard isObservationActive,
              !didRemoveStatusItem,
              generation == observationGeneration,
              !isObservationRefreshScheduled else {
            return
        }
        isObservationRefreshScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self, generation == self.observationGeneration else { return }
            self.refreshObservedUIState()
        }
    }

    private func mountPopoverContentIfNeeded() {
        guard !isPopoverContentMounted else { return }
        isPopoverContentMounted = true
        popoverHostingController.rootView = AnyView(
            ColdBrewPopoverView(
                store: store,
                onOpenPreferences: { [weak self] in
                    self?.openPreferences()
                },
                onLayoutChange: { [weak self] in
                    self?.scheduleAnimatedPanelResize()
                },
                onQuit: { [weak self] in
                    self?.quitApplication()
                }
            )
        )
    }

    private func unmountPopoverContent() {
        guard isPopoverContentMounted else { return }
        isPopoverContentMounted = false
        popoverHostingController.rootView = AnyView(EmptyView())
    }

    // MARK: - Popover Presentation

    @objc private func handleStatusBarClick() {
        if isPopoverOpen {
            closePopover(animated: true)
        } else {
            openPopover()
        }
    }

    private func openPopover() {
        guard !didRemoveStatusItem else { return }
        isPopoverOpen = true
        presentationToken &+= 1
        mountPopoverContentIfNeeded()
        lastPopoverLayoutSignature = currentPopoverLayoutSignature()
        refreshObservedUIState()

        guard let targetFrame = computePanelFrame() else { return }
        targetPanelFrame = targetFrame

        var initialFrame = targetFrame
        initialFrame.origin.y += 6
        popoverPanel.setFrame(initialFrame, display: false, animate: false)
        popoverPanel.alphaValue = 0

        popoverPanel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: false)
        installEventMonitors()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.17
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            popoverPanel.animator().alphaValue = 1.0
            popoverPanel.animator().setFrame(targetFrame, display: true)
        }
    }

    private func closePopover(animated: Bool = true) {
        guard isPopoverOpen else { return }
        isPopoverOpen = false
        presentationToken &+= 1
        let token = presentationToken
        removeEventMonitors()
        refreshObservedUIState()

        guard animated else {
            popoverPanel.orderOut(nil)
            popoverPanel.alphaValue = 1.0
            targetPanelFrame = .zero
            store.returnToOverview()
            unmountPopoverContent()
            return
        }

        var closingFrame = popoverPanel.frame
        closingFrame.origin.y += 4
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            popoverPanel.animator().alphaValue = 0
            popoverPanel.animator().setFrame(closingFrame, display: true)
        } completionHandler: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.presentationToken == token, !self.isPopoverOpen else { return }
                self.popoverPanel.orderOut(nil)
                self.popoverPanel.alphaValue = 1.0
                self.targetPanelFrame = .zero
                self.store.returnToOverview()
                self.unmountPopoverContent()
            }
        }
    }

    private func computePanelFrame() -> NSRect? {
        popoverHostingController.view.layoutSubtreeIfNeeded()
        let fittingSize = popoverHostingController.view.fittingSize

        guard let button = statusItem.button,
              let buttonWindow = button.window else {
            return nil
        }

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width = ColdBrewTheme.popoverWidth
        let maxPanelHeight = max(screenFrame.height - 24, 300)
        let height = min(max(fittingSize.height, 200), maxPanelHeight)

        let rawX = buttonRectOnScreen.maxX - width
        let minX = screenFrame.minX + 8
        let maxX = screenFrame.maxX - width - 8
        let originX = min(max(rawX, minX), maxX)
        let originY = buttonRectOnScreen.minY - height - 8

        return NSRect(x: originX, y: originY, width: width, height: height)
    }

    private func scheduleAnimatedPanelResize() {
        guard isPopoverOpen else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isPopoverOpen else { return }
            self.resizeAndRepositionPanel(animated: true)
        }
    }

    private func resizeAndRepositionPanel(animated: Bool = true, precomputedFrame: NSRect? = nil) {
        guard let targetFrame = precomputedFrame ?? computePanelFrame() else { return }
        if animated && !frameDiffersSignificantly(targetFrame, from: targetPanelFrame) {
            return
        }
        targetPanelFrame = targetFrame

        guard animated else {
            popoverPanel.setFrame(targetFrame, display: true, animate: false)
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.24
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            context.allowsImplicitAnimation = true
            popoverPanel.animator().setFrame(targetFrame, display: true)
        }
    }

    private func frameDiffersSignificantly(_ lhs: NSRect, from rhs: NSRect) -> Bool {
        abs(lhs.width - rhs.width) > 1.5
            || abs(lhs.height - rhs.height) > 1.5
            || abs(lhs.origin.x - rhs.origin.x) > 1.5
            || abs(lhs.origin.y - rhs.origin.y) > 1.5
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.closePopover(animated: true)
            }
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.isPopoverOpen else { return event }
            let clickedWindow = event.window
            let statusWindow = self.statusItem.button?.window
            if clickedWindow !== self.popoverPanel && clickedWindow !== statusWindow {
                self.closePopover(animated: true)
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc
                if self.store.activePopoverPage == .sensors {
                    self.store.returnToOverview()
                    self.scheduleAnimatedPanelResize()
                } else {
                    self.closePopover(animated: true)
                }
                return nil
            }
            if event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command) {
                if event.charactersIgnoringModifiers?.lowercased() == "q" {
                    self.quitApplication()
                    return nil
                }
                if event.charactersIgnoringModifiers == "," {
                    self.openPreferences()
                    return nil
                }
            }
            return event
        }
    }

    private func openPreferences() {
        closePopover(animated: true)
        preferencesWindowController.show(preferredScreen: statusItem.button?.window?.screen)
    }

    private func applyAppearance() {
        let appearance = store.preferences.appearance
        popoverPanel.appearance = appearance.nsAppearance
        preferencesWindowController.applyAppearance(appearance)
        statusItem.button?.needsDisplay = true
    }

    private func registerGlobalHotKeys() {
        let selfRef = WeakReference(self)
        hotKeyBackend.register(action: .toggleAwake, shortcut: store.preferences.toggleAwakeShortcut) {
            Task { @MainActor in
                selfRef.value?.store.awakeManager.toggle()
            }
        }
        hotKeyBackend.register(action: .togglePopover, shortcut: store.preferences.togglePopoverShortcut) {
            Task { @MainActor in
                selfRef.value?.handleStatusBarClick()
            }
        }
    }

    private func removeEventMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func quitApplication() {
        if let onQuitRequested {
            onQuitRequested()
            return
        }
        guard let restore = beginShutdownAndExtractFanRestore() else {
            NSApp.terminate(nil)
            return
        }
        Task.detached(priority: .userInitiated) {
            await ColdBrewQuitCoordinator.runBounded(timeout: 1.5, operation: restore)
            ColdBrewQuitCoordinator.performOnMainRunLoopCommonModes {
                MainActor.assumeIsolated {
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
