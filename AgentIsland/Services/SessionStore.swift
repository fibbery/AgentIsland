import Foundation
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "SessionStore")

@MainActor
@Observable
final class SessionStore {
    static let shared = SessionStore()

    private(set) var sessions: [String: SessionData] = [:]
    private(set) var selectedSessionId: String?
    private var nextSessionNumberByProject: [String: Int] = [:]
    private var autoDismissTimers: [String: Task<Void, Never>] = [:]

    private static let maxSessions = 20
    private static let autoDismissDelay: Duration = .seconds(30)

    private init() {}

    // MARK: - Computed Properties

    var sortedSessions: [SessionData] {
        sessions.values.sorted { lhs, rhs in
            if lhs.isProcessing != rhs.isProcessing {
                return lhs.isProcessing
            }
            return lhs.lastActivity > rhs.lastActivity
        }
    }

    var activeSessionCount: Int {
        sessions.count
    }

    var selectedSession: SessionData? {
        guard let id = selectedSessionId else { return nil }
        return sessions[id]
    }

    var effectiveSession: SessionData? {
        if let selected = selectedSession {
            return selected
        }
        if sessions.count == 1 {
            return sessions.values.first
        }
        return sortedSessions.first
    }

    // MARK: - Session Selection

    func selectSession(_ sessionId: String?) {
        if let id = sessionId {
            guard sessions[id] != nil else { return }
        }
        selectedSessionId = sessionId
        logger.info("Selected session: \(sessionId ?? "nil", privacy: .public)")
    }

    // MARK: - Event Processing

    func process(_ event: AgentEvent) -> SessionData {
        let sessionKey = "\(event.agentType.rawValue)_\(event.sessionId)"
        let session = getOrCreateSession(
            sessionKey: sessionKey,
            agentType: event.agentType,
            cwd: event.cwd,
            isInteractive: event.isInteractive
        )
        let isProcessing = !event.isDone
        session.updateProcessingState(isProcessing: isProcessing)

        if let mode = event.permissionMode {
            session.updatePermissionMode(mode)
        }

        // Cancel any pending auto-dismiss timer when we get activity
        autoDismissTimers[sessionKey]?.cancel()
        autoDismissTimers.removeValue(forKey: sessionKey)

        switch event.eventType {
        case .userPromptSubmit:
            if let prompt = event.userPrompt {
                session.recordUserPrompt(prompt)
            }
            session.clearAssistantMessages()
            session.clearPendingQuestions()
            if Self.isLocalSlashCommand(event.userPrompt) {
                session.updateTask(.idle)
            } else {
                session.updateTask(.working)
            }

        case .preCompact:
            session.updateTask(.compacting)

        case .sessionStart:
            if isProcessing {
                session.updateTask(.working)
            }

        case .preToolUse:
            session.recordPreToolUse(tool: event.tool, toolInput: event.toolInput, toolUseId: event.toolUseId)
            if event.tool == "AskUserQuestion" {
                session.updateTask(.waiting)
                session.setPendingQuestions(Self.parseQuestions(from: event.toolInput))
            } else {
                session.clearPendingQuestions()
                session.updateTask(.working)
            }

        case .permissionRequest:
            let question = Self.buildPermissionQuestion(tool: event.tool, toolInput: event.toolInput)
            session.updateTask(.waiting)
            session.setPendingQuestions([question])

        case .postToolUse:
            let success = event.status != "error"
            session.recordPostToolUse(tool: event.tool, toolUseId: event.toolUseId, success: success)
            session.clearPendingQuestions()
            session.updateTask(.working)

        case .stop, .subagentStop:
            session.clearPendingQuestions()
            session.updateTask(.idle)

        case .sessionEnd:
            session.endSession()
            scheduleAutoDismiss(sessionKey: sessionKey)
        }

        // If waiting_for_input but not explicitly idle yet
        if event.isDone && session.task != .idle && event.eventType != .sessionEnd {
            session.updateTask(.idle)
        }

        return session
    }

    // MARK: - Assistant Messages

    func recordAssistantMessages(_ messages: [AssistantMessage], for sessionKey: String) {
        guard let session = sessions[sessionKey] else { return }
        session.recordAssistantMessages(messages)
    }

    // MARK: - Session Management

