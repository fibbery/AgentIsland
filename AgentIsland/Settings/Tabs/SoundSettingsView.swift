import SwiftUI

struct SoundSettingsView: View {
    // Global
    @State private var soundEnabled = AppSettings.soundEnabled
    @State private var soundVolume = Double(AppSettings.soundVolume)

    // Per-event toggles
    @State private var enabledSoundEvents = AppSettings.enabledSoundEvents

    // Probe detection
    @State private var autoDetectProbes = AppSettings.autoDetectProbes

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                globalSection
                sessionSection
                interactionSection
                systemSection
                filterSection
            }
            .padding(24)
        }
    }

    // MARK: - Global Section

    private var globalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "全局")

            VStack(spacing: 0) {
                SettingsRowView(icon: "speaker.wave.2", title: "启用音效") {
                    ToggleSwitch(isOn: $soundEnabled)
                        .onChange(of: soundEnabled) { _, newValue in
                            AppSettings.soundEnabled = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)

                Divider().background(Color.white.opacity(0.08))

                // Volume slider
                HStack(spacing: 10) {
                    Image(systemName: "speaker.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, alignment: .center)

                    Slider(value: $soundVolume, in: 0...1, step: 0.01)
                        .onChange(of: soundVolume) { _, newValue in
                            AppSettings.soundVolume = Float(newValue)
                        }

                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    Text("\(Int(soundVolume * 100))%")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, alignment: .trailing)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Session Section

    private var sessionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "会话")

            VStack(spacing: 0) {
                soundEventRow(.sessionStart)

                Divider().background(Color.white.opacity(0.08))

                soundEventRow(.taskComplete)

                Divider().background(Color.white.opacity(0.08))

                soundEventRow(.taskError)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Interaction Section

    private var interactionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "交互")

            VStack(spacing: 0) {
                soundEventRow(.needsApproval)

                Divider().background(Color.white.opacity(0.08))

                soundEventRow(.taskConfirmation)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - System Section

    private var systemSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "系统")

            VStack(spacing: 0) {
                soundEventRow(.contextLimit)

                Divider().background(Color.white.opacity(0.08))

                soundEventRow(.rapidSubmit)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Filter Section

    private var filterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "过滤")

            VStack(spacing: 0) {
                SettingsRowView(
                    icon: "waveform.badge.magnifyingglass",
                    title: "自动检测探测会话",
                    subtitle: "自动静音健康检查会话 (如 CodexBar ClaudeProbe)"
                ) {
                    ToggleSwitch(isOn: $autoDetectProbes)
                        .onChange(of: autoDetectProbes) { _, newValue in
                            AppSettings.autoDetectProbes = newValue
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
    }

    // MARK: - Sound Event Row

    private func soundEventRow(_ eventType: SoundEventType) -> some View {
        HStack(spacing: 12) {
            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(eventType.displayName)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Text(eventType.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Play preview button
            Button {
                SoundService.shared.previewSound(AppSettings.notificationSound)
            } label: {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .buttonStyle(.plain)

            // Toggle
            ToggleSwitch(
                isOn: Binding<Bool>(
                    get: { enabledSoundEvents.contains(eventType.rawValue) },
                    set: { newValue in
                        if newValue {
                            enabledSoundEvents.insert(eventType.rawValue)
                        } else {
                            enabledSoundEvents.remove(eventType.rawValue)
                        }
                        AppSettings.enabledSoundEvents = enabledSoundEvents
                    }
                )
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}
