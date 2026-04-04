# AgentIsland Implementation Plan

Spec: `docs/superpowers/specs/2026-04-04-agentisland-design.md`
Reference codebase: `/tmp/notchi_ref/notchi/notchi/` (cloned notchi for porting)

## Task Breakdown

### Phase 1: Foundation

**Task 1: Xcode Project Scaffolding**
Create the Xcode project with all folder structure, basic App entry point, AppDelegate, and Info.plist.
- Create `AgentIsland.xcodeproj` with target AgentIsland (macOS App, SwiftUI lifecycle)
- Set deployment target to macOS 15.0
- Bundle ID: `com.agentisland.app`
- Create all directories from the spec's project structure
- `AgentIslandApp.swift`: @main with NSApplicationDelegateAdaptor
- `AppDelegate.swift`: skeleton with `applicationDidFinishLaunching`, `.accessory` activation policy
- Ensure the project compiles and runs (shows empty window or nothing)

**Task 2: Core Models**
Implement all model types that other layers depend on.
Files: `Models/AgentType.swift`, `Models/HookEvent.swift`, `Models/AgentEvent.swift`, `Models/AgentState.swift`, `Models/SessionData.swift`, `Models/SoundEvent.swift`, `Models/NotificationSound.swift`
- `AgentType`: enum with `claudeCode`, `codex` cases, displayName, badgeColor
- `HookEvent`: Decodable struct with agentType, sessionId, cwd, event, status, tool, toolInput, toolUseId, userPrompt, permissionMode, interactive fields (port from notchi, add agentType)
- `AgentEvent`: Normalized event struct (agentType, sessionId, eventType enum, tool, toolInput, etc.)
- `AgentState`: Task enum (idle/working/sleeping/compacting/waiting) + Emotion enum (neutral/happy/sad/sob) with sprite sheet name resolution, animation params (port from notchi's NotchiState)
- `SessionData`: Observable class with all session fields (port from notchi, add agentType field)
- `SoundEvent`: SoundEventType enum (7 cases per spec)
- `NotificationSound`: Available system sounds

**Task 3: Core Infrastructure**
Files: `Core/AppSettings.swift`, `Core/KeychainManager.swift`, `Core/ScreenSelector.swift`
- `AppSettings`: Static UserDefaults wrapper for ALL settings keys from spec (20+ keys)
- `KeychainManager`: Port from notchi (get/set API keys, OAuth tokens)
- `ScreenSelector`: Port from notchi (enumerate screens, detect notch screen, "auto" selection)

### Phase 2: Services

**Task 4: SocketServer**
Port from notchi with modifications.
File: `Services/SocketServer.swift`
- Socket path: `/tmp/agentisland.sock`
- File permissions: `0700` after bind
- Max payload: 64KB
- Input validation: valid JSON, non-empty sessionId
- Port all socket handling code from notchi (prepareSocketPathForBinding, acceptConnections, handleClient, etc.)

**Task 5: Agent Provider Protocol & Registry**
Files: `Agents/AgentProvider.swift`, `Agents/AgentRegistry.swift`
- `AgentProvider` protocol per spec (agentType, displayName, badgeColor, hook management, parseEvent -> AgentEvent?, usageService, sessionFilePath, configDirectory, settingsFilePath)
- `UsageServiceProtocol` protocol (currentUsage, isLoading, error, startPolling, etc.)
- `AgentRegistry`: singleton with providers dictionary, route(event), allProviders(), enabledProviders(), installAllHooks()

**Task 6: Claude Code Provider**
Files: `Agents/ClaudeCode/ClaudeCodeProvider.swift`, `ClaudeCodeHookInstaller.swift`, `ClaudeCodeUsageService.swift`
- Hook installer: port from notchi's HookInstaller, change script name to `agentisland-claude-hook.sh`, all 9 event types
- Provider: conform to AgentProvider, parseEvent maps HookEvent fields directly
- Usage service: port from notchi's ClaudeUsageService (Keychain OAuth token, Anthropic API polling)

**Task 7: Codex Provider**
Files: `Agents/Codex/CodexProvider.swift`, `CodexHookInstaller.swift`, `CodexUsageService.swift`
- Hook installer: same pattern as Claude Code but for `~/.codex/` directory, 5 event types
- Auto-detect settings.json vs config.toml
- Provider: conform to AgentProvider
- Usage service: session duration timer only (no API polling in v1)

**Task 8: SessionStore & StateMachine**
Files: `Services/SessionStore.swift`, `Services/StateMachine.swift`
- SessionStore: port from notchi, change session key to `"{agentType}_{sessionId}"`, add agentType to SessionData creation
- StateMachine: port from notchi, route through AgentRegistry.parseEvent, handle all state transitions per spec diagram
- Sleep timer (300s), session cleanup (30s after end, max 20 sessions)

**Task 9: SoundService**
File: `Services/SoundService.swift`
- 7 sound event types with per-event toggles
- Global enable/volume from AppSettings
- Preview playback for settings
- Probe session detection (CWD/prompt pattern matching, non-interactive check)
- Cooldown per session (prevent sound spam)

**Task 10: ConversationParser**
File: `Services/ConversationParser.swift`
- Port from notchi with multi-agent path support
- Incremental JSONL parsing (mark position, read delta)
- File watching with DispatchSource
- Extract: assistant messages, tool use/results, code diffs (Edit tool old_string/new_string), subagent calls
- Background queue for reading, @MainActor dispatch for results

### Phase 3: Notch UI

**Task 11: NotchPanel & NotchShape**
Files: `Notch/NotchPanel.swift`, `Notch/NotchShape.swift`, `Core/NotchHitTestView.swift`, `NSScreen+Notch.swift`
- Port NotchPanel (NSPanel subclass) from notchi
- Port NotchShape (bezier path) from notchi
- Port NotchHitTestView from notchi
- Port NSScreen+Notch extension from notchi

**Task 12: Sprite Rendering Components**
Files: `Notch/Components/SpriteSheetView.swift`, `Notch/Components/BobAnimation.swift`, `Notch/GrassIslandView.swift`
- Port SpriteSheetView from notchi (sprite sheet animation renderer)
- Port BobAnimation helpers (bobOffset, trembleOffset functions) from notchi
- Port GrassIslandView + GrassTapOverlay from notchi
- Copy sprite sheet assets from notchi's Assets.xcassets to our Assets.xcassets
- Copy GrassIsland tile image

**Task 13: Notch Bar Views**
Files: `Notch/SimpleNotchBar.swift`, `Notch/DetailedNotchBar.swift`, `Notch/NotchContentView.swift`
- SimpleNotchBar: green/blue dot + session count (minimal)
- DetailedNotchBar: pixel sprites + "工作中..." status text + "1 个会话" count + progress bar background
- NotchContentView: root view that switches between Simple/Detailed based on AppSettings.notchDisplayMode, handles expand/collapse animation, header buttons (pin, mute, settings, close)
- Port animation constants from notchi (spring responses, corner radii)

**Task 14: Expanded Panel Views**
Files: `Notch/ExpandedPanelView.swift`, `Notch/SessionListView.swift`, `Notch/SessionRowView.swift`, `Notch/ActivityRowView.swift`, `Notch/UsageBarView.swift`, `Notch/Components/UserPromptBubbleView.swift`, `Notch/Components/AssistantTextRowView.swift`, `Notch/Components/CodeDiffView.swift`, `Notch/Components/SubagentListView.swift`, `Notch/Components/AgentBadgeView.swift`
- ExpandedPanelView: master-detail layout (session list when 2+ sessions, activity when single/selected)
- SessionListView/SessionRowView: sprite + project name + session number + agent badge + status + elapsed time
- ActivityRowView: tool icon + name + file path + status indicator (port from notchi, add code diff support)
- CodeDiffView: red (-) / green (+) line changes display
- SubagentListView: collapsible subagent list with nested tool calls
- AgentBadgeView: colored badge ("Codex" / "Claude Code")
- UsageBarView: progress bar for Claude Code, timer for Codex (port from notchi, generalize)
- UserPromptBubbleView: port from notchi
- AssistantTextRowView: port from notchi

### Phase 4: Settings Window

**Task 15: Settings Window Container & Sidebar**
Files: `Settings/SettingsWindow.swift`, `Settings/Components/SettingsSidebarView.swift`, `Settings/Components/SettingsRowView.swift`, `Settings/Components/ToggleSwitch.swift`, `Settings/Components/SectionHeader.swift`
- SettingsWindow: NSWindow with dark appearance, NavigationSplitView
- SettingsSidebarView: sidebar with 3 sections (default: 通用/显示/声音, 高级: 快捷键, AgentIsland: 关于), each with icon and label
- SettingsRowView: reusable row component (icon + title + trailing content) — port from notchi
- ToggleSwitch: custom toggle switch (port from notchi)
- SectionHeader: section title styling
- Open settings from notch panel gear button or AppDelegate

**Task 16: General Settings**
File: `Settings/GeneralSettingsView.swift`
- System section: Launch at login (SMAppService), Display picker (ScreenSelector)
- Behavior section: 6 toggles per spec (fullscreen hide, auto-hide, smart suppress, mouse-leave, show usage, usage display mode dropdown)
- CLI Hooks section: list agents from AgentRegistry, each with status badge + toggle, "添加 Claude Code 分支..." button
- IDE Extensions section: Cursor install state + install/uninstall button

**Task 17: Display Settings**
File: `Settings/DisplaySettingsView.swift`
- Notch section: live preview, Simple/Detailed mode selection cards
- Panel section: live preview, font size dropdown, card height slider, max panel height slider (with "默认" reset)
- Agents section: show subagent details toggle with preview

**Task 18: Sound Settings**
File: `Settings/SoundSettingsView.swift`
- Global: enable toggle + volume slider with speaker icons
- Session events: 3 rows (sessionStart, taskComplete, taskError) each with play preview + toggle
- Interaction events: 2 rows (needsApproval, taskConfirmation)
- System events: 2 rows (contextLimit, rapidSubmit)
- Filter: auto-detect probe sessions toggle

**Task 19: Shortcuts & About Settings**
Files: `Settings/ShortcutSettingsView.swift`, `Settings/AboutSettingsView.swift`
- ShortcutSettingsView: modifier key dropdown (Control/Option), global toggle panel hotkey with clear button, read-only panel shortcuts table
- AboutSettingsView: version text + red quit button

### Phase 5: Advanced Features

**Task 20: Global Hotkey System**
File: `Core/GlobalHotkey.swift`
- CGEvent tap for global key monitoring
- Configurable modifier key (Control/Option)
- Global: toggle panel (default ^G)
- Panel shortcuts: Y/N/A/B/T/1-9/Enter/↑↓/ESC (registered when panel expanded, unregistered when collapsed)
- Shortcut hint overlay support (detect modifier held, emit notification)

**Task 21: TerminalFocusDetector & Smart Behaviors**
File: `Services/TerminalFocusDetector.swift`
- Port from notchi
- Detect if agent's terminal tab is in foreground
- Smart suppress: don't auto-expand if terminal is focused
- Fullscreen hide: observe NSWindow.didEnterFullScreenNotification
- Mouse-leave collapse: event monitor on NotchPanel
- Auto-hide no sessions: delayed hide after all sessions end

**Task 22: Cursor IDE Extension**
Files: `IDE/CursorExtensionManager.swift`, `Extensions/AgentIsland-Cursor/package.json`, `Extensions/AgentIsland-Cursor/extension.ts`
- CursorExtensionManager: detect cursor CLI, check extension installed, install/uninstall via CLI
- VS Code extension: URI handler for `cursor://agentisland/jumpToTerminal`, terminal search by PID/TTY, focus terminal

**Task 23: Hook Scripts & Resources**
Files: `Resources/hook-scripts/agentisland-claude-hook.sh`, `Resources/hook-scripts/agentisland-codex-hook.sh`, sprite assets, sound files
- Claude Code hook script (sed approach for performance)
- Codex hook script (sed approach)
- Copy sprite sheet assets from notchi
- Bundle notification sound files (system sounds or custom .aiff)
- App icon

### Phase 6: Integration

**Task 24: AppDelegate Integration & Wiring**
File: `AppDelegate.swift` (update)
- Wire up full launch sequence: accessory policy → screen → notch panel → socket → hooks → usage → hotkey
- Connect settings window opening from notch gear button
- Handle screen change notifications
- Handle system wake notifications
- Shutdown sequence

**Task 25: Tests**
Files: `Tests/SocketServerTests.swift`, `Tests/StateMachineTests.swift`, `Tests/SessionStoreTests.swift`, `Tests/HookInstallerTests.swift`, `Tests/SoundServiceTests.swift`
- Test socket creation, event parsing, multi-client
- Test state transitions for both agent types
- Test session lifecycle, multi-agent isolation
- Test hook install/uninstall/detect for both agents
- Test sound event routing, mute, probe detection

## Dependencies

```
Task 1 (scaffolding) → all other tasks
Task 2 (models) → Tasks 4-14
Task 3 (core infra) → Tasks 6-7, 15-19
Tasks 4-5 (socket, protocol) → Tasks 6-8
Tasks 6-7 (providers) → Task 8
Task 8 (session/state) → Tasks 13-14
Tasks 11-12 (notch panel, sprites) → Tasks 13-14
Task 15 (settings container) → Tasks 16-19
Task 24 (integration) → all other tasks
```
