import SwiftUI

@MainActor
protocol UsageServiceProtocol: AnyObject {
    var currentUsage: UsageData? { get }
    var isLoading: Bool { get }
    var isConnected: Bool { get }
    var error: String? { get }
    var statusMessage: String? { get }
    var isUsageStale: Bool { get }
    var recoveryAction: String? { get }
    func startPolling(afterSystemWake: Bool)
    func connectAndStartPolling()
    func retryNow()
}

// Default no-arg overload
extension UsageServiceProtocol {
    func startPolling() { startPolling(afterSystemWake: false) }
}

struct UsageData {
    let used: Double      // amount used
    let total: Double     // total quota
    let resetDate: Date?  // when quota resets

    var remaining: Double { total - used }
    var percentage: Double { total > 0 ? used / total : 0 }
}

@MainActor
protocol AgentProvider: AnyObject {
    var agentType: AgentType { get }
    var displayName: String { get }
    var badgeColor: Color { get }

    // Hook management
    var isHookInstalled: Bool { get }
    func installHook() throws
    func uninstallHook()

    // Event normalization - returns nil for unrecognized events
    func parseEvent(_ rawEvent: HookEvent) -> AgentEvent?

    // Usage tracking (optional - nil means no usage tracking)
    var usageService: UsageServiceProtocol? { get }

    // Conversation file path
    func sessionFilePath(sessionId: String, cwd: String) -> String?

    // Config paths
    var configDirectory: URL { get }
    var settingsFilePath: URL { get }
}
