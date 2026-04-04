import Foundation
import os.log

@MainActor
@Observable
final class AgentRegistry {
    static let shared = AgentRegistry()

    private(set) var providers: [AgentType: AgentProvider] = [:]

    private init() {
        // Register built-in providers
        // (will be added in Tasks 6 and 7)
    }

    func register(_ provider: AgentProvider) {
        providers[provider.agentType] = provider
    }

    func provider(for type: AgentType) -> AgentProvider? {
        providers[type]
    }

    func allProviders() -> [AgentProvider] {
        Array(providers.values)
    }

    func enabledProviders() -> [AgentProvider] {
        let enabled = Set(AppSettings.enabledAgents)
        return providers.values.filter { enabled.contains($0.agentType.rawValue) }
    }

    func route(_ event: HookEvent) -> AgentEvent? {
        guard let type = AgentType(rawValue: event.agentType),
              let provider = providers[type] else {
            return nil
        }
        return provider.parseEvent(event)
    }

    func installAllHooks() {
        for provider in enabledProviders() {
            if !provider.isHookInstalled {
                try? provider.installHook()
            }
        }
    }

    func uninstallAllHooks() {
        for provider in allProviders() {
            provider.uninstallHook()
        }
    }
}
