import Foundation

struct AppSettings {
    // MARK: - UserDefaults Keys

    private enum Keys {
        static let isUsageEnabled = "isUsageEnabled"
        static let hideInFullscreen = "hideInFullscreen"
        static let autoHideNoSessions = "autoHideNoSessions"
        static let smartSuppress = "smartSuppress"
        static let mouseLeaveCollapse = "mouseLeaveCollapse"
        static let showUsage = "showUsage"
        static let usageDisplayMode = "usageDisplayMode"
        static let notchDisplayMode = "notchDisplayMode"
        static let contentFontSize = "contentFontSize"
        static let completionCardHeight = "completionCardHeight"
        static let maxPanelHeight = "maxPanelHeight"
        static let showSubagentDetails = "showSubagentDetails"
        static let soundEnabled = "soundEnabled"
        static let soundVolume = "soundVolume"
        static let enabledSoundEvents = "enabledSoundEvents"
        static let autoDetectProbes = "autoDetectProbes"
        static let isMuted = "isMuted"
        static let previousNotificationSound = "previousNotificationSound"
        static let modifierKey = "modifierKey"
        static let togglePanelHotkey = "togglePanelHotkey"
        static let enabledAgents = "enabledAgents"
        static let notificationSound = "notificationSound"
    }

    // MARK: - Register Defaults

    static func registerDefaults() {
        let defaultEnabledEvents = SoundEventType.allCases
            .filter(\.defaultEnabled)
            .map(\.rawValue)
        let defaultEnabledEventsData = try? JSONEncoder().encode(defaultEnabledEvents)

        UserDefaults.standard.register(defaults: [
            Keys.isUsageEnabled: false,
            Keys.hideInFullscreen: true,
            Keys.autoHideNoSessions: false,
            Keys.smartSuppress: true,
            Keys.mouseLeaveCollapse: true,
            Keys.showUsage: true,
            Keys.usageDisplayMode: "used",
            Keys.notchDisplayMode: "detailed",
            Keys.contentFontSize: 11,
            Keys.completionCardHeight: 90,
            Keys.maxPanelHeight: 560,
            Keys.showSubagentDetails: false,
            Keys.soundEnabled: true,
            Keys.soundVolume: Float(0.3),
            Keys.enabledSoundEvents: defaultEnabledEventsData as Any,
            Keys.autoDetectProbes: false,
            Keys.isMuted: false,
            Keys.modifierKey: "control",
            Keys.togglePanelHotkey: "G",
            Keys.enabledAgents: ["claude_code", "codex"],
            Keys.notificationSound: NotificationSound.purr.rawValue,
        ])
    }

    // MARK: - System

