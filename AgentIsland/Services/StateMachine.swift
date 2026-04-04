import Foundation
import os.log

private let logger = Logger(subsystem: "com.agentisland.app", category: "StateMachine")

@MainActor
@Observable
final class AgentStateMachine {
    static let shared = AgentStateMachine()

    let sessionStore = SessionStore.shared

    private var emotionDecayTimer: Task<Void, Never>?
    private var pendingSyncTasks: [String: Task<Void, Never>] = [:]
    private var pendingPositionMarks: [String: Task<Void, Never>] = [:]
    private var fileWatchers: [String: (source: DispatchSourceFileSystemObject, fd: Int32)] = [:]

    var handleClaudeUsageResumeTrigger: (ClaudeUsageResumeTrigger) -> Void = { trigger in
        guard let provider = AgentRegistry.shared.provider(for: .claudeCode) as? ClaudeCodeProvider,
              let usageService = provider.usageService as? ClaudeCodeUsageService else { return }
        usageService.handleClaudeResumeTrigger(trigger)
    }

    private static let syncDebounce: Duration = .milliseconds(100)
    private static let waitingClearGuard: TimeInterval = 2.0

    var currentState: AgentState {
        sessionStore.effectiveSession?.state ?? .idle
    }

    private init() {
        startEmotionDecayTimer()
    }

    // MARK: - Event Handling

    func handleEvent(_ event: AgentEvent) {
        let sessionKey = "\(event.agentType.rawValue)_\(event.sessionId)"
        let session = sessionStore.process(event)

        switch event.eventType {
        case .userPromptSubmit:
            if let filePath = resolveSessionFilePath(sessionKey: sessionKey, sessionId: event.sessionId, cwd: event.cwd) {
                pendingPositionMarks[sessionKey] = Task {
                    await ConversationParser.shared.markCurrentPosition(
                        filePath: filePath,
                        sessionId: event.sessionId
                    )
                }
            }

            if session.isInteractive {
                startFileWatcher(sessionKey: sessionKey, sessionId: event.sessionId, cwd: event.cwd)
            }

            // TODO: EmotionAnalyzer integration
            // if session.isInteractive, let prompt = event.userPrompt {
            //     Task {
            //         let result = await EmotionAnalyzer.shared.analyze(prompt)
            //         session.emotionState.recordEmotion(result.emotion, intensity: result.intensity, prompt: prompt)
            //     }
            // }

            if session.isInteractive, !SessionStore.isLocalSlashCommand(event.userPrompt) {
                handleClaudeUsageResumeTrigger(.userPromptSubmit)
            }

        case .preToolUse:
            if event.isDone {
                SoundService.shared.playNotificationSound(sessionId: sessionKey, isInteractive: session.isInteractive)
            }

        case .permissionRequest:
            SoundService.shared.playNotificationSound(sessionId: sessionKey, isInteractive: session.isInteractive)

        case .postToolUse:
            scheduleFileSync(sessionKey: sessionKey, sessionId: event.sessionId, cwd: event.cwd)

        case .sessionStart:
            handleClaudeUsageResumeTrigger(.sessionStart)

        case .stop:
            SoundService.shared.playNotificationSound(sessionId: sessionKey, isInteractive: session.isInteractive)
            stopFileWatcher(sessionKey: sessionKey)
            scheduleFileSync(sessionKey: sessionKey, sessionId: event.sessionId, cwd: event.cwd)

        case .subagentStop:
            break

        case .sessionEnd:
            stopFileWatcher(sessionKey: sessionKey)
            pendingSyncTasks.removeValue(forKey: sessionKey)?.cancel()
            pendingPositionMarks.removeValue(forKey: sessionKey)?.cancel()
            SoundService.shared.clearCooldown(for: sessionKey)
            Task { await ConversationParser.shared.resetState(for: event.sessionId) }
            if sessionStore.activeSessionCount == 0 {
                logger.info("Global state: idle")
            }
            return

        case .preCompact:
            break
        }

        session.resetSleepTimer()
    }

    // MARK: - File Sync

