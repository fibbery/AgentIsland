import AppKit
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "SoundService")

@MainActor
@Observable
final class SoundService {
    static let shared = SoundService()

    @ObservationIgnored
    private var lastSoundTimes: [String: Date] = [:]
    private static let cooldown: TimeInterval = 2.0

    private init() {}

    // MARK: - Public API

    /// Play a sound for a specific event type
    func play(_ eventType: SoundEventType, sessionId: String, isInteractive: Bool) {
        // Check global sound enabled
        guard AppSettings.soundEnabled, !AppSettings.isMuted else {
            logger.debug("Sound disabled or muted, skipping")
            return
        }

        // Check per-event enabled
        guard AppSettings.enabledSoundEvents.contains(eventType.rawValue) else {
            logger.debug("Event type \(eventType.rawValue, privacy: .public) not enabled, skipping")
            return
        }

        // Skip non-interactive sessions
        guard isInteractive else {
            logger.debug("Non-interactive session, skipping sound")
            return
        }

        // Suppress when terminal is focused
        if TerminalFocusDetector.isTerminalFocused() {
            logger.debug("Terminal focused, skipping notification sound")
            return
        }

        // Cooldown check
        let now = Date()
        if let lastPlayed = lastSoundTimes[sessionId],
           now.timeIntervalSince(lastPlayed) < Self.cooldown {
            logger.debug("Sound cooldown active for session \(sessionId, privacy: .public)")
            return
        }
        lastSoundTimes[sessionId] = now

        playSound()
    }

    /// Play notification sound (used by StateMachine)
    func playNotificationSound(sessionId: String, isInteractive: Bool) {
        play(.taskComplete, sessionId: sessionId, isInteractive: isInteractive)
    }

    /// Preview a sound (for settings UI)
    func previewSound(_ sound: NotificationSound) {
        guard let soundName = sound.soundName else { return }
        playSound(named: soundName)
    }

    /// Clear cooldown for a session (on session end)
    func clearCooldown(for sessionId: String) {
        lastSoundTimes.removeValue(forKey: sessionId)
    }

    // MARK: - Probe Detection

    /// Check if a session is a probe/healthcheck session
    func isProbeSession(_ session: SessionData) -> Bool {
        guard AppSettings.autoDetectProbes else { return false }

        // Non-interactive sessions are probes
        if !session.isInteractive { return true }

        // Check known probe patterns in cwd or prompt
        let probePatterns = ["CodexBar", "ClaudeProbe", "healthcheck", "ping"]
        let cwd = session.cwd.lowercased()
        let prompt = (session.lastUserPrompt ?? "").lowercased()

        return probePatterns.contains { pattern in
            cwd.contains(pattern.lowercased()) || prompt.contains(pattern.lowercased())
        }
    }

    // MARK: - Private

    private func playSound() {
        let sound = AppSettings.notificationSound
        guard let soundName = sound.soundName else {
            logger.debug("Notification sound disabled")
            return
        }
        playSound(named: soundName)
    }

    private func playSound(named soundName: String) {
        guard let nsSound = NSSound(named: NSSound.Name(soundName)) else {
            logger.warning("Sound not found: \(soundName, privacy: .public)")
            return
        }
        nsSound.volume = AppSettings.soundVolume
        nsSound.play()
        logger.debug("Playing sound: \(soundName, privacy: .public)")
    }
}
