import SwiftUI

struct DisplaySettingsView: View {
    // Notch display mode
    @State private var notchDisplayMode = AppSettings.notchDisplayMode

    // Panel settings
    @State private var contentFontSize = AppSettings.contentFontSize
    @State private var completionCardHeight = Double(AppSettings.completionCardHeight)
    @State private var maxPanelHeight = Double(AppSettings.maxPanelHeight)

    // Agents
    @State private var showSubagentDetails = AppSettings.showSubagentDetails

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                notchSection
                panelSection
                agentsSection
            }
            .padding(24)
        }
    }

    // MARK: - Notch Section

    private var notchSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "刘海 (Notch)")

            VStack(spacing: 12) {
                // Live preview
                notchPreview
                    .padding(.horizontal, 12)
                    .padding(.top, 8)

                Divider().background(Color.white.opacity(0.08))

                // Mode selection cards
                HStack(spacing: 12) {
                    modeCard(
                        mode: "simple",
                        title: "简洁",
                        subtitle: "给菜单栏图标让路",
                        isCompact: true
                    )
                    modeCard(
                        mode: "detailed",
                        title: "详细",
                        subtitle: "会话标题和状态一目了然",
                        isCompact: false
                    )
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    private var notchPreview: some View {
        HStack(spacing: 0) {
            Spacer()
            ZStack {
                // Notch bar background
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)
                    .frame(
                        width: notchDisplayMode == "simple" ? 180 : 280,
                        height: 36
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                    )

                // Content inside the notch bar
                HStack(spacing: 6) {
                    // Sprite icon placeholder
                    Circle()
                        .fill(Color.green.opacity(0.8))
                        .frame(width: 10, height: 10)

                    Circle()
                        .fill(Color.blue.opacity(0.8))
                        .frame(width: 10, height: 10)

                    if notchDisplayMode == "detailed" {
                        Text("claude-session")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)

                        Spacer()

                        Text("working...")
                            .font(.system(size: 8))
                            .foregroundStyle(.green.opacity(0.8))
                    }
                }
                .padding(.horizontal, 12)
                .frame(
                    width: notchDisplayMode == "simple" ? 180 : 280,
                    height: 36
                )
            }
            Spacer()
        }
        .animation(.easeInOut(duration: 0.3), value: notchDisplayMode)
    }

    private func modeCard(mode: String, title: String, subtitle: String, isCompact: Bool) -> some View {
        let isSelected = notchDisplayMode == mode

        return Button {
            notchDisplayMode = mode
            AppSettings.notchDisplayMode = mode
        } label: {
            VStack(spacing: 8) {
                // Mini icon preview
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green.opacity(0.6))
                        .frame(width: 8, height: 8)
                    Circle()
                        .fill(Color.blue.opacity(0.6))
                        .frame(width: 8, height: 8)
                    if !isCompact {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(0.2))
                            .frame(width: 30, height: 6)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.3))
                .cornerRadius(6)

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(Color.white.opacity(0.04))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        isSelected ? Color.blue : Color.white.opacity(0.1),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Panel Section

    private var panelSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "面板 (Panel)")

            VStack(spacing: 0) {
                // Live preview
                panelPreview
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                Divider().background(Color.white.opacity(0.08))

                // Content font size
                SettingsRowView(icon: "textformat.size", title: "内容字体大小") {
                    fontSizePicker
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                // Completion card height
                VStack(spacing: 4) {
                    SettingsRowView(icon: "rectangle.expand.vertical", title: "完成卡片高度") {
                        HStack(spacing: 8) {
                            Text("\(Int(completionCardHeight))")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, alignment: .trailing)
                            resetButton(defaultValue: 90) {
                                completionCardHeight = 90
                                AppSettings.completionCardHeight = 90
                            }
                        }
                    }
                    .padding(.horizontal, 12)

                    Slider(value: $completionCardHeight, in: 60...180, step: 1)
                        .onChange(of: completionCardHeight) { _, newValue in
                            AppSettings.completionCardHeight = Int(newValue)
                        }
                        .padding(.horizontal, 12)
                }
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                // Max panel height
                VStack(spacing: 4) {
                    SettingsRowView(icon: "arrow.up.and.down", title: "最大面板高度") {
                        HStack(spacing: 8) {
                            Text("\(Int(maxPanelHeight))")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, alignment: .trailing)
                            resetButton(defaultValue: 560) {
                                maxPanelHeight = 560
                                AppSettings.maxPanelHeight = 560
                            }
                        }
                    }
                    .padding(.horizontal, 12)

                    Slider(value: $maxPanelHeight, in: 300...800, step: 1)
                        .onChange(of: maxPanelHeight) { _, newValue in
                            AppSettings.maxPanelHeight = Int(newValue)
                        }
                        .padding(.horizontal, 12)
                }
                .padding(.vertical, 4)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    private var panelPreview: some View {
        VStack(spacing: 0) {
            // Simulated panel header
            HStack {
                Circle()
                    .fill(Color.green.opacity(0.7))
                    .frame(width: 8, height: 8)
                Text("claude-project")
                    .font(.system(size: CGFloat(contentFontSize) * 0.9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Text("idle")
                    .font(.system(size: CGFloat(contentFontSize) * 0.8))
                    .foregroundStyle(.green.opacity(0.7))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.04))

            // Simulated content
            VStack(alignment: .leading, spacing: 4) {
                Text("Completed: Update login flow")
                    .font(.system(size: CGFloat(contentFontSize)))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                Text("3 files changed, 42 insertions")
                    .font(.system(size: CGFloat(contentFontSize) * 0.85))
                    .foregroundStyle(.white.opacity(0.4))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(Color.black.opacity(0.3))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var fontSizePicker: some View {
        Menu {
            ForEach(9...14, id: \.self) { size in
                Button {
                    contentFontSize = size
                    AppSettings.contentFontSize = size
                } label: {
                    HStack {
                        Text("\(size) pt")
                        if contentFontSize == size {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text("\(contentFontSize) pt")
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

    private func resetButton(defaultValue _: Int, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Text("默认")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.06))
                .cornerRadius(4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Agents Section

    private var agentsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Agents")

            VStack(spacing: 0) {
                SettingsRowView(
                    icon: "person.2",
                    title: "显示代理活动详情",
                    subtitle: "展开时显示子代理的执行状态"
                ) {
                    ToggleSwitch(isOn: $showSubagentDetails)
                        .onChange(of: showSubagentDetails) { _, newValue in
                            AppSettings.showSubagentDetails = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                if showSubagentDetails {
                    Divider().background(Color.white.opacity(0.08))

                    // Example subagent list preview
                    VStack(alignment: .leading, spacing: 6) {
                        Text("预览")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        subagentRow(name: "Agent-1", status: "running", color: .green)
                        subagentRow(name: "Agent-2", status: "waiting", color: .orange)
                        subagentRow(name: "Agent-3", status: "completed", color: .blue)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
            .animation(.easeInOut(duration: 0.2), value: showSubagentDetails)
        }
    }

    private func subagentRow(name: String, status: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color.opacity(0.8))
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text(status)
                .font(.system(size: 10))
                .foregroundStyle(color.opacity(0.8))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.02))
        .cornerRadius(4)
    }
}
