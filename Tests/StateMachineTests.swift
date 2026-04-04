import XCTest
import Foundation
@testable import AgentIslandLib

/// Tests for AgentStateMachine state transitions.
/// Because the StateMachine delegates most state work to SessionStore.process(),
/// we test the combined behavior by verifying the session state after events.
@MainActor
final class StateMachineTests: XCTestCase {

    private var store: SessionStore!

    override func setUp() async throws {
        try await super.setUp()
        AppSettings.registerDefaults()
        store = SessionStore.shared
        // Clear sessions
        for key in store.sessions.keys {
            store.dismissSession(key)
        }
    }

    override func tearDown() async throws {
        for key in store.sessions.keys {
            store.dismissSession(key)
        }
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makeEvent(
        agentType: AgentType = .claudeCode,
        sessionId: String = "sm-session",
        cwd: String = "/tmp/project",
        eventType: AgentEventType,
        status: String = "running",
        tool: String? = nil,
        toolInput: [String: Any]? = nil,
        toolUseId: String? = nil,
        userPrompt: String? = nil,
        permissionMode: String? = nil,
        isInteractive: Bool = true,
        isDone: Bool = false
    ) -> AgentEvent {
        AgentEvent(
            agentType: agentType,
            sessionId: sessionId,
            cwd: cwd,
            eventType: eventType,
            status: status,
            tool: tool,
            toolInput: toolInput,
            toolUseId: toolUseId,
            userPrompt: userPrompt,
            permissionMode: permissionMode,
            isInteractive: isInteractive,
            isDone: isDone
        )
    }

    // MARK: - idle -> working (on UserPromptSubmit)

    func testIdleToWorkingOnUserPromptSubmit() {
        let session = store.process(makeEvent(eventType: .sessionStart, isDone: true))
        XCTAssertEqual(session.task, .idle)

        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "build the app"))
        XCTAssertEqual(session.task, .working)
    }

    // MARK: - working -> idle (on Stop)

    func testWorkingToIdleOnStop() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "do work"))
        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .working)

        _ = store.process(makeEvent(eventType: .stop, isDone: true))
        XCTAssertEqual(session.task, .idle)
    }

    // MARK: - working -> waiting (on PermissionRequest)

    func testWorkingToWaitingOnPermissionRequest() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "do work"))
        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .working)

        _ = store.process(makeEvent(
            eventType: .permissionRequest,
            tool: "Bash",
            toolInput: ["command": "npm install"]
        ))
        XCTAssertEqual(session.task, .waiting)
    }

    // MARK: - working -> compacting (on PreCompact)

    func testWorkingToCompactingOnPreCompact() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "do work"))
        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .working)

        _ = store.process(makeEvent(eventType: .preCompact))
        XCTAssertEqual(session.task, .compacting)
    }

    // MARK: - Claude Code Event Handling

    func testClaudeCodeEventFlow() {
        // SessionStart
        let session = store.process(makeEvent(
            agentType: .claudeCode,
            sessionId: "claude-flow",
            eventType: .sessionStart
        ))
        XCTAssertEqual(session.agentType, .claudeCode)
        XCTAssertTrue(session.isProcessing)

        // UserPromptSubmit
        _ = store.process(makeEvent(
            agentType: .claudeCode,
            sessionId: "claude-flow",
            eventType: .userPromptSubmit,
            userPrompt: "hello"
        ))
        XCTAssertEqual(session.task, .working)
        XCTAssertEqual(session.lastUserPrompt, "hello")

        // PreToolUse
        _ = store.process(makeEvent(
            agentType: .claudeCode,
            sessionId: "claude-flow",
            eventType: .preToolUse,
            tool: "Read",
            toolInput: ["file_path": "/tmp/test.txt"],
            toolUseId: "tu-1"
        ))
        XCTAssertEqual(session.task, .working)
        XCTAssertFalse(session.recentEvents.isEmpty)

        // PostToolUse
        _ = store.process(makeEvent(
            agentType: .claudeCode,
            sessionId: "claude-flow",
            eventType: .postToolUse,
            status: "success",
            tool: "Read",
            toolUseId: "tu-1"
        ))
        XCTAssertEqual(session.task, .working)

        // Stop
        _ = store.process(makeEvent(
            agentType: .claudeCode,
            sessionId: "claude-flow",
            eventType: .stop,
            isDone: true
        ))
        XCTAssertEqual(session.task, .idle)
    }

    // MARK: - Codex Event Handling

    func testCodexEventFlow() {
        let session = store.process(makeEvent(
            agentType: .codex,
            sessionId: "codex-flow",
            eventType: .sessionStart
        ))
        XCTAssertEqual(session.agentType, .codex)

        _ = store.process(makeEvent(
            agentType: .codex,
            sessionId: "codex-flow",
            eventType: .userPromptSubmit,
            userPrompt: "refactor code"
        ))
        XCTAssertEqual(session.task, .working)

        _ = store.process(makeEvent(
            agentType: .codex,
            sessionId: "codex-flow",
            eventType: .stop,
            isDone: true
        ))
        XCTAssertEqual(session.task, .idle)
    }

    // MARK: - isDone Flag Behavior

    func testIsDoneForcesIdleForNonEndEvents() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "work"))
        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .working)

        // A preToolUse with isDone=true should eventually idle the session
        _ = store.process(makeEvent(
            eventType: .preToolUse,
            tool: "AskUserQuestion",
            toolInput: ["questions": [["question": "Are you sure?"]]],
            isDone: true
        ))
        // isDone causes the final guard to set idle
        XCTAssertEqual(session.task, .idle)
    }

    // MARK: - SessionEnd Clears Processing

    func testSessionEndClearsProcessing() {
        _ = store.process(makeEvent(eventType: .sessionStart))
        let session = store.sessions.values.first!

        _ = store.process(makeEvent(eventType: .sessionEnd, isDone: true))
        XCTAssertFalse(session.isProcessing)
    }

    // MARK: - AskUserQuestion Sets Waiting

    func testAskUserQuestionSetsWaiting() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "work"))

        let questions: [[String: Any]] = [
            ["question": "Which file?", "options": [["label": "A"], ["label": "B"]]]
        ]
        _ = store.process(makeEvent(
            eventType: .preToolUse,
            tool: "AskUserQuestion",
            toolInput: ["questions": questions]
        ))

        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .waiting)
    }

    // MARK: - PostToolUse Clears Questions and Sets Working

    func testPostToolUseClearsQuestionsAndSetsWorking() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "work"))
        _ = store.process(makeEvent(
            eventType: .permissionRequest,
            tool: "Bash"
        ))

        let session = store.sessions.values.first!
        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty)

        _ = store.process(makeEvent(
            eventType: .postToolUse,
            status: "success",
            tool: "Bash",
            toolUseId: "tu-1"
        ))
        XCTAssertEqual(session.task, .working)
        XCTAssertTrue(session.pendingQuestions.isEmpty)
    }

    // MARK: - SubagentStop

    func testSubagentStopSetsIdle() {
        _ = store.process(makeEvent(eventType: .userPromptSubmit, userPrompt: "work"))

        let session = store.process(makeEvent(eventType: .subagentStop, isDone: true))
        XCTAssertEqual(session.task, .idle)
    }
}
