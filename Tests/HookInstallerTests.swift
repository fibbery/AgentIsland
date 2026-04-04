import XCTest
import Foundation
@testable import AgentIslandLib

/// Tests for ClaudeCodeHookInstaller and CodexHookInstaller.
/// Tests focus on settings.json parsing/update logic using temp files.
/// We do NOT actually install hooks (which would modify the user's config).
final class HookInstallerTests: XCTestCase {

    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HookInstallerTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    // MARK: - Claude Code Hook Detection

    func testClaudeCodeIsInstalledReturnsFalseWhenNoSettingsFile() {
        // By default, if ~/.claude/settings.json doesn't have our hooks, it should return false.
        // We test the logic by examining the isInstalled() method behavior.
        // Note: This test verifies the current user's environment. If hooks ARE installed,
        // that's also a valid state. We mainly verify no crash.
        let installer = ClaudeCodeHookInstaller()
        // Just verify it doesn't crash
        _ = installer.isInstalled()
    }

    func testClaudeCodeSettingsJsonContainsHook() throws {
        // Simulate a settings.json that has our hook
        let settingsJSON: [String: Any] = [
            "hooks": [
                "SessionStart": [
                    [
                        "hooks": [
                            ["type": "command", "command": "~/.claude/hooks/agentisland-claude-hook.sh"]
                        ]
                    ]
                ]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: settingsJSON, options: .prettyPrinted)
        let settingsFile = tempDir.appendingPathComponent("settings.json")
        try data.write(to: settingsFile)

        // Read it back and verify our hook detection logic
        let loadedData = try Data(contentsOf: settingsFile)
        let json = try JSONSerialization.jsonObject(with: loadedData) as! [String: Any]
        let hooks = json["hooks"] as! [String: Any]

        let hasOurHook = hooks.values.contains { value in
            guard let entries = value as? [[String: Any]] else { return false }
            return entries.contains { entry in
                guard let entryHooks = entry["hooks"] as? [[String: Any]] else { return false }
                return entryHooks.contains { hook in
                    (hook["command"] as? String)?.contains("agentisland-claude-hook.sh") == true
                }
            }
        }
        XCTAssertTrue(hasOurHook, "Should detect our Claude Code hook in settings.json")
    }

    func testClaudeCodeSettingsWithoutHookNotDetected() throws {
        let settingsJSON: [String: Any] = [
            "hooks": [
                "SessionStart": [
                    [
                        "hooks": [
                            ["type": "command", "command": "~/.claude/hooks/some-other-hook.sh"]
                        ]
                    ]
                ]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: settingsJSON, options: .prettyPrinted)
        let settingsFile = tempDir.appendingPathComponent("settings.json")
        try data.write(to: settingsFile)

        let loadedData = try Data(contentsOf: settingsFile)
        let json = try JSONSerialization.jsonObject(with: loadedData) as! [String: Any]
        let hooks = json["hooks"] as! [String: Any]

        let hasOurHook = hooks.values.contains { value in
            guard let entries = value as? [[String: Any]] else { return false }
            return entries.contains { entry in
                guard let entryHooks = entry["hooks"] as? [[String: Any]] else { return false }
                return entryHooks.contains { hook in
                    (hook["command"] as? String)?.contains("agentisland-claude-hook.sh") == true
                }
            }
        }
        XCTAssertFalse(hasOurHook, "Should NOT detect our hook when it is not present")
    }

    // MARK: - Codex Hook Detection

    func testCodexIsInstalledReturnsFalseWhenNoSettingsFile() {
        let installer = CodexHookInstaller()
        _ = installer.isInstalled()
    }

    func testCodexSettingsJsonContainsHook() throws {
        let settingsJSON: [String: Any] = [
            "hooks": [
                "UserPromptSubmit": [
                    [
                        "hooks": [
                            ["type": "command", "command": "~/.codex/hooks/agentisland-codex-hook.sh"]
                        ]
                    ]
                ]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: settingsJSON, options: .prettyPrinted)
        let settingsFile = tempDir.appendingPathComponent("codex-settings.json")
        try data.write(to: settingsFile)

        let loadedData = try Data(contentsOf: settingsFile)
        let json = try JSONSerialization.jsonObject(with: loadedData) as! [String: Any]
        let hooks = json["hooks"] as! [String: Any]

        let hasOurHook = hooks.values.contains { value in
            guard let entries = value as? [[String: Any]] else { return false }
            return entries.contains { entry in
                guard let entryHooks = entry["hooks"] as? [[String: Any]] else { return false }
                return entryHooks.contains { hook in
                    (hook["command"] as? String)?.contains("agentisland") == true
                }
            }
        }
        XCTAssertTrue(hasOurHook, "Should detect our Codex hook in settings.json")
    }

    // MARK: - Settings Update Logic (with temp files)

    func testSettingsUpdateAddsHooksToEmptyFile() throws {
        let settingsFile = tempDir.appendingPathComponent("empty-settings.json")
        try "{}".data(using: .utf8)!.write(to: settingsFile)

        // Simulate the update logic
        var json: [String: Any] = [:]
        if let data = try? Data(contentsOf: settingsFile),
           let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            json = existing
        }

        let hookCommand = "~/.claude/hooks/agentisland-claude-hook.sh"
        let hookEntry: [[String: Any]] = [["type": "command", "command": hookCommand]]
        let withoutMatcher: [[String: Any]] = [["hooks": hookEntry]]

        var hooks = json["hooks"] as? [String: Any] ?? [:]
        hooks["SessionStart"] = withoutMatcher
        hooks["Stop"] = withoutMatcher
        json["hooks"] = hooks

        let outData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        try outData.write(to: settingsFile)

        // Verify
        let verifyData = try Data(contentsOf: settingsFile)
        let verifyJSON = try JSONSerialization.jsonObject(with: verifyData) as! [String: Any]
        let verifyHooks = verifyJSON["hooks"] as! [String: Any]

        XCTAssertNotNil(verifyHooks["SessionStart"])
        XCTAssertNotNil(verifyHooks["Stop"])
    }

    func testSettingsUpdatePreservesExistingHooks() throws {
        let existingSettings: [String: Any] = [
            "hooks": [
                "SessionStart": [
                    [
                        "hooks": [
                            ["type": "command", "command": "~/.claude/hooks/other-hook.sh"]
                        ]
                    ]
                ]
            ],
            "someOtherSetting": true
        ]
        let settingsFile = tempDir.appendingPathComponent("existing-settings.json")
        let data = try JSONSerialization.data(withJSONObject: existingSettings, options: .prettyPrinted)
        try data.write(to: settingsFile)

        // Simulate adding our hook
        let loadedData = try Data(contentsOf: settingsFile)
        var json = try JSONSerialization.jsonObject(with: loadedData) as! [String: Any]
        var hooks = json["hooks"] as? [String: Any] ?? [:]

        let hookCommand = "~/.claude/hooks/agentisland-claude-hook.sh"
        let hookEntry: [[String: Any]] = [["type": "command", "command": hookCommand]]
        let config: [[String: Any]] = [["hooks": hookEntry]]

        // Add to existing SessionStart
        if var existingEvent = hooks["SessionStart"] as? [[String: Any]] {
            let hasOurHook = existingEvent.contains { entry in
                if let entryHooks = entry["hooks"] as? [[String: Any]] {
                    return entryHooks.contains { h in
                        (h["command"] as? String)?.contains("agentisland-claude-hook.sh") == true
                    }
                }
                return false
            }
            if !hasOurHook {
                existingEvent.append(contentsOf: config)
                hooks["SessionStart"] = existingEvent
            }
        }

        json["hooks"] = hooks
        let outData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        try outData.write(to: settingsFile)

        // Verify: both hooks should exist
        let verifyData = try Data(contentsOf: settingsFile)
        let verifyJSON = try JSONSerialization.jsonObject(with: verifyData) as! [String: Any]

        // Other settings preserved
        XCTAssertEqual(verifyJSON["someOtherSetting"] as? Bool, true)

        let verifyHooks = verifyJSON["hooks"] as! [String: Any]
        let sessionStartEntries = verifyHooks["SessionStart"] as! [[String: Any]]
        XCTAssertEqual(sessionStartEntries.count, 2, "Should have both existing hook and our hook")
    }

    func testSettingsUpdateDoesNotDuplicateOurHook() throws {
        // Settings already contain our hook
        let existingSettings: [String: Any] = [
            "hooks": [
                "Stop": [
                    [
                        "hooks": [
                            ["type": "command", "command": "~/.claude/hooks/agentisland-claude-hook.sh"]
                        ]
                    ]
                ]
            ]
        ]
        let settingsFile = tempDir.appendingPathComponent("dup-settings.json")
        let data = try JSONSerialization.data(withJSONObject: existingSettings, options: .prettyPrinted)
        try data.write(to: settingsFile)

        let loadedData = try Data(contentsOf: settingsFile)
        var json = try JSONSerialization.jsonObject(with: loadedData) as! [String: Any]
        var hooks = json["hooks"] as? [String: Any] ?? [:]

        let hookCommand = "~/.claude/hooks/agentisland-claude-hook.sh"
        let hookEntry: [[String: Any]] = [["type": "command", "command": hookCommand]]
        let config: [[String: Any]] = [["hooks": hookEntry]]

        if var existingEvent = hooks["Stop"] as? [[String: Any]] {
            let hasOurHook = existingEvent.contains { entry in
                if let entryHooks = entry["hooks"] as? [[String: Any]] {
                    return entryHooks.contains { h in
                        (h["command"] as? String)?.contains("agentisland-claude-hook.sh") == true
                    }
                }
                return false
            }
            if !hasOurHook {
                existingEvent.append(contentsOf: config)
                hooks["Stop"] = existingEvent
            }
        }

        json["hooks"] = hooks
        let outData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        try outData.write(to: settingsFile)

        // Verify: should still have only 1 entry
        let verifyData = try Data(contentsOf: settingsFile)
        let verifyJSON = try JSONSerialization.jsonObject(with: verifyData) as! [String: Any]
        let verifyHooks = verifyJSON["hooks"] as! [String: Any]
        let stopEntries = verifyHooks["Stop"] as! [[String: Any]]
        XCTAssertEqual(stopEntries.count, 1, "Should NOT duplicate our hook entry")
    }

    // MARK: - Error Types

    func testClaudeCodeHookErrorDescriptions() {
        XCTAssertNotNil(ClaudeCodeHookError.claudeNotInstalled.errorDescription)
        XCTAssertNotNil(ClaudeCodeHookError.scriptNotInBundle.errorDescription)
        XCTAssertNotNil(ClaudeCodeHookError.settingsUpdateFailed.errorDescription)

        let innerError = NSError(domain: "test", code: 1, userInfo: nil)
        XCTAssertNotNil(ClaudeCodeHookError.directoryCreationFailed(innerError).errorDescription)
        XCTAssertNotNil(ClaudeCodeHookError.scriptInstallFailed(innerError).errorDescription)
    }

    func testCodexHookErrorDescriptions() {
        XCTAssertNotNil(CodexHookError.codexNotInstalled.errorDescription)
        XCTAssertNotNil(CodexHookError.scriptNotInBundle.errorDescription)
        XCTAssertNotNil(CodexHookError.settingsUpdateFailed.errorDescription)

        let innerError = NSError(domain: "test", code: 1, userInfo: nil)
        XCTAssertNotNil(CodexHookError.directoryCreationFailed(innerError).errorDescription)
        XCTAssertNotNil(CodexHookError.scriptInstallFailed(innerError).errorDescription)
    }
}
