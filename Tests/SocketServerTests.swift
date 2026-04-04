import XCTest
import Foundation
@testable import AgentIslandLib

/// Thread-safe box for capturing events from the @Sendable socket callback.
private final class EventBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _event: HookEvent?

    var event: HookEvent? {
        lock.lock()
        defer { lock.unlock() }
        return _event
    }

    func set(_ event: HookEvent) {
        lock.lock()
        defer { lock.unlock() }
        _event = event
    }
}

final class SocketServerTests: XCTestCase {

    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        // Use /tmp directly to keep socket paths under the 104-char Unix limit.
        // FileManager.temporaryDirectory resolves to a long path under /var/folders/.
        let shortId = UUID().uuidString.prefix(8)
        tempDir = URL(fileURLWithPath: "/tmp/ais-\(shortId)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    // MARK: - Helpers

    private func connectToSocket(at path: String) -> Int32 {
        let clientSocket = socket(AF_UNIX, SOCK_STREAM, 0)
        guard clientSocket >= 0 else { return -1 }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        path.withCString { ptr in
            withUnsafeMutablePointer(to: &addr.sun_path) { pathPtr in
                let raw = UnsafeMutableRawPointer(pathPtr).assumingMemoryBound(to: CChar.self)
                strcpy(raw, ptr)
            }
        }

        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(clientSocket, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        if result != 0 {
            close(clientSocket)
            return -1
        }
        return clientSocket
    }

    private func sendPayload(_ payload: Data, to socketPath: String) {
        let clientSocket = connectToSocket(at: socketPath)
        guard clientSocket >= 0 else { return }
        payload.withUnsafeBytes { buffer in
            _ = write(clientSocket, buffer.baseAddress!, buffer.count)
        }
        shutdown(clientSocket, SHUT_WR)
        close(clientSocket)
    }

    // MARK: - Socket Creation & Binding

    func testServerCreatesAndBindsSocket() throws {
        let sockPath = tempDir.appendingPathComponent("test.sock").path
        let server = SocketServer(socketPath: sockPath)

        let box = EventBox()
        server.start { event in
            box.set(event)
        }

        // Give the server a moment to bind
        Thread.sleep(forTimeInterval: 0.3)

        // Verify the socket file was created
        XCTAssertTrue(FileManager.default.fileExists(atPath: sockPath),
                       "Socket file should exist after server start")

        // Connect as a client and send a test event
        let clientSocket = connectToSocket(at: sockPath)
        XCTAssertTrue(clientSocket >= 0, "Client should connect to server socket")

        let json = """
        {"agent_type":"claude_code","session_id":"test-123","cwd":"/tmp","event":"Stop","status":"done"}
        """
        let data = json.data(using: .utf8)!
        data.withUnsafeBytes { buffer in
            _ = write(clientSocket, buffer.baseAddress!, buffer.count)
        }
        shutdown(clientSocket, SHUT_WR)
        close(clientSocket)

        // Wait for processing
        Thread.sleep(forTimeInterval: 0.5)

        XCTAssertNotNil(box.event, "Server should have received and parsed the event")
        XCTAssertEqual(box.event?.sessionId, "test-123")
        XCTAssertEqual(box.event?.event, "Stop")

        server.stop()
        Thread.sleep(forTimeInterval: 0.3)
    }

    // MARK: - Duplicate Instance Detection

    func testSecondServerDetectsAlreadyActiveSocket() throws {
        let sockPath = tempDir.appendingPathComponent("dup.sock").path

        // Start first server
        let server1 = SocketServer(socketPath: sockPath)
        server1.start { _ in }
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sockPath))

        // Start second server on same path - it should detect the active listener
        // and not crash. We verify by checking the socket file is still intact.
        let server2 = SocketServer(socketPath: sockPath)
        server2.start { _ in }
        Thread.sleep(forTimeInterval: 0.3)

        // The socket should still exist and be functional
        XCTAssertTrue(FileManager.default.fileExists(atPath: sockPath))

        server1.stop()
        Thread.sleep(forTimeInterval: 0.3)
    }

    // MARK: - Payload Size Limit

