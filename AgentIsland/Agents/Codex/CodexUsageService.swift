import Foundation

@MainActor
@Observable
final class CodexUsageService: UsageServiceProtocol {
    var currentUsage: UsageData? { nil }  // No API usage tracking in v1
    var isLoading: Bool { false }
    var isConnected: Bool { true }
    var error: String? { nil }
    var statusMessage: String? { nil }
    var isUsageStale: Bool { false }
    var recoveryAction: String? { nil }

    func startPolling(afterSystemWake: Bool) { }
    func connectAndStartPolling() { }
    func retryNow() { }
}
