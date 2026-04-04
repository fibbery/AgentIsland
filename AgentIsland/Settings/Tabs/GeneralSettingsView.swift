import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @ObservedObject private var screenSelector = ScreenSelector.shared

    // Behavior toggles
    @State private var hideInFullscreen = AppSettings.hideInFullscreen
    @State private var autoHideNoSessions = AppSettings.autoHideNoSessions
    @State private var smartSuppress = AppSettings.smartSuppress
    @State private var mouseLeaveCollapse = AppSettings.mouseLeaveCollapse
    @State private var showUsage = AppSettings.showUsage
    @State private var usageDisplayMode = AppSettings.usageDisplayMode

    // Hook states – keyed by agent type raw value
    @State private var hookStates: [String: Bool] = [:]

    // Cursor extension
    @State private var cursorInstalled = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                systemSection
                behaviorSection
                cliHooksSection
                ideExtensionSection
            }
            .padding(24)
        }
        .onAppear {
            refreshHookStates()
            checkCursorExtension()
        }
    }

    // MARK: - System Section

    private var systemSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "系统")

            VStack(spacing: 0) {
                SettingsRowView(icon: "power", title: "登录时打开") {
                    ToggleSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, newValue in
                            toggleLaunchAtLogin(newValue)
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(icon: "display", title: "显示器") {
                    screenPicker
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Screen Picker

    private var screenPicker: some View {
        Menu {
            Button {
                screenSelector.selectAutomatic()
            } label: {
                HStack {
                    Text("自动")
                    if screenSelector.selectionMode == .automatic {
                        Image(systemName: "checkmark")
                    }
                }
            }

            Divider()

            ForEach(screenSelector.availableScreens, id: \.self) { screen in
                Button {
                    screenSelector.selectScreen(screen)
                } label: {
                    HStack {
                        Text(screen.localizedName)
                        if screenSelector.selectionMode == .specificScreen,
                           screenSelector.isSelected(screen) {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(currentScreenName)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.08))
            .cornerRadius(6)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private var currentScreenName: String {
        switch screenSelector.selectionMode {
        case .automatic:
            return "自动"
        case .specificScreen:
            return screenSelector.selectedScreen?.localizedName ?? "自动"
        }
    }

    // MARK: - Behavior Section

    private var behaviorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "行为")

            VStack(spacing: 0) {
                SettingsRowView(icon: "rectangle.inset.filled", title: "全屏时隐藏") {
                    ToggleSwitch(isOn: $hideInFullscreen)
                        .onChange(of: hideInFullscreen) { _, newValue in
                            AppSettings.hideInFullscreen = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(icon: "eye.slash", title: "无活跃会话时自动隐藏") {
                    ToggleSwitch(isOn: $autoHideNoSessions)
                        .onChange(of: autoHideNoSessions) { _, newValue in
                            AppSettings.autoHideNoSessions = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(
                    icon: "brain",
                    title: "智能抑制",
                    subtitle: "Agent 所在终端标签页在前台时不自动展开面板"
                ) {
                    ToggleSwitch(isOn: $smartSuppress)
                        .onChange(of: smartSuppress) { _, newValue in
                            AppSettings.smartSuppress = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(icon: "rectangle.portrait.and.arrow.right", title: "鼠标离开时自动收起") {
                    ToggleSwitch(isOn: $mouseLeaveCollapse)
                        .onChange(of: mouseLeaveCollapse) { _, newValue in
                            AppSettings.mouseLeaveCollapse = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(
                    icon: "chart.bar",
                    title: "显示用量",
                    subtitle: "在刘海面板顶部显示 API 用量数据"
                ) {
                    ToggleSwitch(isOn: $showUsage)
                        .onChange(of: showUsage) { _, newValue in
                            AppSettings.showUsage = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                SettingsRowView(icon: "number", title: "显示数值") {
                    usageModePicker
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Usage Mode Picker

    private var usageModePicker: some View {
        Menu {
            ForEach(UsageDisplayOption.allCases) { option in
                Button {
                    usageDisplayMode = option.rawValue
                    AppSettings.usageDisplayMode = option.rawValue
                } label: {
                    HStack {
                        Text(option.label)
                        if usageDisplayMode == option.rawValue {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(UsageDisplayOption(rawValue: usageDisplayMode)?.label ?? "已用量")
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.08))
            .cornerRadius(6)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    // MARK: - CLI Hooks Section

    private var cliHooksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "CLI Hooks")

            VStack(spacing: 0) {
                let providers = AgentRegistry.shared.allProviders()
                ForEach(Array(providers.enumerated()), id: \.element.agentType) { index, provider in
                    if index > 0 {
                        Divider().background(Color.white.opacity(0.08))
                    }
                    hookRow(for: provider)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                }

                if providers.isEmpty {
                    Text("暂无已注册的 Agent")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                }
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)

            Text("启动时自动配置 Hooks。可通过开关控制各 CLI 的自动配置。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func hookRow(for provider: AgentProvider) -> some View {
        let key = provider.agentType.rawValue
        let installed = hookStates[key] ?? provider.isHookInstalled

        return HStack(spacing: 12) {
            Text(provider.displayName)
                .font(.system(size: 13))
                .foregroundStyle(.primary)

            statusBadge(active: installed)

            Spacer()

            ToggleSwitch(
                isOn: Binding<Bool>(
                    get: { hookStates[key] ?? provider.isHookInstalled },
                    set: { newValue in
                        toggleHook(for: provider, enabled: newValue)
                    }
                )
            )
        }
        .padding(.vertical, 4)
    }

    // MARK: - IDE Extension Section

    private var ideExtensionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "IDE 扩展")

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("Cursor")
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)

                    statusBadge(active: cursorInstalled)

                    Spacer()

                    Button {
                        if cursorInstalled {
                            // Placeholder uninstall
                            cursorInstalled = false
                        } else {
                            // Placeholder install
                            cursorInstalled = checkCursorCLIExists()
                        }
                    } label: {
                        Text(cursorInstalled ? "卸载" : "安装")
                            .font(.system(size: 12))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)

            Text("安装扩展以精确跳转到 IDE 中的终端标签页。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Shared Components

    private func statusBadge(active: Bool) -> some View {
        Text(active ? "已激活" : "未激活")
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(active ? Color.green : Color.red.opacity(0.8))
            .cornerRadius(4)
    }

    // MARK: - Actions

    private func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Revert on failure
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func toggleHook(for provider: AgentProvider, enabled: Bool) {
        let key = provider.agentType.rawValue
        if enabled {
            do {
                try provider.installHook()
                hookStates[key] = true
                // Add to enabled agents list if not present
                var agents = AppSettings.enabledAgents
                if !agents.contains(key) {
                    agents.append(key)
                    AppSettings.enabledAgents = agents
                }
            } catch {
                hookStates[key] = false
            }
        } else {
            provider.uninstallHook()
            hookStates[key] = false
            // Remove from enabled agents list
            var agents = AppSettings.enabledAgents
            agents.removeAll { $0 == key }
            AppSettings.enabledAgents = agents
        }
    }

    private func refreshHookStates() {
        for provider in AgentRegistry.shared.allProviders() {
            hookStates[provider.agentType.rawValue] = provider.isHookInstalled
        }
    }

    private func checkCursorExtension() {
        cursorInstalled = checkCursorCLIExists()
    }

    private func checkCursorCLIExists() -> Bool {
        FileManager.default.fileExists(atPath: "/usr/local/bin/cursor")
            || FileManager.default.fileExists(atPath: "/opt/homebrew/bin/cursor")
            || FileManager.default.fileExists(
                atPath: NSString("~/.local/bin/cursor").expandingTildeInPath
            )
    }
}

// MARK: - Usage Display Option

private enum UsageDisplayOption: String, CaseIterable, Identifiable {
    case used
    case remaining
    case percentage

    var id: String { rawValue }

    var label: String {
        switch self {
        case .used: return "已用量"
        case .remaining: return "剩余量"
        case .percentage: return "百分比"
        }
    }
}