    func dismissSession(_ sessionId: String) {
        sessions[sessionId]?.endSession()
        removeSession(sessionId)
    }

    // MARK: - Slash Command Detection

    private static let localSlashCommands: Set<String> = [
        "/clear", "/help", "/cost", "/status",
        "/vim", "/fast", "/model", "/login", "/logout",
    ]

    static func isLocalSlashCommand(_ prompt: String?) -> Bool {
        guard let prompt, prompt.hasPrefix("/") else { return false }
        let command = String(prompt.prefix(while: { !$0.isWhitespace }))
        return localSlashCommands.contains(command)
    }

    // MARK: - Private Helpers

    private func getOrCreateSession(
        sessionKey: String,
        agentType: AgentType,
        cwd: String,
        isInteractive: Bool
    ) -> SessionData {
        if let existing = sessions[sessionKey] {
            return existing
        }

        let projectName = (cwd as NSString).lastPathComponent
        let sessionNumber = nextSessionNumberByProject[projectName, default: 0] + 1
        nextSessionNumberByProject[projectName] = sessionNumber
        let existingXPositions = sessions.values.map(\.spriteXPosition)
        let session = SessionData(
            sessionId: sessionKey,
            agentType: agentType,
            cwd: cwd,
            sessionNumber: sessionNumber,
            isInteractive: isInteractive,
            existingXPositions: existingXPositions
        )
        sessions[sessionKey] = session
        logger.info("Created session #\(sessionNumber): \(sessionKey, privacy: .public) [\(agentType.rawValue, privacy: .public)] at \(cwd, privacy: .public)")

        if activeSessionCount == 1 {
            selectedSessionId = sessionKey
        } else {
            selectedSessionId = nil
        }

        // Enforce max sessions limit
        cleanupOldSessions()

        return session
    }

    private func removeSession(_ sessionId: String) {
        sessions.removeValue(forKey: sessionId)
        autoDismissTimers[sessionId]?.cancel()
        autoDismissTimers.removeValue(forKey: sessionId)
        logger.info("Removed session: \(sessionId, privacy: .public)")

        if selectedSessionId == sessionId {
            selectedSessionId = nil
        }

        if activeSessionCount == 1 {
            selectedSessionId = sessions.keys.first
        }
    }

    private func scheduleAutoDismiss(sessionKey: String) {
        autoDismissTimers[sessionKey]?.cancel()
        autoDismissTimers[sessionKey] = Task {
            try? await Task.sleep(for: Self.autoDismissDelay)
            guard !Task.isCancelled else { return }
            logger.info("Auto-dismissing ended session: \(sessionKey, privacy: .public)")
            removeSession(sessionKey)
        }
    }

    private func cleanupOldSessions() {
        guard sessions.count > Self.maxSessions else { return }

        // Remove oldest inactive sessions first
        let sortedByAge = sessions.values
            .filter { !$0.isProcessing }
            .sorted { $0.lastActivity < $1.lastActivity }

        let toRemove = sessions.count - Self.maxSessions
        for session in sortedByAge.prefix(toRemove) {
            logger.info("Cleaning up old session: \(session.id, privacy: .public)")
            session.endSession()
            removeSession(session.id)
        }
    }

    // MARK: - Question Parsing

    private static func parseQuestions(from toolInput: [String: Any]?) -> [PendingQuestion] {
        guard let input = toolInput,
              let questions = input["questions"] as? [[String: Any]] else { return [] }

        return questions.compactMap { q in
            guard let questionText = q["question"] as? String else { return nil }
            let header = q["header"] as? String
            let rawOptions = q["options"] as? [[String: Any]] ?? []
            let options = rawOptions.compactMap { opt -> (label: String, description: String?)? in
                guard let label = opt["label"] as? String else { return nil }
                return (label: label, description: opt["description"] as? String)
            }
            return PendingQuestion(question: questionText, header: header, options: options)
        }
    }

    private static func buildPermissionQuestion(tool: String?, toolInput: [String: Any]?) -> PendingQuestion {
        let toolName = tool ?? "Tool"
        let description = SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
        return PendingQuestion(
            question: description ?? "\(toolName) wants to proceed",
            header: "Permission Request",
            options: [
                (label: "Yes", description: nil),
                (label: "Yes, and don't ask again", description: nil),
                (label: "No", description: nil),
            ]
        )
    }
}
