import Carbon.HIToolbox
import Foundation
import ServiceManagement

nonisolated protocol LoginItemBackend: Sendable {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

nonisolated struct SMAppServiceLoginItemBackend: LoginItemBackend {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
        } else if SMAppService.mainApp.status == .enabled {
            try SMAppService.mainApp.unregister()
        }
    }
}

nonisolated enum GlobalHotKeyAction: UInt32, CaseIterable, Sendable {
    case toggleAwake = 1
    case togglePopover = 2
}

nonisolated protocol GlobalHotKeyBackend: Sendable {
    func register(action: GlobalHotKeyAction, shortcut: GlobalShortcut?, handler: @escaping @Sendable () -> Void)
    func unregisterAll()
}

nonisolated struct NoOpHotKeyBackend: GlobalHotKeyBackend {
    func register(action: GlobalHotKeyAction, shortcut: GlobalShortcut?, handler: @escaping @Sendable () -> Void) {}
    func unregisterAll() {}
}

nonisolated private let coldBrewHotKeySignature: OSType = 0x43425257 // "CBRW"

nonisolated final class CarbonHotKeyBackend: GlobalHotKeyBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var hotKeyRefs: [GlobalHotKeyAction: EventHotKeyRef] = [:]
    private var handlers: [UInt32: @Sendable () -> Void] = [:]
    private var eventHandlerRef: EventHandlerRef?

    deinit {
        unregisterAll()
    }

    func register(action: GlobalHotKeyAction, shortcut: GlobalShortcut?, handler: @escaping @Sendable () -> Void) {
        lock.withLock {
            if let existing = hotKeyRefs.removeValue(forKey: action) {
                UnregisterEventHotKey(existing)
            }
            handlers.removeValue(forKey: action.rawValue)

            guard let shortcut else { return }
            installEventHandlerIfNeededLocked()

            var ref: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: coldBrewHotKeySignature, id: action.rawValue)
            let status = RegisterEventHotKey(
                shortcut.keyCode,
                shortcut.modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                hotKeyRefs[action] = ref
                handlers[action.rawValue] = handler
            }
        }
    }

    func unregisterAll() {
        lock.withLock {
            for (_, ref) in hotKeyRefs {
                UnregisterEventHotKey(ref)
            }
            hotKeyRefs.removeAll()
            handlers.removeAll()
            if let eventHandlerRef {
                RemoveEventHandler(eventHandlerRef)
                self.eventHandlerRef = nil
            }
        }
    }

    private func installEventHandlerIfNeededLocked() {
        guard eventHandlerRef == nil else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        var ref: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, userData in
                guard let eventRef, let userData else {
                    return OSStatus(eventNotHandledErr)
                }
                var hotKeyID = EventHotKeyID()
                let paramStatus = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard paramStatus == noErr, hotKeyID.signature == coldBrewHotKeySignature else {
                    return OSStatus(eventNotHandledErr)
                }
                let backend = Unmanaged<CarbonHotKeyBackend>.fromOpaque(userData).takeUnretainedValue()
                backend.dispatch(id: hotKeyID.id)
                return noErr
            },
            1,
            &spec,
            userData,
            &ref
        )
        if status == noErr {
            eventHandlerRef = ref
        }
    }

    private func dispatch(id: UInt32) {
        let handler = lock.withLock { handlers[id] }
        guard let handler else { return }
        DispatchQueue.main.async {
            handler()
        }
    }
}
