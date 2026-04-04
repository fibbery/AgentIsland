import Foundation
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "CodexHookInstaller")

struct CodexHookInstaller {

    private static let hookScriptName = "agentisland-codex-hook.sh"
    private static let hookCommand = "~/.codex/hooks/\(hookScriptName)"

    @discardableResult
    func install() throws -> Bool {
        let codexDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex")

        guard FileManager.default.fileExists(atPath: codexDir.path) else {
            logger.warning("Codex not installed (~/.codex not found)")
            throw CodexHookError.codexNotInstalled
        }

        let hooksDir = codexDir.appendingPathComponent("hooks")
        let hookScript = hooksDir.appendingPathComponent(Self.hookScriptName)
        let settings = codexDir.appendingPathComponent("settings.json")

        do {
            try FileManager.default.createDirectory(
                at: hooksDir,
                withIntermediateDirectories: true
            )
        } catch {
            logger.error("Failed to create hooks directory: \(error.localizedDescription)")
            throw CodexHookError.directoryCreationFailed(error)
        }

        if let bundled = Bundle.main.url(forResource: "agentisland-codex-hook", withExtension: "sh") {
            do {
                let bundledData = try Data(contentsOf: bundled)
                try bundledData.write(to: hookScript, options: .atomic)
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: hookScript.path
                )
                logger.info("Installed hook script to \(hookScript.path, privacy: .public)")
            } catch {
                logger.error("Failed to install hook script: \(error.localizedDescription)")
                throw CodexHookError.scriptInstallFailed(error)
            }
        } else {
            logger.error("Hook script not found in bundle")
            throw CodexHookError.scriptNotInBundle
        }

        guard Self.updateSettings(at: settings) else {
            throw CodexHookError.settingsUpdateFailed
        }

        return true
    }

    private static func updateSettings(at settingsURL: URL) -> Bool {
        var json: [String: Any] = [:]
        if let data = try? Data(contentsOf: settingsURL),
           let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            json = existing
        }

        let hookEntry: [[String: Any]] = [["type": "command", "command": hookCommand]]
        let withMatcher: [[String: Any]] = [["matcher": "*", "hooks": hookEntry]]
        let withoutMatcher: [[String: Any]] = [["hooks": hookEntry]]

        var hooks = json["hooks"] as? [String: Any] ?? [:]

        let hookEvents: [(String, [[String: Any]])] = [
            ("UserPromptSubmit", withoutMatcher),
            ("SessionStart", withoutMatcher),
            ("PreToolUse", withMatcher),
            ("PostToolUse", withMatcher),
            ("Stop", withoutMatcher),
        ]

        for (event, config) in hookEvents {
            if var existingEvent = hooks[event] as? [[String: Any]] {
                let hasOurHook = existingEvent.contains { entry in
                    if let entryHooks = entry["hooks"] as? [[String: Any]] {
                        return entryHooks.contains { h in
                            let cmd = h["command"] as? String ?? ""
                            return cmd.contains("agentisland")
                        }
                    }
                    return false
                }
                if !hasOurHook {
                    existingEvent.append(contentsOf: config)
                    hooks[event] = existingEvent
                }
            } else {
                hooks[event] = config
            }
        }

        json["hooks"] = hooks

        guard let data = try? JSONSerialization.data(
            withJSONObject: json,
            options: [.prettyPrinted, .sortedKeys]
        ) else {
            logger.error("Failed to serialize settings JSON")
            return false
        }

        do {
            try data.write(to: settingsURL)
            logger.info("Updated settings.json with AgentIsland Codex hooks")
            return true
        } catch {
            logger.error("Failed to write settings.json: \(error.localizedDescription)")
            return false
        }
    }

    func isInstalled() -> Bool {
        let settings = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex/settings.json")

        guard let data = try? Data(contentsOf: settings),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else {
            return false
        }

        return hooks.values.contains { value in
            guard let entries = value as? [[String: Any]] else { return false }
            return entries.contains { entry in
                guard let entryHooks = entry["hooks"] as? [[String: Any]] else { return false }
                return entryHooks.contains { hook in
                    (hook["command"] as? String)?.contains("agentisland") == true
                }
            }
        }
    }

    func uninstall() {
        let codexDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex")
        let hooksDir = codexDir.appendingPathComponent("hooks")
        let hookScript = hooksDir.appendingPathComponent(Self.hookScriptName)
        let settings = codexDir.appendingPathComponent("settings.json")

        try? FileManager.default.removeItem(at: hookScript)

        guard let data = try? Data(contentsOf: settings),
              var json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              var hooks = json["hooks"] as? [String: Any] else {
            return
        }

        for (event, value) in hooks {
            if var entries = value as? [[String: Any]] {
                entries.removeAll { entry in
                    if let entryHooks = entry["hooks"] as? [[String: Any]] {
                        return entryHooks.contains { hook in
                            let cmd = hook["command"] as? String ?? ""
                            return cmd.contains("agentisland")
                        }
                    }
                    return false
                }

                if entries.isEmpty {
                    hooks.removeValue(forKey: event)
                } else {
                    hooks[event] = entries
                }
            }
        }

        if hooks.isEmpty {
            json.removeValue(forKey: "hooks")
        } else {
            json["hooks"] = hooks
        }

        if let data = try? JSONSerialization.data(
            withJSONObject: json,
            options: [.prettyPrinted, .sortedKeys]
        ) {
            try? data.write(to: settings)
        }

        logger.info("Uninstalled AgentIsland Codex hooks")
    }
}

enum CodexHookError: Error, LocalizedError {
    case codexNotInstalled
    case directoryCreationFailed(Error)
    case scriptInstallFailed(Error)
    case scriptNotInBundle
    case settingsUpdateFailed

    var errorDescription: String? {
        switch self {
        case .codexNotInstalled:
            return "Codex is not installed (~/.codex not found)"
        case .directoryCreationFailed(let error):
            return "Failed to create hooks directory: \(error.localizedDescription)"
        case .scriptInstallFailed(let error):
            return "Failed to install hook script: \(error.localizedDescription)"
        case .scriptNotInBundle:
            return "Hook script not found in application bundle"
        case .settingsUpdateFailed:
            return "Failed to update Codex settings"
        }
    }
}
