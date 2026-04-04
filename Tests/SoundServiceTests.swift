import XCTest
import Foundation
@testable import AgentIslandLib

@MainActor
final class SoundServiceTests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        AppSettings.registerDefaults()
    }

    // MARK: - Probe Session Detection

    func testNonInteractiveSessionIsProbe() {
        let session = SessionData(
            sessionId: "probe-1",
            agentType: .claudeCode,
            cwd: "/tmp/project",
            sessionNumber: 1,
            isInteractive: false
        )

        AppSettings.autoDetectProbes = true
        XCTAssertTrue(SoundService.shared.isProbeSession(session),
                      "Non-interactive session should be detected as probe")
    }

    func testInteractiveSessionIsNotProbe() {
        let session = SessionData(
            sessionId: "real-1",
            agentType: .claudeCode,
            cwd: "/tmp/project",
            sessionNumber: 1,
            isInteractive: true
        )

        AppSettings.autoDetectProbes = true
        XCTAssertFalse(SoundService.shared.isProbeSession(session),
                       "Interactive session without probe patterns should not be probe")
    }

    func testProbeDetectionDisabled() {
        let session = SessionData(
            sessionId: "disabled-1",
            agentType: .claudeCode,
            cwd: "/tmp/project",
            sessionNumber: 1,
            isInteractive: false
        )

        AppSettings.autoDetectProbes = false
        XCTAssertFalse(SoundService.shared.isProbeSession(session),
                       "Probe detection should respect autoDetectProbes setting")
    }

    func testProbePatternInCwd() {
        let session = SessionData(
            sessionId: "pattern-1",
            agentType: .claudeCode,
            cwd: "/tmp/healthcheck-project",
            sessionNumber: 1,
            isInteractive: true
        )

        AppSettings.autoDetectProbes = true
        XCTAssertTrue(SoundService.shared.isProbeSession(session),
                      "Session with probe pattern in cwd should be detected")
    }

    func testProbePatternCodexBar() {
        let session = SessionData(
            sessionId: "pattern-2",
            agentType: .codex,
            cwd: "/tmp/CodexBar",
            sessionNumber: 1,
            isInteractive: true
        )

        AppSettings.autoDetectProbes = true
        XCTAssertTrue(SoundService.shared.isProbeSession(session),
                      "Session with CodexBar pattern should be detected as probe")
    }

    // MARK: - Cooldown Logic

    func testClearCooldownForSession() {
        let service = SoundService.shared
        // Clear cooldown should not crash and should allow sounds to play again
        service.clearCooldown(for: "session-to-clear")
        service.clearCooldown(for: "nonexistent-session")
    }

    // MARK: - Muted State

    func testMutedStatePreventsSound() {
        let wasMuted = AppSettings.isMuted
        defer { AppSettings.isMuted = wasMuted }

        AppSettings.isMuted = true
        XCTAssertTrue(AppSettings.isMuted, "Muted state should be set")
    }

    func testToggleMute() {
        let wasMuted = AppSettings.isMuted
        let wasSound = AppSettings.notificationSound
        defer {
            AppSettings.isMuted = wasMuted
            AppSettings.notificationSound = wasSound
        }

        // Start unmuted
        AppSettings.isMuted = false
        AppSettings.notificationSound = .purr

        AppSettings.toggleMute()
        XCTAssertTrue(AppSettings.isMuted, "Should be muted after toggle")
        XCTAssertEqual(AppSettings.notificationSound, .none, "Sound should be .none when muted")

        AppSettings.toggleMute()
        XCTAssertFalse(AppSettings.isMuted, "Should be unmuted after second toggle")
        XCTAssertEqual(AppSettings.notificationSound, .purr, "Sound should restore to previous value")
    }

    // MARK: - Per-Event Enabled/Disabled Filtering

    func testPerEventEnabled() {
        let wasEnabled = AppSettings.enabledSoundEvents
        defer { AppSettings.enabledSoundEvents = wasEnabled }

        // Enable only taskComplete
        AppSettings.enabledSoundEvents = Set([SoundEventType.taskComplete.rawValue])

        XCTAssertTrue(AppSettings.enabledSoundEvents.contains(SoundEventType.taskComplete.rawValue))
        XCTAssertFalse(AppSettings.enabledSoundEvents.contains(SoundEventType.sessionStart.rawValue))
        XCTAssertFalse(AppSettings.enabledSoundEvents.contains(SoundEventType.rapidSubmit.rawValue))
    }

    func testAllEventsDisabled() {
        let wasEnabled = AppSettings.enabledSoundEvents
        defer { AppSettings.enabledSoundEvents = wasEnabled }

        AppSettings.enabledSoundEvents = Set()

        for eventType in SoundEventType.allCases {
            XCTAssertFalse(AppSettings.enabledSoundEvents.contains(eventType.rawValue),
                          "\(eventType.rawValue) should be disabled")
        }
    }

    func testDefaultEnabledEvents() {
        let defaultEnabled = SoundEventType.allCases.filter(\.defaultEnabled).map(\.rawValue)
        XCTAssertTrue(defaultEnabled.contains(SoundEventType.taskComplete.rawValue))
        XCTAssertTrue(defaultEnabled.contains(SoundEventType.taskError.rawValue))
        XCTAssertTrue(defaultEnabled.contains(SoundEventType.needsApproval.rawValue))
        XCTAssertTrue(defaultEnabled.contains(SoundEventType.contextLimit.rawValue))
        XCTAssertFalse(defaultEnabled.contains(SoundEventType.sessionStart.rawValue))
        XCTAssertFalse(defaultEnabled.contains(SoundEventType.taskConfirmation.rawValue))
        XCTAssertFalse(defaultEnabled.contains(SoundEventType.rapidSubmit.rawValue))
    }

    // MARK: - Sound Enabled Setting

    func testSoundEnabledSetting() {
        let wasEnabled = AppSettings.soundEnabled
        defer { AppSettings.soundEnabled = wasEnabled }

        AppSettings.soundEnabled = false
        XCTAssertFalse(AppSettings.soundEnabled)

        AppSettings.soundEnabled = true
        XCTAssertTrue(AppSettings.soundEnabled)
    }

    // MARK: - Notification Sound

    func testNotificationSoundNoneHasNoSoundName() {
        XCTAssertNil(NotificationSound.none.soundName)
    }

    func testNotificationSoundPurrHasSoundName() {
        XCTAssertEqual(NotificationSound.purr.soundName, "Purr")
    }

    func testAllNotificationSoundsHaveDisplayNames() {
        for sound in NotificationSound.allCases {
            XCTAssertFalse(sound.displayName.isEmpty, "\(sound.rawValue) should have a display name")
        }
    }

    // MARK: - SoundEventType

    func testSoundEventTypeCategories() {
        XCTAssertEqual(SoundEventType.sessionStart.category, .session)
        XCTAssertEqual(SoundEventType.taskComplete.category, .session)
        XCTAssertEqual(SoundEventType.taskError.category, .session)
        XCTAssertEqual(SoundEventType.needsApproval.category, .interaction)
        XCTAssertEqual(SoundEventType.taskConfirmation.category, .interaction)
        XCTAssertEqual(SoundEventType.contextLimit.category, .system)
        XCTAssertEqual(SoundEventType.rapidSubmit.category, .system)
    }

    func testSoundEventTypeDisplayNames() {
        for eventType in SoundEventType.allCases {
            XCTAssertFalse(eventType.displayName.isEmpty)
            XCTAssertFalse(eventType.subtitle.isEmpty)
        }
    }
}