    func testOversizedPayloadIsDropped() throws {
        let sockPath = tempDir.appendingPathComponent("limit.sock").path
        let server = SocketServer(socketPath: sockPath, clientReadTimeout: 2.0)

        let box = EventBox()
        server.start { event in
            box.set(event)
        }
        Thread.sleep(forTimeInterval: 0.3)

        // Send >64KB of data
        let oversizedData = Data(repeating: 0x41, count: 70_000)  // 70KB of 'A'
        sendPayload(oversizedData, to: sockPath)

        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertNil(box.event, "Oversized payload should be dropped")

        server.stop()
        Thread.sleep(forTimeInterval: 0.3)
    }

    // MARK: - JSON Decoding

    func testHookEventDecodingMinimalPayload() throws {
        let json = """
        {
            "agent_type": "claude_code",
            "session_id": "abc-123",
            "cwd": "/Users/test/project",
            "event": "SessionStart",
            "status": "running"
        }
        """
        let data = json.data(using: .utf8)!
        let event = try JSONDecoder().decode(HookEvent.self, from: data)

        XCTAssertEqual(event.agentType, "claude_code")
        XCTAssertEqual(event.sessionId, "abc-123")
        XCTAssertEqual(event.cwd, "/Users/test/project")
        XCTAssertEqual(event.event, "SessionStart")
        XCTAssertEqual(event.status, "running")
        XCTAssertNil(event.tool)
        XCTAssertNil(event.toolInput)
        XCTAssertNil(event.toolUseId)
        XCTAssertNil(event.userPrompt)
        XCTAssertNil(event.permissionMode)
        XCTAssertNil(event.interactive)
        XCTAssertNil(event.pid)
    }

    func testHookEventDecodingFullPayload() throws {
        let json = """
        {
            "agent_type": "codex",
            "session_id": "xyz-456",
            "cwd": "/tmp/work",
            "event": "PreToolUse",
            "status": "working",
            "pid": 12345,
            "tty": "/dev/ttys003",
            "tool": "Bash",
            "tool_input": {"command": "ls -la", "timeout": 5000},
            "tool_use_id": "tu-001",
            "user_prompt": "list files",
            "permission_mode": "acceptEdits",
            "interactive": true
        }
        """
        let data = json.data(using: .utf8)!
        let event = try JSONDecoder().decode(HookEvent.self, from: data)

        XCTAssertEqual(event.agentType, "codex")
        XCTAssertEqual(event.sessionId, "xyz-456")
        XCTAssertEqual(event.event, "PreToolUse")
        XCTAssertEqual(event.tool, "Bash")
        XCTAssertEqual(event.toolUseId, "tu-001")
        XCTAssertEqual(event.userPrompt, "list files")
        XCTAssertEqual(event.permissionMode, "acceptEdits")
        XCTAssertEqual(event.interactive, true)
        XCTAssertEqual(event.pid, 12345)
        XCTAssertEqual(event.tty, "/dev/ttys003")
        XCTAssertNotNil(event.toolInput)
    }

    func testHookEventDecodingInvalidJSONFails() {
        let badJSON = "not valid json at all"
        let data = badJSON.data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(HookEvent.self, from: data))
    }

    func testHookEventDecodingMissingRequiredFieldFails() {
        // Missing "event" field
        let json = """
        {
            "agent_type": "claude_code",
            "session_id": "abc",
            "cwd": "/tmp",
            "status": "running"
        }
        """
        let data = json.data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(HookEvent.self, from: data))
    }

    func testHookEventToolInputNestedTypes() throws {
        let json = """
        {
            "agent_type": "claude_code",
            "session_id": "nested-test",
            "cwd": "/tmp",
            "event": "PreToolUse",
            "status": "working",
            "tool_input": {
                "string_val": "hello",
                "int_val": 42,
                "bool_val": true,
                "double_val": 3.14,
                "array_val": [1, 2, 3],
                "nested": {"key": "value"}
            }
        }
        """
        let data = json.data(using: .utf8)!
        let event = try JSONDecoder().decode(HookEvent.self, from: data)
        XCTAssertNotNil(event.toolInput)
        XCTAssertEqual(event.toolInput?["string_val"]?.value as? String, "hello")
        XCTAssertEqual(event.toolInput?["int_val"]?.value as? Int, 42)
        XCTAssertEqual(event.toolInput?["bool_val"]?.value as? Bool, true)
    }
}
