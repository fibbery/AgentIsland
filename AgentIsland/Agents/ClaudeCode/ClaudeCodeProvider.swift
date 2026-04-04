import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "ClaudeCodeProvider")

@MainActor
final class ClaudeCodeProvider: AgentProvider {
    let agentType = AgentType.claudeCode
    let displayName = "Claude Code"
    let badgeColor = Color(red: 0.85, green: 0.45, blue: 0.25)

    var configDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
    }

    var settingsFilePath: URL {
        configDirectory.appendingPathComponent("settings.json")
    }

    private let hookInstaller = ClaudeCodeHookInstaller()
    private(set) var usageService: UsageServiceProtocol?

    init() {
        self.usageService = ClaudeCodeUsageService()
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
            logger.warning("Unrecognized Claude Code event: \(rawEvent.event, privacy: .public)")
            return nil
        }

        return AgentEvent(
            agentType: .claudeCode,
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
        // Path pattern: ~/.claude/projects/<sanitized_cwd>/<sessionId>.jsonl
        let projectDir = cwd
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ".", with: "-")
        let path = "\(NSHomeDirectory())/.claude/projects/\(projectDir)/\(sessionId).jsonl"

        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        return path
    }

    // MARK: - Private

    /// Maps Claude Code PascalCase event names to AgentEventType camelCase raw values.
    private func mapEventName(_ event: String) -> String {
        switch event {
        case "SessionStart": return "sessionStart"
        case "SessionEnd": return "sessionEnd"
        case "UserPromptSubmit": return "userPromptSubmit"
        case "PreToolUse": return "preToolUse"
        case "PostToolUse": return "postToolUse"
        case "PermissionRequest": return "permissionRequest"
        case "PreCompact": return "preCompact"
        case "Stop": return "stop"
        case "SubagentStop": return "subagentStop"
        default: return event
        }
    }
}