    private func scheduleFileSync(sessionKey: String, sessionId: String, cwd: String) {
        pendingSyncTasks[sessionKey]?.cancel()
        pendingSyncTasks[sessionKey] = Task {
            // Wait for position marking to complete first
            await pendingPositionMarks[sessionKey]?.value

            try? await Task.sleep(for: Self.syncDebounce)
            guard !Task.isCancelled else { return }

            if let filePath = resolveSessionFilePath(sessionKey: sessionKey, sessionId: sessionId, cwd: cwd) {
                let result = await ConversationParser.shared.parseIncremental(
                    filePath: filePath,
                    sessionId: sessionId
                )

                if !result.messages.isEmpty {
                    sessionStore.recordAssistantMessages(result.messages, for: sessionKey)
                }

                reconcileFileSyncResult(
                    result,
                    for: sessionKey,
                    hasActiveWatcher: fileWatchers[sessionKey] != nil
                )
            }

            pendingSyncTasks.removeValue(forKey: sessionKey)
        }
    }

    func reconcileFileSyncResult(_ result: ParseResult, for sessionKey: String, hasActiveWatcher: Bool) {
        guard let session = sessionStore.sessions[sessionKey] else { return }

        if !result.messages.isEmpty,
           session.isInteractive,
           hasActiveWatcher,
           session.task == .idle || session.task == .sleeping {
            session.updateTask(.working)
            session.updateProcessingState(isProcessing: true)
        }

        if result.interrupted && session.task == .working {
            session.updateTask(.idle)
            session.updateProcessingState(isProcessing: false)
        } else if session.task == .waiting,
                  Date().timeIntervalSince(session.lastActivity) > Self.waitingClearGuard {
            session.clearPendingQuestions()
            session.updateTask(.working)
        }
    }

    // MARK: - File Watching

    private func startFileWatcher(sessionKey: String, sessionId: String, cwd: String) {
        stopFileWatcher(sessionKey: sessionKey)

        // Resolve the session file path through the agent's provider
        guard let agentType = agentTypeFromSessionKey(sessionKey),
              let provider = AgentRegistry.shared.provider(for: agentType),
              let sessionFile = provider.sessionFilePath(sessionId: sessionId, cwd: cwd) else {
            logger.warning("Could not resolve session file for watching: \(sessionKey, privacy: .public)")
            return
        }

        let fd = open(sessionFile, O_EVTONLY)
        guard fd >= 0 else {
            logger.warning("Could not open file for watching: \(sessionFile, privacy: .public)")
            return
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.scheduleFileSync(sessionKey: sessionKey, sessionId: sessionId, cwd: cwd)
        }

        source.setCancelHandler {
            close(fd)
        }

        source.resume()
        fileWatchers[sessionKey] = (source: source, fd: fd)
        logger.debug("Started file watcher for session \(sessionKey, privacy: .public)")
    }

    private func stopFileWatcher(sessionKey: String) {
        guard let watcher = fileWatchers.removeValue(forKey: sessionKey) else { return }
        watcher.source.cancel()
        logger.debug("Stopped file watcher for session \(sessionKey, privacy: .public)")
    }

    // MARK: - Emotion Decay

    private func startEmotionDecayTimer() {
        emotionDecayTimer = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: EmotionState.decayInterval)
                guard !Task.isCancelled else { return }
                for session in sessionStore.sessions.values {
                    session.emotionState.decayAll()
                }
            }
        }
    }

    // MARK: - Helpers

    private func resolveSessionFilePath(sessionKey: String, sessionId: String, cwd: String) -> String? {
        guard let agentType = agentTypeFromSessionKey(sessionKey),
              let provider = AgentRegistry.shared.provider(for: agentType) else {
            return nil
        }
        return provider.sessionFilePath(sessionId: sessionId, cwd: cwd)
    }

    private func agentTypeFromSessionKey(_ key: String) -> AgentType? {
        for type in AgentType.allCases {
            if key.hasPrefix("\(type.rawValue)_") {
                return type
            }
        }
        return nil
    }

    func resetTestingHooks() {
        handleClaudeUsageResumeTrigger = { trigger in
            guard let provider = AgentRegistry.shared.provider(for: .claudeCode) as? ClaudeCodeProvider,
                  let usageService = provider.usageService as? ClaudeCodeUsageService else { return }
            usageService.handleClaudeResumeTrigger(trigger)
        }
    }
}
