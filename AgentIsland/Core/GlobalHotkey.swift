import Carbon
import AppKit
import os.log

// MARK: - Hotkey Notification Names

extension Notification.Name {
    static let hotkeyApprove = Notification.Name("agentisland.hotkey.approve")
    static let hotkeyReject = Notification.Name("agentisland.hotkey.reject")
    static let hotkeyAlwaysAllow = Notification.Name("agentisland.hotkey.alwaysAllow")
    static let hotkeyAutoApprove = Notification.Name("agentisland.hotkey.autoApprove")
    static let hotkeyJumpToTerminal = Notification.Name("agentisland.hotkey.jumpToTerminal")
    static let hotkeySelectOption = Notification.Name("agentisland.hotkey.selectOption")
    static let hotkeySubmitMultiSelect = Notification.Name("agentisland.hotkey.submitMultiSelect")
    static let hotkeySwitchSession = Notification.Name("agentisland.hotkey.switchSession")
}

// MARK: - GlobalHotkey

@MainActor
final class GlobalHotkey {
    static let shared = GlobalHotkey()
    private let logger = Logger(subsystem: "com.agentisland.app", category: "GlobalHotkey")
    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var panelShortcutsActive = false

    private init() {}

    // MARK: - Start / Stop

    func start() {
        guard eventTap == nil else { return }

        // We need an unowned reference to avoid capturing self in a C callback.
        // Store the pointer in a context that the C callback can read.
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: globalHotkeyCallback,
            userInfo: userInfo
        ) else {
            logger.warning("Failed to create CGEvent tap. Accessibility permission may be required.")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)

