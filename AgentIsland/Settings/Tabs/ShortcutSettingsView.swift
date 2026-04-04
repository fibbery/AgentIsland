import SwiftUI

struct ShortcutSettingsView: View {
    @State private var modifierKey = AppSettings.modifierKey
    @State private var togglePanelHotkey = AppSettings.togglePanelHotkey

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                modifierSection
                globalShortcutSection
                panelShortcutSection
                footerText
            }
            .padding(24)
        }
    }

    // MARK: - Modifier Key Section

    private var modifierSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "修饰键")

            VStack(spacing: 0) {
                SettingsRowView(icon: "command", title: "修饰键") {
                    modifierKeyPicker
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    private var modifierKeyPicker: some View {
        Menu {
            Button {
                modifierKey = "control"
                AppSettings.modifierKey = "control"
            } label: {
                HStack {
                    Text("Control (^)")
                    if modifierKey == "control" {
                        Image(systemName: "checkmark")
                    }
                }
            }

            Button {
                modifierKey = "option"
                AppSettings.modifierKey = "option"
            } label: {
                HStack {
                    Text("Option (\u{2325})")
                    if modifierKey == "option" {
                        Image(systemName: "checkmark")
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(modifierKey == "control" ? "Control (^)" : "Option (\u{2325})")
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

    // MARK: - Global Shortcut Section

    private var globalShortcutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "全局快捷键")

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.expand.vertical")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, alignment: .center)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("切换面板")
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)
                        Text("随处呼出，\u{2191}\u{2193} 导航，Enter 跳转")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // Current hotkey display
                    HStack(spacing: 4) {
                        keyCap(modifierSymbol)
                        keyCap(togglePanelHotkey)
                    }

                    // Clear button
                    Button {
                        togglePanelHotkey = ""
                        AppSettings.togglePanelHotkey = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(.white.opacity(0.3))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Panel Shortcut Section

    private var panelShortcutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "面板快捷键")

            VStack(spacing: 0) {
                shortcutDisplayRow(action: "批准", keys: [modifierSymbol, "Y"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "拒绝", keys: [modifierSymbol, "N"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "始终允许", keys: [modifierSymbol, "A"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "自动批准权限", keys: [modifierSymbol, "B"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "跳转到终端", keys: [modifierSymbol, "T"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "选择选项", keys: [modifierSymbol, "1-9"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "提交多选", keys: [modifierSymbol, "\u{21B5}"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "切换会话", keys: ["\u{2191}", "\u{2193}"])

                Divider().background(Color.white.opacity(0.08))

                shortcutDisplayRow(action: "收起面板", keys: ["ESC"])
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Footer

    private var footerText: some View {
        Text("面板展开时生效。按住修饰键可在按钮上显示快捷键提示。")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    // MARK: - Helpers

    private var modifierSymbol: String {
        modifierKey == "control" ? "^" : "\u{2325}"
    }

    private func shortcutDisplayRow(action: String, keys: [String]) -> some View {
        HStack(spacing: 12) {
            Text(action)
                .font(.system(size: 13))
                .foregroundStyle(.primary)

            Spacer()

            HStack(spacing: 4) {
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    keyCap(key)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.white.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
            )
    }
}
