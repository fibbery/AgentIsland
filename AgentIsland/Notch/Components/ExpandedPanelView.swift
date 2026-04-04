import SwiftUI

// MARK: - Activity Item

enum ActivityItem: Identifiable {
    case tool(SessionEvent)
    case assistant(AssistantMessage)

    var id: String {
        switch self {
        case .tool(let event): return "tool-\(event.id.uuidString)"
        case .assistant(let msg): return "assistant-\(msg.id)"
        }
    }

    var timestamp: Date {
        switch self {
        case .tool(let event): return event.timestamp
        case .assistant(let msg): return msg.timestamp
        }
    }
}

// MARK: - Expanded Panel View

struct ExpandedPanelView: View {
    var sessionStore: SessionStore
    @Binding var showingSettings: Bool
    @Binding var showingSessionActivity: Bool
    @Binding var isActivityCollapsed: Bool

    private var effectiveSession: SessionData? {
        sessionStore.effectiveSession
    }

    private var state: AgentState {
        effectiveSession?.state ?? .idle
    }

    private var showIndicator: Bool {
        state.task == .working || state.task == .compacting || state.task == .waiting
    }

    private var hasActivity: Bool {
        guard let session = effectiveSession else { return false }
        return !session.recentEvents.isEmpty ||
               !session.recentAssistantMessages.isEmpty ||
               session.isProcessing ||
               showIndicator ||
               session.lastUserPrompt != nil
    }

    private var unifiedActivityItems: [ActivityItem] {
        guard let session = effectiveSession else { return [] }
        let toolItems = session.recentEvents.map { ActivityItem.tool($0) }
        let messageItems = session.recentAssistantMessages.map { ActivityItem.assistant($0) }
        return (toolItems + messageItems).sorted { $0.timestamp < $1.timestamp }
    }

    private var shouldShowSessionPicker: Bool {
        sessionStore.activeSessionCount >= 2 && !showingSessionActivity
    }

    // Usage data from the effective session's agent provider
    private var usageService: UsageServiceProtocol? {
        guard let session = effectiveSession else { return nil }
        return AgentRegistry.shared.provider(for: session.agentType)?.usageService
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if !showingSettings {
                    if shouldShowSessionPicker {
                        sessionPickerContent(geometry: geometry)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    } else {
                        activityContent(geometry: geometry)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }

                if showingSettings {
                    PanelSettingsView()
                        .frame(width: geometry.size.width)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showingSettings)
        .animation(.easeInOut(duration: 0.25), value: shouldShowSessionPicker)
    }

    // MARK: - Session Picker Content

    @ViewBuilder
    private func sessionPickerContent(geometry: GeometryProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if isActivityCollapsed {
                Spacer()
                    .allowsHitTesting(false)
            } else {
                Spacer()
                    .frame(height: geometry.size.height * 0.3)
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 0) {
                if !isActivityCollapsed {
                    Divider().background(Color.white.opacity(0.08))

                    SessionListView(
                        sessions: sessionStore.sortedSessions,
                        selectedSessionId: sessionStore.selectedSessionId,
                        onSelectSession: { sessionId in
                            sessionStore.selectSession(sessionId)
                            showingSessionActivity = true
                        },
                        onDeleteSession: { sessionId in
                            sessionStore.dismissSession(sessionId)
                        }
                    )
                }

                Spacer()

                usageBar()
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Activity Content

    @ViewBuilder
    private func activityContent(geometry: GeometryProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if isActivityCollapsed {
                Spacer()
                    .allowsHitTesting(false)
            } else {
                Spacer()
                    .frame(height: geometry.size.height * 0.3)
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 0) {
                if hasActivity {
                    Divider().background(Color.white.opacity(0.08))
                    activitySection
                } else if !isActivityCollapsed {
                    Spacer()
                    emptyState
                }

                if !isActivityCollapsed {
                    Spacer()
                }

                if showIndicator && !isActivityCollapsed {
                    WorkingIndicatorView(state: state)
                }

                usageBar(compact: isActivityCollapsed)
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Activity Section

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isActivityCollapsed {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        if let session = effectiveSession {
                            HStack(spacing: 6) {
                                Text("\(session.projectName) #\(session.sessionNumber)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(TerminalColors.secondaryText)
                                AgentBadgeView(agentType: session.agentType)
                            }
                        }

                        Spacer()

                        if let mode = effectiveSession?.currentModeDisplay {
                            ModeBadgeView(mode: mode)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) {
                                if let prompt = effectiveSession?.lastUserPrompt {
                                    UserPromptBubbleView(text: prompt)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                        .padding(.bottom, 8)
                                }

                                ForEach(unifiedActivityItems) { item in
                                    switch item {
                                    case .tool(let event):
                                        ActivityRowView(event: event)
                                            .id(item.id)
                                    case .assistant(let message):
                                        AssistantTextRowView(message: message)
                                            .id(item.id)
                                    }
                                }

                                let questions = effectiveSession?.pendingQuestions ?? []
                                if !questions.isEmpty {
                                    QuestionPromptView(questions: questions)
                                        .id("question-prompt")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 200)
                        .onAppear {
                            if let lastItem = unifiedActivityItems.last {
                                proxy.scrollTo(lastItem.id, anchor: .bottom)
                            }
                        }
                        .onChange(of: unifiedActivityItems.last?.id) { _, newId in
                            if let id = newId {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    proxy.scrollTo(id, anchor: .bottom)
                                }
                            }
                        }
                        .onChange(of: effectiveSession?.pendingQuestions.isEmpty) { _, isEmpty in
                            if isEmpty == false {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    proxy.scrollTo("question-prompt", anchor: .bottom)
                                }
                            }
                        }
                    }
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("Waiting for activity")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(TerminalColors.secondaryText)
            Text("Send a message in your coding agent to start tracking")
                .font(.system(size: 12))
                .foregroundColor(TerminalColors.dimmedText)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Usage Bar

    @ViewBuilder
    private func usageBar(compact: Bool = false) -> some View {
        if let service = usageService {
            UsageBarView(
                usage: service.currentUsage,
                isLoading: service.isLoading,
                error: service.error,
                statusMessage: service.statusMessage,
                isStale: service.isUsageStale,
                recoveryAction: service.recoveryAction,
                compact: compact,
                onConnect: { service.connectAndStartPolling() },
                onRetry: { service.retryNow() }
            )
        } else if let session = effectiveSession {
            // For agents without usage service (e.g. Codex), show session duration
            UsageBarView(
                usage: nil,
                isLoading: false,
                error: nil,
                statusMessage: nil,
                isStale: false,
                recoveryAction: nil,
                compact: compact,
                sessionDuration: session.formattedDuration
            )
        }
    }
}

// MARK: - Mode Badge View

struct ModeBadgeView: View {
    let mode: String

    var color: Color {
        switch mode {
        case "Plan Mode": TerminalColors.planMode
        case "Accept Edits": TerminalColors.acceptEdits
        default: TerminalColors.secondaryText
        }
    }

    var body: some View {
        Text(mode)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(color)
    }
}

// MARK: - Panel Settings View (placeholder for Task 15)

struct PanelSettingsView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "gearshape")
                .font(.system(size: 24))
                .foregroundColor(TerminalColors.secondaryText)
            Text("Settings")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(TerminalColors.secondaryText)
            Text("Settings will open in a separate window")
                .font(.system(size: 12))
                .foregroundColor(TerminalColors.dimmedText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
