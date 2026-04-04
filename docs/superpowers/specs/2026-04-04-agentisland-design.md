# AgentIsland Design Spec

> macOS notch overlay app for monitoring AI Agent sessions (Claude Code, Codex)

## Overview

AgentIsland is a macOS companion app that monitors AI coding agent sessions in real-time through an animated notch panel. It intercepts agent hook events via Unix socket, displays session status with pixel-art sprites, and provides a rich settings window for customization.

**Key references:**
- Architecture base: [notchi](https://github.com/sk-ruban/notchi) — SocketServer, SpriteSheet rendering, NotchPanel geometry, GrassIsland visuals
- UI/UX reference: Vibe Island — Settings window layout, notch display modes, sound configuration, keyboard shortcuts

**Scope:** v1 supports Claude Code and Codex. Architecture is designed for easy addition of future agents.

**Dependencies:** Zero third-party libraries. Apple frameworks only (SwiftUI, AppKit, Foundation, ServiceManagement, Carbon, os.log).

**Target:** macOS 15.0+ (Sequoia), MacBook with notch.

---

## Architecture

### Approach

New Xcode project, porting notchi's core modules (SocketServer, SpriteSheetView, NotchPanel, NotchShape, GrassIslandView) but redesigning the architecture for multi-agent support from day one.

### Project Structure

```
AgentIsland/
├── AgentIsland.xcodeproj
├── AgentIsland/
│   ├── AgentIslandApp.swift              # @main entry point
│   ├── AppDelegate.swift                 # NSApplicationDelegate, .accessory activation policy
│   │
│   ├── Core/
│   │   ├── AppSettings.swift             # UserDefaults wrapper for all settings
│   │   ├── KeychainManager.swift         # Keychain access for API tokens
│   │   ├── ScreenSelector.swift          # Display enumeration and notch detection
│   │   └── GlobalHotkey.swift            # Global keyboard shortcut registration
│   │
│   ├── Agents/
│   │   ├── AgentProvider.swift           # Protocol definition
│   │   ├── AgentType.swift               # Agent type enum
│   │   ├── AgentRegistry.swift           # Provider registry and routing
│   │   ├── ClaudeCode/
│   │   │   ├── ClaudeCodeProvider.swift  # AgentProvider conformance
│   │   │   ├── ClaudeCodeHookInstaller.swift
│   │   │   └── ClaudeCodeUsageService.swift
│   │   └── Codex/
│   │       ├── CodexProvider.swift
│   │       ├── CodexHookInstaller.swift
│   │       └── CodexUsageService.swift
│   │
│   ├── Services/
│   │   ├── SocketServer.swift            # Unix socket server (ported from notchi)
│   │   ├── SessionStore.swift            # Session lifecycle management
│   │   ├── StateMachine.swift            # Event → state transitions
│   │   ├── SoundService.swift            # Categorized sound playback
│   │   ├── ConversationParser.swift      # JSONL conversation file parser
│   │   └── TerminalFocusDetector.swift   # Detect if agent terminal is foreground
│   │
│   ├── Models/
│   │   ├── HookEvent.swift               # Raw socket event with agentType field
│   │   ├── AgentEvent.swift              # Normalized agent event
│   │   ├── AgentState.swift              # Task + Emotion state (replaces NotchiState)
│   │   ├── SessionData.swift             # Per-session data with agent type
│   │   ├── SoundEvent.swift              # Sound event categories
│   │   └── NotificationSound.swift       # Available sounds
│   │
│   ├── Notch/
│   │   ├── NotchPanel.swift              # NSPanel subclass (ported from notchi)
│   │   ├── NotchShape.swift              # Notch clip path (ported from notchi)
│   │   ├── NotchContentView.swift        # Root notch view with expand/collapse
│   │   ├── SimpleNotchBar.swift          # Compact mode: dot + count
│   │   ├── DetailedNotchBar.swift        # Full mode: sprites + status + count
│   │   ├── ExpandedPanelView.swift       # Expanded panel content
│   │   ├── GrassIslandView.swift         # Grass island with sprites (ported from notchi)
│   │   ├── SessionListView.swift         # Multi-session list
│   │   ├── SessionRowView.swift          # Session list row
│   │   ├── ActivityRowView.swift         # Tool use activity row
│   │   ├── UsageBarView.swift            # API usage progress bar
│   │   └── Components/
│   │       ├── SpriteSheetView.swift     # Sprite animation renderer (ported from notchi)
│   │       ├── BobAnimation.swift        # Bobbing animation helpers
│   │       ├── UserPromptBubbleView.swift
│   │       ├── AssistantTextRowView.swift
│   │       ├── CodeDiffView.swift        # Inline code diff display
│   │       ├── SubagentListView.swift    # Subagent activity display
│   │       └── AgentBadgeView.swift      # "Codex" / "Claude Code" colored badge
│   │
│   ├── Settings/
│   │   ├── SettingsWindow.swift          # NSWindow + NavigationSplitView container
│   │   ├── GeneralSettingsView.swift     # General tab
│   │   ├── DisplaySettingsView.swift     # Display tab
│   │   ├── SoundSettingsView.swift       # Sound tab
│   │   ├── ShortcutSettingsView.swift    # Shortcuts tab
│   │   ├── AboutSettingsView.swift       # About tab (quit button only)
│   │   └── Components/
│   │       ├── SettingsRowView.swift     # Reusable setting row
│   │       ├── ToggleSwitch.swift        # Custom toggle switch
│   │       ├── SectionHeader.swift       # Section title styling
│   │       └── SettingsSidebarView.swift # Sidebar navigation
│   │
│   ├── IDE/
│   │   └── CursorExtensionManager.swift  # Install/uninstall Cursor extension
│   │
│   └── Resources/
│       ├── hook-scripts/
│       │   ├── agentisland-claude-hook.sh
│       │   └── agentisland-codex-hook.sh
│       ├── Assets.xcassets/              # Sprite sheets, app icon
│       └── Sounds/                       # Bundled notification sounds
│
├── Extensions/
│   └── AgentIsland-Cursor/               # Cursor VS Code extension source
│       ├── package.json
│       └── extension.ts
│
└── Tests/
    ├── SocketServerTests.swift
    ├── StateMachineTests.swift
    ├── SessionStoreTests.swift
    ├── HookInstallerTests.swift
    └── SoundServiceTests.swift
```

---

## Data Flow

```
AI Agent CLI (Claude Code / Codex)
    │
    ├─ hook script triggers on events (SessionStart, PreToolUse, etc.)
    ├─ script injects {"agent_type": "claude_code"|"codex", ...fields}
    ├─ sends JSON payload via Unix socket
    ▼
SocketServer (/tmp/agentisland.sock)
    │
    ├─ Decodes HookEvent (includes agentType)
    ▼
AgentRegistry.route(event)
    │
    ├─ Finds matching AgentProvider
    ├─ provider.parseEvent() → standardized AgentEvent
    ▼
StateMachine.handleEvent(AgentEvent)
    │
    ├─ Updates SessionData state (idle/working/sleeping/compacting/waiting)
    ├─ Triggers SoundService if applicable
    ├─ Triggers ConversationParser for activity feed
    ▼
SessionStore (observable)
    │
    ├─ UI bindings update automatically
    ▼
NotchContentView (notch bar + expanded panel)
```

---

## Core Protocol: AgentProvider

```swift
protocol AgentProvider {
    var agentType: AgentType { get }
    var displayName: String { get }       // "Claude Code", "Codex"
    var badgeColor: Color { get }         // Badge color in panel

    // Hook management
    var isHookInstalled: Bool { get }
    func installHook() throws
    func uninstallHook()

    // Event normalization
    func parseEvent(_ rawEvent: HookEvent) -> AgentEvent

    // Usage tracking (optional)
    var usageService: UsageServiceProtocol? { get }

    // Conversation file path for incremental parsing
    func sessionFilePath(sessionId: String, cwd: String) -> String?

    // Config paths
    var configDirectory: URL { get }       // ~/.claude/ or ~/.codex/
    var settingsFilePath: URL { get }      // settings.json or config file
}
```

---

## Notch UI

### Display Modes

**Simple mode (SimpleNotchBar):**
- Right of notch: small green/blue dot + session count number
- Minimal footprint, leaves room for menu bar icons
- When no active sessions: nothing visible

**Detailed mode (DetailedNotchBar):**
- Right of notch: pixel sprites + "工作中..." status text + "1 个会话" count
- Optional progress bar background
- Session title visible at a glance

Mode is selected in Display settings. Stored in UserDefaults.

### Expanded Panel

Triggered by clicking the notch area. Layout top-to-bottom:

1. **Header row**: Back button (when deep) | Pin + Mute buttons | Settings + Close buttons
2. **Grass island area**: Animated pixel sprites on grass tiles, one sprite per session
3. **Activity area** (scrollable):
   - Session title: `projectName #sessionNumber` + Agent badge ("Codex" / "Claude Code")
   - User prompt bubble (right-aligned)
   - Tool activity rows: icon + tool name + file path + status (running/success/error)
   - Code diff view: red (-) / green (+) line changes (for Edit tool)
   - Assistant text rows
   - Subagent list (collapsible): type + description + duration + nested tool calls
   - Pending question prompt (when agent asks user)
4. **Usage bar** (bottom): Progress bar showing API usage (if enabled)

### Panel Interaction

When expanded, keyboard shortcuts are active:
- Modifier key (configurable, default Control) + Y/N/A/B/T for approve/reject/allow/auto-approve/jump-to-terminal
- Modifier + 1-9 for selecting options
- Modifier + Enter for submitting multi-select
- Up/Down arrows for switching sessions
- ESC to collapse

### Smart Behaviors

All toggle-controlled via General settings:

| Behavior | Description | Default |
|----------|-------------|---------|
| Hide in fullscreen | Detect current app fullscreen state, hide notch panel | ON |
| Auto-hide no sessions | Hide panel when all sessions end (after delay) | OFF |
| Smart suppress | Don't auto-expand when agent's terminal tab is foreground | ON |
| Mouse-leave collapse | Collapse panel when mouse exits (unless pinned) | ON |
| Show usage | Display API usage bar at panel bottom | ON |

---

## Settings Window

Standalone macOS window using NSWindow + SwiftUI NavigationSplitView.

### Sidebar

```
[Default section]
  ⚙️ 通用          (General)
  🔤 显示          (Display)
  🔊 声音          (Sound)

[高级 section]
  ⌨️ 快捷键        (Shortcuts)

[AgentIsland section]
  ℹ️ 关于          (About)
```

Dark theme matching the reference screenshots.

### General Settings (通用)

**系统 (System):**
- 登录时打开 (Launch at Login): Toggle → SMAppService
- 显示器 (Display): Dropdown → ScreenSelector, "自动" default picks notch screen

**行为 (Behavior):**
- 全屏时隐藏: Toggle, default ON
- 无活跃会话时自动隐藏: Toggle, default OFF
- 智能抑制: Toggle, default ON — subtitle: "Agent 所在终端标签页在前台时不自动展开面板"
- 鼠标离开时自动收起: Toggle, default ON
- 显示用量: Toggle, default ON — subtitle: "在刘海面板顶部显示 API 用量数据"
- 显示数值: Dropdown (已用量/剩余量/百分比)

**CLI Hooks:**
- List of supported agents with activation toggles:
  - Claude Code: status badge (已激活/未激活) + Toggle
  - Codex: status badge + Toggle
- Each toggle calls AgentProvider.installHook() / uninstallHook()
- "添加 Claude Code 分支..." button: opens file picker for custom Claude Code executable path, creates a variant provider
- Footer text: "启动时自动配置 Hooks。可通过开关控制各 CLI 的自动配置。"

**IDE 扩展:**
- Cursor row: detect extension install state
  - Not installed → "安装" button
  - Installed → "✅ 已安装" + "卸载" link
- Footer text: "安装扩展以精确跳转到 IDE 中的终端标签页。"

### Display Settings (显示)

**刘海 (Notch):**
- Live preview of current notch bar appearance
- Mode selection: two clickable cards
  - 简洁 (Simple): "给菜单栏图标让路"
  - 详细 (Detailed): "会话标题和状态一目了然" — default, blue border when selected

**面板 (Panel):**
- Live preview showing example panel content (code diff, user prompt, AI response)
- 内容字体大小: Dropdown (9pt, 10pt, 11pt (默认), 12pt, 13pt, 14pt)
- 完成卡片高度: Slider 60-180pt, default 90pt, with "默认" reset button
- 最大面板高度: Slider 300-800pt, default 560pt, with "默认" reset button

**Agents:**
- 显示代理活动详情: Toggle
- Preview showing subagent list when enabled: "⅄ Subagents (2)" with nested items

### Sound Settings (声音)

**Global:**
- 启用音效: Toggle, default ON
- 音量: Slider 0-100%, default 30%, with speaker icons at both ends

**会话 (Session)** — each row has ▶️ preview button + Toggle:
| Event | Subtitle | Default |
|-------|----------|---------|
| 会话开始 | 新的 Claude / Codex 会话 | ON |
| 任务完成 | AI 完成了本轮回复 | ON |
| 任务错误 | 工具失败或 API 错误 | ON |

**交互 (Interaction):**
| Event | Subtitle | Default |
|-------|----------|---------|
| 需要审批 | 等待权限审批或回答问题 | ON |
| 任务确认 | 你发送了一条消息 | OFF |

**系统 (System):**
| Event | Subtitle | Default |
|-------|----------|---------|
| 上下文限制 | 上下文窗口压缩中 | OFF |
| 连续提交检测 | 10 秒内发送了 3+ 条消息 | OFF |

**过滤 (Filter):**
- 自动检测探测会话: Toggle — "自动静音健康检查会话 (如 CodexBar ClaudeProbe)"

### Shortcut Settings (快捷键)

**修饰键 (Modifier):**
- Dropdown: Control (default) / Option / Command

**全局快捷键 (Global):**
- 切换面板: configurable, default ^G, with clear (⊗) button
- Subtitle: "随处呼出，↑↓ 导航，Enter 跳转"

**面板快捷键 (Panel)** — read-only display:
| Action | Keys |
|--------|------|
| 批准 (Approve) | Modifier + Y |
| 拒绝 (Reject) | Modifier + N |
| 始终允许 (Always allow) | Modifier + A |
| 自动批准权限 (Auto-approve) | Modifier + B |
| 跳转到终端 (Jump to terminal) | Modifier + T |
| 选择选项 (Select option) | Modifier + 1-9 |
| 提交多选 (Submit multi-select) | Modifier + Enter |
| 切换会话 (Switch session) | ↑ ↓ |
| 收起面板 (Collapse) | ESC |

Footer: "面板展开时生效。按住修饰键可在按钮上显示快捷键提示。"

### About Settings (关于)

Simplified to essentials:
- 🚪 退出 AgentIsland — red text button, calls `NSApplication.shared.terminate(nil)`

---

## Agent Integration

### Claude Code

**Hook installation:**
1. Write `agentisland-claude-hook.sh` to `~/.claude/hooks/`
2. Update `~/.claude/settings.json` to register hook for all events
3. Hook script: reads Claude Code's event JSON from stdin, injects `"agent_type": "claude_code"`, sends to `/tmp/agentisland.sock`

**Supported events:** SessionStart, SessionEnd, UserPromptSubmit, PreToolUse, PostToolUse, PermissionRequest, PreCompact, Stop, SubagentStop

**Usage service:** Reads Claude's cached OAuth token from Keychain, polls Anthropic API for usage quota. Shows used/remaining/percentage in usage bar.

**Conversation parsing:** Reads JSONL conversation files from `~/.claude/projects/<hash>/conversations/` for assistant message extraction and activity feed.

### Codex

**Hook installation:**
1. Write `agentisland-codex-hook.sh` to `~/.codex/hooks/`
2. Update Codex hooks configuration
3. Hook script: similar pattern — inject `"agent_type": "codex"`, send to socket

**Supported events:** SessionStart, PreToolUse, PostToolUse, UserPromptSubmit, Stop (Codex hooks mirror Claude Code's event structure)

**Usage service:** v1 shows session duration only. Future: integrate OpenAI API usage if available.

**Conversation parsing:** Read from Codex's conversation storage path.

### Hook Script Pattern

Both hook scripts follow the same pattern:

```bash
#!/bin/bash
# Read event JSON from stdin, inject agent_type, send to AgentIsland socket
EVENT_JSON=$(cat)
ENRICHED=$(echo "$EVENT_JSON" | /usr/bin/python3 -c "
import sys, json
event = json.load(sys.stdin)
event['agent_type'] = 'AGENT_TYPE_HERE'
print(json.dumps(event))
")
echo "$ENRICHED" | /usr/bin/nc -U /tmp/agentisland.sock 2>/dev/null
```

---

## Sound System

### Architecture

```swift
enum SoundEventType: String, CaseIterable {
    // Session events
    case sessionStart       // New agent session
    case taskComplete       // Agent finished response
    case taskError          // Tool failure or API error

    // Interaction events
    case needsApproval      // Permission request or question
    case taskConfirmation   // User sent a message

    // System events
    case contextLimit       // Context window compacting
    case rapidSubmit        // 3+ messages in 10 seconds
}

class SoundService {
    var isEnabled: Bool           // Global toggle
    var volume: Float             // 0.0 - 1.0
    var enabledEvents: Set<SoundEventType>  // Per-event toggles

    func play(_ event: SoundEventType, sessionId: String, isInteractive: Bool)
    func preview(_ event: SoundEventType)   // For settings preview button

    // Probe session detection
    var autoDetectProbes: Bool
    func isProbeSession(_ session: SessionData) -> Bool
}
```

### Probe Session Detection

Automatically mute sessions matching known health-check patterns:
- Session CWD or user prompt contains: "CodexBar", "ClaudeProbe", "healthcheck", "ping"
- Non-interactive sessions (interactive == false)

---

## Global Hotkey System

```swift
class GlobalHotkey {
    var modifierKey: ModifierKey  // .control (default), .option, .command

    // Global shortcuts (always active)
    var togglePanelKey: KeyCombo  // default: modifier + G

    // Panel shortcuts (active only when panel expanded)
    // These are fixed bindings, not configurable
    func registerPanelShortcuts()
    func unregisterPanelShortcuts()
}
```

Implementation: Use `CGEvent.tapCreate` for global event monitoring. Register/unregister panel shortcuts when panel expands/collapses.

Shortcut hint overlay: When modifier key is held down while panel is expanded, show keyboard shortcut labels on relevant buttons.

---

## IDE Extension: Cursor

### Purpose
Allow "Jump to Terminal" (^T) to activate the correct terminal tab in Cursor IDE where the agent is running.

### Implementation
1. **VS Code Extension** (`AgentIsland-Cursor/`):
   - Registers a command `agentisland.jumpToTerminal`
   - Accepts a terminal name or PID parameter
   - Finds and focuses the matching terminal tab

2. **Communication**: AgentIsland sends commands via `code` CLI:
   ```
   cursor --command agentisland.jumpToTerminal --args '{"pid": 12345}'
   ```

3. **Install/Uninstall**: Managed by `CursorExtensionManager.swift`:
   - Install: `cursor --install-extension /path/to/agentisland-cursor.vsix`
   - Uninstall: `cursor --uninstall-extension agentisland.cursor`
   - Status check: `cursor --list-extensions | grep agentisland`

---

## Ported Components from Notchi

These modules are ported with minimal changes:

| Module | Changes |
|--------|---------|
| SocketServer | Socket path → `/tmp/agentisland.sock` |
| NotchPanel | No changes, NSPanel subclass |
| NotchShape | No changes, bezier path geometry |
| GrassIslandView | No changes, grass tile + sprite positioning |
| SpriteSheetView | No changes, sprite sheet animation renderer |
| BobAnimation | No changes, bobbing/swaying helpers |
| ScreenSelector | No changes, display enumeration |
| NotchHitTestView | No changes, hit testing for mouse events |
| TerminalFocusDetector | No changes |
| KeychainManager | No changes |

---

## Testing Strategy

Unit tests for core services:
- **SocketServerTests**: Socket creation, event parsing, multi-client handling
- **StateMachineTests**: Event → state transitions for both agent types
- **SessionStoreTests**: Session lifecycle, multi-agent session isolation
- **HookInstallerTests**: Hook script installation/uninstallation/detection
- **SoundServiceTests**: Event routing, mute/unmute, probe detection

---

## Settings Storage

All settings stored in UserDefaults under `com.agentisland.app` suite:

| Key | Type | Default |
|-----|------|---------|
| launchAtLogin | Bool | false |
| selectedScreen | String? | nil (auto) |
| hideInFullscreen | Bool | true |
| autoHideNoSessions | Bool | false |
| smartSuppress | Bool | true |
| mouseLeaveCollapse | Bool | true |
| showUsage | Bool | true |
| usageDisplayMode | String | "used" |
| notchDisplayMode | String | "detailed" |
| contentFontSize | Int | 11 |
| completionCardHeight | Int | 90 |
| maxPanelHeight | Int | 560 |
| showSubagentDetails | Bool | false |
| soundEnabled | Bool | true |
| soundVolume | Float | 0.3 |
| enabledSoundEvents | [String] | all session + approval events |
| autoDetectProbes | Bool | false |
| modifierKey | String | "control" |
| togglePanelHotkey | String | "G" |
| enabledAgents | [String] | ["claude_code", "codex"] |
