import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "CodexProvider")

@MainActor
final class CodexProvider: AgentProvider {
    let agentType = AgentType.codex
    let displayName = "Codex"
    let badgeColor = Color.green

    var configDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    var settingsFilePath: URL {
        let dir = configDirectory
        let jsonPath = dir.appendingPathComponent("settings.json")
        if FileManager.default.fileExists(atPath: jsonPath.path) {
            return jsonPath
        }
        let tomlPath = dir.appendingPathComponent("config.toml")
        if FileManager.default.fileExists(atPath: tomlPath.path) {
            return tomlPath
        }
        // Default to settings.json when neither exists
        return jsonPath
    }

    private let hookInstaller = CodexHookInstaller()
    private(set) var usageService: UsageServiceProtocol?

    init() {
        self.usageService = CodexUsageService()
    }

    var isHookInstalled: Bool {
        hookInstaller.isInstalled()
    }

    func installHook() throws {
        try hookInstaller.install()
    }

    func uninstallHook() {
        hookInstaller.uninstall()
    }

    func parseEvent(_ rawEvent: HookEvent) -> AgentEvent? {
        guard let eventType = AgentEventType(rawValue: mapEventName(rawEvent.event)) else {
            logger.warning("Unrecognized Codex event: \(rawEvent.event, privacy: .public)")
            return nil
        }

        return AgentEvent(
            agentType: .codex,
            sessionId: rawEvent.sessionId,
            cwd: rawEvent.cwd,
            eventType: eventType,
            status: rawEvent.status,
            tool: rawEvent.tool,
            toolInput: rawEvent.toolInput?.mapValues { $0.value },
            toolUseId: rawEvent.toolUseId,
            userPrompt: rawEvent.userPrompt,
            permissionMode: rawEvent.permissionMode,
            isInteractive: rawEvent.interactive ?? true,
            isDone: rawEvent.status == "waiting_for_input"
        )
    }

    func sessionFilePath(sessionId: String, cwd: String) -> String? {
        // Path pattern: ~/.codex/projects/<sanitized_cwd>/conversations/<sessionId>.jsonl
        let projectDir = cwd
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ".", with: "-")
        let path = "\(NSHomeDirectory())/.codex/projects/\(projectDir)/conversations/\(sessionId).jsonl"

        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        return path
    }

    // MARK: - Private

    /// Maps Codex PascalCase event names to AgentEventType camelCase raw values.
    private func mapEventName(_ event: String) -> String {
        switch event {
        case "SessionStart": return "sessionStart"
        case "UserPromptSubmit": return "userPromptSubmit"
        case "PreToolUse": return "preToolUse"
        case "PostToolUse": return "postToolUse"
        case "Stop": return "stop"
        default: return event
        }
    }
}
