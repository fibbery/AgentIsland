import SwiftUI

enum AgentType: String, CaseIterable, Codable {
    case claudeCode = "claude_code"
    case codex = "codex"

    var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        }
    }

    var badgeColor: Color {
        switch self {
        case .claudeCode: return Color(red: 0.85, green: 0.45, blue: 0.25) // warm orange
        case .codex: return Color(red: 0.30, green: 0.65, blue: 0.90)      // sky blue
        }
    }
}
