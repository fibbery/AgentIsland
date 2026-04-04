import AppKit
import os.log
import SwiftUI

private let logger = Logger(subsystem: "com.agentisland.app", category: "AppDelegate")

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notchPanel: NotchPanel?
    private let windowHeight: CGFloat = 500

    // MARK: - Launch

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // 1. Register user-defaults
        AppSettings.registerDefaults()

        // 2. Hide from Dock / Cmd-Tab
        NSApplication.shared.setActivationPolicy(.accessory)

        // 3. Register agent providers
        AgentRegistry.shared.register(ClaudeCodeProvider())
        AgentRegistry.shared.register(CodexProvider())

        // 4. Build the notch overlay window
        setupNotchWindow()

        // 5. Track display changes (resolution, arrangement, connect/disconnect)
        observeScreenChanges()

        // 6. Restart polling after system wake
        observeWakeNotifications()

        // 7. Start hook services (install hooks + socket server)
        startHookServices()

        // 8. Start usage service (Claude Code usage polling)
        startUsageService()

        // 9. Global hotkeys
        GlobalHotkey.shared.start()

        // 10. Smart behavior (auto-hide, fullscreen detection)
        SmartBehaviorManager.shared.start()
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - Notch Window

    private func setupNotchWindow() {
        ScreenSelector.shared.refreshScreens()
        guard let screen = ScreenSelector.shared.selectedScreen else { return }
        NotchPanelManager.shared.updateGeometry(for: screen)

        let panel = NotchPanel(frame: windowFrame(for: screen))

        let contentView = NotchContentView()
        let hostingView = NSHostingView(rootView: contentView)

        let hitTestView = NotchHitTestView()
        hitTestView.panelManager = NotchPanelManager.shared
        hitTestView.addSubview(hostingView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: hitTestView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: hitTestView.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: hitTestView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: hitTestView.trailingAnchor),
        ])

        panel.contentView = hitTestView
        panel.orderFrontRegardless()

        self.notchPanel = panel
    }

    // MARK: - Screen Changes

    private func observeScreenChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(repositionWindow),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func repositionWindow() {
        MainActor.assumeIsolated {
            guard let panel = notchPanel else { return }
            ScreenSelector.shared.refreshScreens()
            guard let screen = ScreenSelector.shared.selectedScreen else { return }

            NotchPanelManager.shared.updateGeometry(for: screen)
            panel.setFrame(windowFrame(for: screen), display: true)
        }
    }

    // MARK: - System Wake

    private func observeWakeNotifications() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleSystemWake() {
        MainActor.assumeIsolated {
            logger.info("System woke — restarting usage polling")
            for provider in AgentRegistry.shared.enabledProviders() {
                provider.usageService?.startPolling(afterSystemWake: true)
            }
        }
    }

    // MARK: - Hook Services

    private func startHookServices() {
        AgentRegistry.shared.installAllHooks()
        SocketServer.shared.start { event in
            Task { @MainActor in
                if let agentEvent = AgentRegistry.shared.route(event) {
                    AgentStateMachine.shared.handleEvent(agentEvent)
                }
            }
        }
    }

    // MARK: - Usage Service

    private func startUsageService() {
        for provider in AgentRegistry.shared.enabledProviders() {
            provider.usageService?.startPolling()
        }
    }

    // MARK: - Window Frame

    private func windowFrame(for screen: NSScreen) -> NSRect {
        let screenFrame = screen.frame
        return NSRect(
            x: screenFrame.origin.x,
            y: screenFrame.maxY - windowHeight,
            width: screenFrame.width,
            height: windowHeight
        )
    }
}