        logger.info("Global hotkey event tap started")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
            // CFMachPort is automatically invalidated when no longer referenced
            eventTap = nil
            runLoopSource = nil
            logger.info("Global hotkey event tap stopped")
        }
    }

    // MARK: - Panel Shortcuts

    func registerPanelShortcuts() { panelShortcutsActive = true }
    func unregisterPanelShortcuts() { panelShortcutsActive = false }

    // MARK: - Modifier Resolution

    /// Convert the stored modifier key name to CGEventFlags.
    private var activeModifierFlag: CGEventFlags {
        switch AppSettings.modifierKey.lowercased() {
        case "command", "cmd":
            return .maskCommand
        case "option", "alt":
            return .maskAlternate
        case "shift":
            return .maskShift
        case "control", "ctrl":
            return .maskControl
        default:
            return .maskControl
        }
    }

    /// Convert the stored toggle key to a virtual keycode.
    private var toggleKeyCode: CGKeyCode? {
        Self.keyCodeForCharacter(AppSettings.togglePanelHotkey.uppercased())
    }

    // MARK: - Event Handling

    /// Called from the C callback on the main thread context.
    /// Extract values from the event before crossing into MainActor isolation
    /// to avoid sending non-Sendable CGEvent across boundaries.
    nonisolated func handleKeyEvent(_ event: CGEvent) -> Bool {
        let flags = event.flags
        let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        return MainActor.assumeIsolated {
            handleKeyEventOnMain(flags: flags, keyCode: keyCode)
        }
    }

    private func handleKeyEventOnMain(flags: CGEventFlags, keyCode: CGKeyCode) -> Bool {
        let modifierActive = flags.contains(activeModifierFlag)

        // --- Global toggle: modifier + toggleKey ---
        if modifierActive, let expected = toggleKeyCode, keyCode == expected {
            NotchPanelManager.shared.toggle()
            return true // suppress the event
        }

        // --- Panel-specific shortcuts (only when panel is expanded) ---
        guard panelShortcutsActive, NotchPanelManager.shared.isExpanded else {
            return false
        }

        // modifier + key shortcuts
        if modifierActive {
            switch keyCode {
            case Self.keyCodeForCharacter("Y"):
                NotificationCenter.default.post(name: .hotkeyApprove, object: nil)
                return true
            case Self.keyCodeForCharacter("N"):
                NotificationCenter.default.post(name: .hotkeyReject, object: nil)
                return true
            case Self.keyCodeForCharacter("A"):
                NotificationCenter.default.post(name: .hotkeyAlwaysAllow, object: nil)
                return true
            case Self.keyCodeForCharacter("B"):
                NotificationCenter.default.post(name: .hotkeyAutoApprove, object: nil)
                return true
            case Self.keyCodeForCharacter("T"):
                NotificationCenter.default.post(name: .hotkeyJumpToTerminal, object: nil)
                return true
            default:
                break
            }

            // modifier + 1-9: switch session
            if let digit = Self.digitFromKeyCode(keyCode), digit >= 1, digit <= 9 {
                NotificationCenter.default.post(
                    name: .hotkeySwitchSession,
                    object: nil,
                    userInfo: ["index": digit]
                )
                return true
            }

            // modifier + Return: submit multi-select
            if keyCode == Self.kVK_Return {
                NotificationCenter.default.post(name: .hotkeySubmitMultiSelect, object: nil)
                return true
            }
        }

        // Non-modifier panel shortcuts
        switch keyCode {
        case Self.kVK_UpArrow:
            NotificationCenter.default.post(
                name: .hotkeySelectOption,
                object: nil,
                userInfo: ["direction": "up"]
            )
            return true
        case Self.kVK_DownArrow:
            NotificationCenter.default.post(
                name: .hotkeySelectOption,
                object: nil,
                userInfo: ["direction": "down"]
            )
            return true
        case Self.kVK_Escape:
            NotchPanelManager.shared.collapse()
            return true
        default:
            break
        }

        return false
    }

    // MARK: - Keycode Helpers

    // Common virtual keycodes (from Events.h / Carbon)
    private static let kVK_Return: CGKeyCode = 0x24
    private static let kVK_Escape: CGKeyCode = 0x35
    private static let kVK_UpArrow: CGKeyCode = 0x7E
    private static let kVK_DownArrow: CGKeyCode = 0x7F

    /// Map a single uppercase character to its virtual keycode.
    private static func keyCodeForCharacter(_ char: String) -> CGKeyCode? {
        let map: [String: CGKeyCode] = [
            "A": 0x00, "S": 0x01, "D": 0x02, "F": 0x03,
            "H": 0x04, "G": 0x05, "Z": 0x06, "X": 0x07,
            "C": 0x08, "V": 0x09, "B": 0x0B, "Q": 0x0C,
            "W": 0x0D, "E": 0x0E, "R": 0x0F, "Y": 0x10,
            "T": 0x11, "1": 0x12, "2": 0x13, "3": 0x14,
            "4": 0x15, "5": 0x17, "6": 0x16, "7": 0x1A,
            "8": 0x1C, "9": 0x19, "0": 0x1D, "O": 0x1F,
            "U": 0x20, "I": 0x22, "P": 0x23, "L": 0x25,
            "J": 0x26, "K": 0x28, "N": 0x2D, "M": 0x2E,
        ]
        return map[char]
    }

    /// Return 0-9 for digit keycodes, nil otherwise.
    private static func digitFromKeyCode(_ keyCode: CGKeyCode) -> Int? {
        let digitMap: [CGKeyCode: Int] = [
            0x12: 1, 0x13: 2, 0x14: 3, 0x15: 4,
            0x17: 5, 0x16: 6, 0x1A: 7, 0x1C: 8, 0x19: 9,
        ]
        return digitMap[keyCode]
    }
}

// MARK: - C Callback

/// CGEvent tap callback (must be a plain C function, not a closure).
private func globalHotkeyCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    // Handle tap disabled events (system may disable tap under load)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        // Re-enable the tap
        if let userInfo {
            let instance = Unmanaged<GlobalHotkey>.fromOpaque(userInfo).takeUnretainedValue()
            // Re-enable on next run loop iteration
            DispatchQueue.main.async {
                if let tap = instance.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
            }
        }
        return Unmanaged.passUnretained(event)
    }

    guard type == .keyDown, let userInfo else {
        return Unmanaged.passUnretained(event)
    }

    let instance = Unmanaged<GlobalHotkey>.fromOpaque(userInfo).takeUnretainedValue()
    let consumed = instance.handleKeyEvent(event)

    if consumed {
        return nil // suppress the event
    }
    return Unmanaged.passUnretained(event)
}
