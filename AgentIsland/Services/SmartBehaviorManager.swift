import AppKit
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "SmartBehavior")

@MainActor
@Observable
final class SmartBehaviorManager {
    static let shared = SmartBehaviorManager()

    private var fullscreenObserver: Any?
    private var autoHideTimer: Task<Void, Never>?
    private var sessionCountObservation: Task<Void, Never>?

    /// Tracks whether we hid the panel due to fullscreen, so we can restore it.
    private var hiddenByFullscreen = false

    private static let autoHideDelay: Duration = .seconds(10)

    private init() {}

    // MARK: - Lifecycle

    func start() {
        observeFullscreen()
        observeSessionCount()
        logger.info("SmartBehaviorManager started")
    }

    func stop() {
        if let observer = fullscreenObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            fullscreenObserver = nil
        }
        autoHideTimer?.cancel()
        autoHideTimer = nil
        sessionCountObservation?.cancel()
        sessionCountObservation = nil
        logger.info("SmartBehaviorManager stopped")
    }

    // MARK: - Fullscreen Hide

    /// When the user enters a fullscreen app and the setting is enabled,
    /// collapse the notch panel. Restore when leaving fullscreen.
    private func observeFullscreen() {
        fullscreenObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleSpaceChange()
            }
        }
    }

    private func handleSpaceChange() {
        guard AppSettings.hideInFullscreen else { return }

        let isFrontmostFullscreen = Self.checkFrontmostAppIsFullscreen()

        if isFrontmostFullscreen {
            if NotchPanelManager.shared.isExpanded {
                NotchPanelManager.shared.collapse()
                hiddenByFullscreen = true
                logger.debug("Collapsed panel due to fullscreen app")
            }
        } else if hiddenByFullscreen {
            hiddenByFullscreen = false
            // Don't auto-expand when leaving fullscreen; just allow normal behavior
            logger.debug("Fullscreen exited, panel can be expanded again")
        }
    }

    private static func checkFrontmostAppIsFullscreen() -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }

        // Check if any window of the frontmost app is fullscreen using CGWindowListCopyWindowInfo
        let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []

        let pid = frontApp.processIdentifier
        for window in windowList {
            guard let ownerPID = window[kCGWindowOwnerPID as String] as? Int32,
                  ownerPID == pid else { continue }

            // A fullscreen window typically has the same bounds as the screen
            if let boundsDict = window[kCGWindowBounds as String] as? [String: CGFloat],
               let windowWidth = boundsDict["Width"],
               let windowHeight = boundsDict["Height"] {
                if let screen = NSScreen.main {
                    let screenFrame = screen.frame
                    if windowWidth >= screenFrame.width && windowHeight >= screenFrame.height {
                        return true
                    }
                }
            }
        }
        return false
    }

    // MARK: - Auto-Hide (No Active Sessions)

    /// Observe the session count and auto-hide the panel after a delay
    /// when all sessions end.
    private func observeSessionCount() {
        sessionCountObservation = Task { [weak self] in
            var previousCount = SessionStore.shared.activeSessionCount
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { break }

                let currentCount = SessionStore.shared.activeSessionCount

                if currentCount == 0 && previousCount > 0 {
                    self?.scheduleAutoHide()
                } else if currentCount > 0 {
                    self?.cancelAutoHide()
                }

                previousCount = currentCount
            }
        }
    }

    private func scheduleAutoHide() {
        guard AppSettings.autoHideNoSessions else { return }
        autoHideTimer?.cancel()
        autoHideTimer = Task {
            try? await Task.sleep(for: Self.autoHideDelay)
            guard !Task.isCancelled else { return }
            if SessionStore.shared.activeSessionCount == 0 && NotchPanelManager.shared.isExpanded {
                NotchPanelManager.shared.collapse()
                logger.info("Auto-hidden panel: no active sessions")
            }
        }
    }

    private func cancelAutoHide() {
        autoHideTimer?.cancel()
        autoHideTimer = nil
    }

    // MARK: - Smart Suppress

    /// Check whether expanding the panel should be suppressed because a
    /// terminal/IDE is focused and the user likely doesn't want interruption.
    func shouldSuppressAutoExpand() -> Bool {
        guard AppSettings.smartSuppress else { return false }
        return TerminalFocusDetector.isTerminalFocused()
    }
}
