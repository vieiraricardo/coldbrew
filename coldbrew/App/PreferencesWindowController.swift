import AppKit
import QuartzCore
import SwiftUI

private final class ColdBrewPreferencesWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command {
            let key = event.charactersIgnoringModifiers?.lowercased()
            if key == "w" {
                performClose(nil)
                return true
            }
            if key == "," {
                makeKeyAndOrderFront(nil)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class PreferencesWindowController: NSObject, NSWindowDelegate {
    nonisolated static let windowSize = NSSize(width: 620, height: 380)

    private let store: ColdBrewStore
    private var window: ColdBrewPreferencesWindow?

    init(store: ColdBrewStore) {
        self.store = store
        super.init()
    }

    var hasAllocatedWindowForTesting: Bool {
        window != nil
    }

    var windowLevelForTesting: NSWindow.Level? {
        window?.level
    }

    var windowSizeConstraintsForTesting: (min: NSSize, max: NSSize)? {
        guard let window else { return nil }
        return (window.minSize, window.maxSize)
    }

    var scrollMetricsForTesting: (viewportHeight: CGFloat, contentHeight: CGFloat)? {
        guard let rootView = window?.contentViewController?.view else { return nil }
        rootView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        rootView.layoutSubtreeIfNeeded()
        guard let scrollView = Self.findScrollView(in: rootView),
              let documentView = scrollView.documentView else {
            return nil
        }
        return (scrollView.contentView.bounds.height, documentView.bounds.height)
    }

    private static func findScrollView(in view: NSView) -> NSScrollView? {
        if let scrollView = view as? NSScrollView {
            return scrollView
        }
        for subview in view.subviews {
            if let found = findScrollView(in: subview) {
                return found
            }
        }
        return nil
    }

    nonisolated static func centeredWindowFrame(size: NSSize = windowSize, in visibleFrame: NSRect) -> NSRect {
        let rawX = visibleFrame.minX + ((visibleFrame.width - size.width) / 2.0).rounded()
        let rawY = visibleFrame.minY + ((visibleFrame.height - size.height) / 2.0).rounded()
        let clampedX = max(visibleFrame.minX, min(rawX, visibleFrame.maxX - size.width))
        let clampedY = max(visibleFrame.minY, min(rawY, visibleFrame.maxY - size.height))
        return NSRect(x: clampedX, y: clampedY, width: size.width, height: size.height)
    }

    func show(preferredScreen: NSScreen? = nil) {
        let win = ensureWindow()

        if !win.isVisible {
            let targetScreen = preferredScreen ?? screenContainingMouse() ?? NSScreen.main ?? NSScreen.screens.first
            let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let centeredFrame = Self.centeredWindowFrame(size: Self.windowSize, in: visibleFrame)
            win.setFrame(centeredFrame, display: true)
            win.alphaValue = 0

            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                win.animator().alphaValue = 1.0
            }
        } else {
            if win.isMiniaturized {
                win.deminiaturize(nil)
            }
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
        }
    }

    func close() {
        window?.orderOut(nil)
        window?.close()
        tearDownWindow()
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === window {
            tearDownWindow()
        }
    }

    private func tearDownWindow() {
        guard let window else { return }
        window.delegate = nil
        window.contentViewController = nil
        self.window = nil
    }

    func applyAppearance(_ appearance: AppAppearance) {
        window?.appearance = appearance.nsAppearance
    }

    func prepareWindowForTesting(in visibleFrame: NSRect) -> NSRect {
        let win = ensureWindow()
        let centeredFrame = Self.centeredWindowFrame(size: Self.windowSize, in: visibleFrame)
        win.setFrame(centeredFrame, display: false)
        win.contentViewController?.view.layoutSubtreeIfNeeded()
        return win.frame
    }

    private func screenContainingMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    }

    private func ensureWindow() -> ColdBrewPreferencesWindow {
        if let window {
            return window
        }

        let initialRect = NSRect(origin: .zero, size: Self.windowSize)
        let win = ColdBrewPreferencesWindow(
            contentRect: initialRect,
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.level = .normal
        win.collectionBehavior = [.moveToActiveSpace]
        win.title = L10n.tr("preferences.window.title")
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.titlebarSeparatorStyle = .none
        win.isMovableByWindowBackground = true
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.appearance = store.preferences.appearance.nsAppearance
        win.isReleasedWhenClosed = false
        win.isRestorable = false
        win.standardWindowButton(.zoomButton)?.isEnabled = false
        win.delegate = self

        let hosting = NSHostingController(
            rootView: ColdBrewPreferencesView(
                store: store,
                initialTab: .general,
                useLiveGlassBackdrop: true,
                showMockWindowControls: false
            )
        )
        hosting.sizingOptions = []
        hosting.view.wantsLayer = true
        hosting.view.layer?.backgroundColor = NSColor.clear.cgColor
        win.contentViewController = hosting
        win.setContentSize(Self.windowSize)
        win.minSize = Self.windowSize
        win.maxSize = Self.windowSize

        self.window = win
        return win
    }
}
