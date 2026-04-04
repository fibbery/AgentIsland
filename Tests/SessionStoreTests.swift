import XCTest
import Foundation
@testable import AgentIslandLib

@MainActor
final class SessionStoreTests: XCTestCase {

    private var store: SessionStore!

    override func setUp() async throws {
        try await super.setUp()
        AppSettings.registerDefaults()
        store = SessionStore.shared
        // Clear any leftover sessions from previous tests
        for key in store.sessions.keys {
            store.dismissSession(key)
        }
    }

    override func tearDown() async throws {
        // Clean up
        for key in store.sessions.keys {
            store.dismissSession(key)
        }
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makeEvent(
        agentType: AgentType = .claudeCode,
        sessionId: String = "test-session",
        cwd: String = "/tmp/project",
        eventType: AgentEventType = .sessionStart,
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

    // MARK: - Session Creation

    func testSessionCreatedOnSessionStart() {
        let event = makeEvent(sessionId: "create-test", eventType: .sessionStart)
        let session = store.process(event)

        XCTAssertEqual(session.agentType, .claudeCode)
        XCTAssertEqual(session.cwd, "/tmp/project")
        XCTAssertEqual(store.activeSessionCount, 1)
    }

    func testSessionCreatedOnAnyEvent() {
        // Sessions are created on-demand for any event, not just SessionStart
        let event = makeEvent(sessionId: "prompt-create", eventType: .userPromptSubmit, userPrompt: "hello")
        let session = store.process(event)

        XCTAssertEqual(session.id, "claude_code_prompt-create")
        XCTAssertEqual(store.activeSessionCount, 1)
    }

    func testSameSessionReturnedForSameKey() {
        let event1 = makeEvent(sessionId: "dedup-test", eventType: .sessionStart)
        let session1 = store.process(event1)

        let event2 = makeEvent(sessionId: "dedup-test", eventType: .userPromptSubmit, userPrompt: "test")
        let session2 = store.process(event2)

        XCTAssertTrue(session1 === session2, "Same session key should return the same object")
        XCTAssertEqual(store.activeSessionCount, 1)
    }

    // MARK: - Multi-Agent Session Isolation

    func testMultiAgentSessionIsolation() {
        let claudeEvent = makeEvent(agentType: .claudeCode, sessionId: "shared-id", eventType: .sessionStart)
        let codexEvent = makeEvent(agentType: .codex, sessionId: "shared-id", eventType: .sessionStart)

        let claudeSession = store.process(claudeEvent)
        let codexSession = store.process(codexEvent)

        // Different agent types with same sessionId should create separate sessions
        XCTAssertNotEqual(claudeSession.id, codexSession.id)
        XCTAssertEqual(claudeSession.id, "claude_code_shared-id")
        XCTAssertEqual(codexSession.id, "codex_shared-id")
        XCTAssertEqual(claudeSession.agentType, .claudeCode)
        XCTAssertEqual(codexSession.agentType, .codex)
        XCTAssertEqual(store.activeSessionCount, 2)
    }

    // MARK: - Session Dismissal

    func testSessionDismissal() {
        let event = makeEvent(sessionId: "dismiss-test", eventType: .sessionStart)
        _ = store.process(event)
        XCTAssertEqual(store.activeSessionCount, 1)

        store.dismissSession("claude_code_dismiss-test")
        XCTAssertEqual(store.activeSessionCount, 0)
    }

    func testDismissNonexistentSessionIsNoOp() {
        store.dismissSession("nonexistent-session")
        XCTAssertEqual(store.activeSessionCount, 0)
    }

    // MARK: - Max Sessions Cleanup

    func testMaxSessionsCleanup() {
        // Create 21 sessions (max is 20)
        for i in 0..<21 {
            let event = makeEvent(
                sessionId: "session-\(i)",
                cwd: "/tmp/project\(i)",
                eventType: .sessionStart
            )
            _ = store.process(event)
        }

        // Should be capped at 20
        XCTAssertLessThanOrEqual(store.activeSessionCount, 20,
                                 "Session count should not exceed 20")
    }

    // MARK: - Active Session Count

    func testActiveSessionCount() {
        XCTAssertEqual(store.activeSessionCount, 0)

        _ = store.process(makeEvent(sessionId: "s1", eventType: .sessionStart))
        XCTAssertEqual(store.activeSessionCount, 1)

        _ = store.process(makeEvent(sessionId: "s2", eventType: .sessionStart))
        XCTAssertEqual(store.activeSessionCount, 2)

        _ = store.process(makeEvent(sessionId: "s3", eventType: .sessionStart))
        XCTAssertEqual(store.activeSessionCount, 3)
    }

    // MARK: - State Transitions via Process

    func testUserPromptSubmitSetsWorking() {
        let event = makeEvent(
            sessionId: "state-test",
            eventType: .userPromptSubmit,
            userPrompt: "do something"
        )
        let session = store.process(event)
        XCTAssertEqual(session.task, .working)
    }

    func testStopSetsIdle() {
        // First set to working
        _ = store.process(makeEvent(sessionId: "stop-test", eventType: .userPromptSubmit, userPrompt: "work"))

        // Then stop
        let event = makeEvent(sessionId: "stop-test", eventType: .stop, isDone: true)
        let session = store.process(event)
        XCTAssertEqual(session.task, .idle)
    }

    func testPermissionRequestSetsWaiting() {
        _ = store.process(makeEvent(sessionId: "perm-test", eventType: .userPromptSubmit, userPrompt: "work"))

        let event = makeEvent(
            sessionId: "perm-test",
            eventType: .permissionRequest,
            tool: "Bash",
            toolInput: ["command": "rm -rf /"]
        )
        let session = store.process(event)
        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty, "Should have pending questions")
    }

    func testPreCompactSetsCompacting() {
        _ = store.process(makeEvent(sessionId: "compact-test", eventType: .userPromptSubmit, userPrompt: "work"))

        let event = makeEvent(sessionId: "compact-test", eventType: .preCompact)
        let session = store.process(event)
        XCTAssertEqual(session.task, .compacting)
    }

    func testSessionEndEndsSession() {
        _ = store.process(makeEvent(sessionId: "end-test", eventType: .sessionStart))

        let event = makeEvent(sessionId: "end-test", eventType: .sessionEnd, isDone: true)
        let session = store.process(event)
        XCTAssertFalse(session.isProcessing, "Session should not be processing after end")
    }

    // MARK: - Session Selection

    func testFirstSessionAutoSelected() {
        _ = store.process(makeEvent(sessionId: "first", eventType: .sessionStart))
        XCTAssertEqual(store.selectedSessionId, "claude_code_first")
    }

    func testSecondSessionClearsSelection() {
        _ = store.process(makeEvent(sessionId: "first", eventType: .sessionStart))
        _ = store.process(makeEvent(sessionId: "second", eventType: .sessionStart))
        XCTAssertNil(store.selectedSessionId, "Multiple sessions should clear selection")
    }

    // MARK: - Effective Session

    func testEffectiveSessionWithSingleSession() {
        _ = store.process(makeEvent(sessionId: "only", eventType: .sessionStart))
        XCTAssertNotNil(store.effectiveSession)
        XCTAssertEqual(store.effectiveSession?.id, "claude_code_only")
    }

    // MARK: - Slash Command Detection

    func testLocalSlashCommandDetection() {
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/clear"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/help"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/cost"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/status"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/vim"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/fast"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/model"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/login"))
        XCTAssertTrue(SessionStore.isLocalSlashCommand("/logout"))
    }

    func testNonSlashCommandsAreNotLocal() {
        XCTAssertFalse(SessionStore.isLocalSlashCommand("hello world"))
        XCTAssertFalse(SessionStore.isLocalSlashCommand(nil))
        XCTAssertFalse(SessionStore.isLocalSlashCommand("/unknown-command"))
        XCTAssertFalse(SessionStore.isLocalSlashCommand("/run tests"))
    }

    func testSlashCommandSetsIdle() {
        let event = makeEvent(
            sessionId: "slash-test",
            eventType: .userPromptSubmit,
            userPrompt: "/clear"
        )
        let session = store.process(event)
        XCTAssertEqual(session.task, .idle, "Local slash commands should set task to idle")
    }

    // MARK: - User Prompt Recording

    func testUserPromptRecorded() {
        let event = makeEvent(
            sessionId: "prompt-rec",
            eventType: .userPromptSubmit,
            userPrompt: "fix the bug"
        )
        let session = store.process(event)
        XCTAssertEqual(session.lastUserPrompt, "fix the bug")
    }

    // MARK: - Permission Mode

    func testPermissionModeUpdated() {
        let event = makeEvent(
            sessionId: "perm-mode",
            eventType: .sessionStart,
            permissionMode: "plan"
        )
        let session = store.process(event)
        XCTAssertEqual(session.permissionMode, "plan")
    }
}
