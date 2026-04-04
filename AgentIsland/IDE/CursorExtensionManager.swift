import Foundation
import AppKit
import os.log

// MARK: - Install State

enum CursorInstallState: Sendable {
    case notAvailable   // cursor CLI not found
    case notInstalled   // cursor exists but extension not installed
    case installed      // extension installed
}

// MARK: - CursorExtensionManager

@MainActor
final class CursorExtensionManager {
    static let shared = CursorExtensionManager()

    private let logger = Logger(subsystem: "com.agentisland.app", category: "CursorExtension")
    private static let extensionId = "agentisland.cursor"

    private init() {}

    // MARK: - State Detection

    func checkInstallState() -> CursorInstallState {
        guard let cursorPath = findCursorCLI() else {
            logger.debug("Cursor CLI not found")
            return .notAvailable
        }

        let installed = checkExtensionInstalled(cursorPath: cursorPath)
        return installed ? .installed : .notInstalled
    }

    // MARK: - Install / Uninstall

    func installExtension() async throws {
        guard let cursorPath = findCursorCLI() else {
            throw CursorExtensionError.cliNotFound
        }

        guard let vsixPath = Bundle.main.path(
            forResource: "agentisland-cursor",
            ofType: "vsix"
        ) else {
            throw CursorExtensionError.vsixNotFound
        }

        let result = try await runProcess(
            cursorPath,
            arguments: ["--install-extension", vsixPath]
        )

        if result.exitCode != 0 {
            logger.error("Extension install failed: \(result.stderr, privacy: .public)")
            throw CursorExtensionError.installFailed(result.stderr)
        }

        logger.info("Cursor extension installed successfully")
    }

    func uninstallExtension() async throws {
        guard let cursorPath = findCursorCLI() else {
            throw CursorExtensionError.cliNotFound
        }

        let result = try await runProcess(
            cursorPath,
            arguments: ["--uninstall-extension", Self.extensionId]
        )

        if result.exitCode != 0 {
            logger.error("Extension uninstall failed: \(result.stderr, privacy: .public)")
            throw CursorExtensionError.uninstallFailed(result.stderr)
        }

        logger.info("Cursor extension uninstalled successfully")
    }

    // MARK: - Jump to Terminal

    func jumpToTerminal(pid: Int?, tty: String?) {
        guard let url = buildJumpURL(pid: pid, tty: tty) else {
            logger.warning("Could not build jump URL for pid=\(pid ?? -1), tty=\(tty ?? "nil")")
            return
        }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Private Helpers

    private func findCursorCLI() -> String? {
        let knownPaths = [
            "/usr/local/bin/cursor",
            "/opt/homebrew/bin/cursor",
        ]

        for path in knownPaths {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }

        // Try `which cursor` as fallback
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        process.arguments = ["cursor"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let path = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let path, !path.isEmpty, FileManager.default.isExecutableFile(atPath: path) {
                    return path
                }
            }
        } catch {
            // which failed, cursor not available
        }

        return nil
    }

    private func checkExtensionInstalled(cursorPath: String) -> Bool {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: cursorPath)
        process.arguments = ["--list-extensions"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return output.contains(Self.extensionId)
        } catch {
            return false
        }
    }

    private func buildJumpURL(pid: Int?, tty: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "cursor"
        components.host = "agentisland"
        components.path = "/jumpToTerminal"

        var queryItems: [URLQueryItem] = []
        if let pid {
            queryItems.append(URLQueryItem(name: "pid", value: String(pid)))
        }
        if let tty {
            queryItems.append(URLQueryItem(name: "tty", value: tty))
        }

        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }

        return components.url
    }

    private func runProcess(
        _ path: String,
        arguments: [String]
    ) async throws -> ProcessResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()

            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            process.terminationHandler = { proc in
                let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let result = ProcessResult(
                    exitCode: proc.terminationStatus,
                    stdout: String(data: stdoutData, encoding: .utf8) ?? "",
                    stderr: String(data: stderrData, encoding: .utf8) ?? ""
                )
                continuation.resume(returning: result)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

// MARK: - Supporting Types

private struct ProcessResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
}

enum CursorExtensionError: Error, LocalizedError {
    case cliNotFound
    case vsixNotFound
    case installFailed(String)
    case uninstallFailed(String)

    var errorDescription: String? {
        switch self {
        case .cliNotFound:
            return "Cursor CLI not found. Please install Cursor and ensure the CLI is available."
        case .vsixNotFound:
            return "Bundled extension package (agentisland-cursor.vsix) not found."
        case .installFailed(let msg):
            return "Extension install failed: \(msg)"
        case .uninstallFailed(let msg):
            return "Extension uninstall failed: \(msg)"
        }
    }
}
