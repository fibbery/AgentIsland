import Foundation

enum AgentEventType: String {
    case sessionStart
    case sessionEnd
    case userPromptSubmit
    case preToolUse
    case postToolUse
    case permissionRequest
    case preCompact
    case stop
    case subagentStop
}

struct AgentEvent {
    let agentType: AgentType
    let sessionId: String
    let cwd: String
    let eventType: AgentEventType
    let status: String
    let tool: String?
    let toolInput: [String: Any]?
    let toolUseId: String?
    let userPrompt: String?
    let permissionMode: String?
    let isInteractive: Bool
    let isDone: Bool
}