    static var isUsageEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.isUsageEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.isUsageEnabled) }
    }

    // MARK: - Behavior

    static var hideInFullscreen: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.hideInFullscreen) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.hideInFullscreen) }
    }

    static var autoHideNoSessions: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.autoHideNoSessions) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.autoHideNoSessions) }
    }

    static var smartSuppress: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.smartSuppress) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.smartSuppress) }
    }

    static var mouseLeaveCollapse: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.mouseLeaveCollapse) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.mouseLeaveCollapse) }
    }

    static var showUsage: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.showUsage) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.showUsage) }
    }

    static var usageDisplayMode: String {
        get { UserDefaults.standard.string(forKey: Keys.usageDisplayMode) ?? "used" }
        set { UserDefaults.standard.set(newValue, forKey: Keys.usageDisplayMode) }
    }

    // MARK: - Display

    static var notchDisplayMode: String {
        get { UserDefaults.standard.string(forKey: Keys.notchDisplayMode) ?? "detailed" }
        set { UserDefaults.standard.set(newValue, forKey: Keys.notchDisplayMode) }
    }

    static var contentFontSize: Int {
        get { UserDefaults.standard.integer(forKey: Keys.contentFontSize) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.contentFontSize) }
    }

    static var completionCardHeight: Int {
        get { UserDefaults.standard.integer(forKey: Keys.completionCardHeight) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.completionCardHeight) }
    }

    static var maxPanelHeight: Int {
        get { UserDefaults.standard.integer(forKey: Keys.maxPanelHeight) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.maxPanelHeight) }
    }

    static var showSubagentDetails: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.showSubagentDetails) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.showSubagentDetails) }
    }

    // MARK: - Sound

    static var soundEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.soundEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.soundEnabled) }
    }

    static var soundVolume: Float {
        get { UserDefaults.standard.float(forKey: Keys.soundVolume) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.soundVolume) }
    }

    static var enabledSoundEvents: Set<String> {
        get {
            guard let data = UserDefaults.standard.data(forKey: Keys.enabledSoundEvents),
                  let array = try? JSONDecoder().decode([String].self, from: data) else {
                return Set(
                    SoundEventType.allCases
                        .filter(\.defaultEnabled)
                        .map(\.rawValue)
                )
            }
            return Set(array)
        }
        set {
            if let data = try? JSONEncoder().encode(Array(newValue)) {
                UserDefaults.standard.set(data, forKey: Keys.enabledSoundEvents)
            }
        }
    }

    static var autoDetectProbes: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.autoDetectProbes) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.autoDetectProbes) }
    }

    // MARK: - Sound (mute)

    static var isMuted: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.isMuted) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.isMuted) }
    }

    static func toggleMute() {
        if isMuted {
            notificationSound = previousSound ?? .purr
            isMuted = false
        } else {
            previousSound = notificationSound
            notificationSound = .none
            isMuted = true
        }
    }

    private static var previousSound: NotificationSound? {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: Keys.previousNotificationSound) else {
                return nil
            }
            return NotificationSound(rawValue: rawValue)
        }
        set {
            UserDefaults.standard.set(newValue?.rawValue, forKey: Keys.previousNotificationSound)
        }
    }

    // MARK: - Shortcuts

    static var modifierKey: String {
        get { UserDefaults.standard.string(forKey: Keys.modifierKey) ?? "control" }
        set { UserDefaults.standard.set(newValue, forKey: Keys.modifierKey) }
    }

    static var togglePanelHotkey: String {
        get { UserDefaults.standard.string(forKey: Keys.togglePanelHotkey) ?? "G" }
        set { UserDefaults.standard.set(newValue, forKey: Keys.togglePanelHotkey) }
    }

    // MARK: - Agents

    static var enabledAgents: [String] {
        get { UserDefaults.standard.stringArray(forKey: Keys.enabledAgents) ?? ["claude_code", "codex"] }
        set { UserDefaults.standard.set(newValue, forKey: Keys.enabledAgents) }
    }

    // MARK: - Notification Sound

    static var notificationSound: NotificationSound {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: Keys.notificationSound),
                  let sound = NotificationSound(rawValue: rawValue) else {
                return .purr
            }
            return sound
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: Keys.notificationSound)
        }
    }

    // MARK: - Anthropic API Key

    static var anthropicApiKey: String? {
        get { KeychainManager.getAnthropicApiKey(allowInteraction: true) }
        set { KeychainManager.setAnthropicApiKey(newValue) }
    }

    // MARK: - Claude Usage Recovery

    private static let claudeUsageRecoverySnapshotKey = "claudeUsageRecoverySnapshot"

    static var claudeUsageRecoverySnapshot: ClaudeUsageRecoverySnapshot? {
        get {
            guard let data = UserDefaults.standard.data(forKey: claudeUsageRecoverySnapshotKey) else {
                return nil
            }
            return try? JSONDecoder().decode(ClaudeUsageRecoverySnapshot.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: claudeUsageRecoverySnapshotKey)
            } else {
                UserDefaults.standard.removeObject(forKey: claudeUsageRecoverySnapshotKey)
            }
        }
    }
}
