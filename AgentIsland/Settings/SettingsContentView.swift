import SwiftUI

struct SettingsContentView: View {
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        NavigationSplitView {
            SettingsSidebarView(selectedTab: $selectedTab)
        } detail: {
            selectedTab.detailView
        }
        .frame(minWidth: 680, minHeight: 480)
    }
}

// MARK: - Settings Tab

enum SettingsTab: String, CaseIterable, Sendable {
    case general = "通用"
    case display = "显示"
    case sound = "声音"
    case shortcuts = "快捷键"
    case about = "关于"

    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .display: return "textformat.size"
        case .sound: return "speaker.wave.2.fill"
        case .shortcuts: return "keyboard.fill"
        case .about: return "info.circle.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .general: return .gray
        case .display: return .blue
        case .sound: return .green
        case .shortcuts: return .pink
        case .about: return .blue
        }
    }

    var section: SettingsSection {
        switch self {
        case .general, .display, .sound:
            return .main
        case .shortcuts:
            return .advanced
        case .about:
            return .app
        }
    }

    @ViewBuilder var detailView: some View {
        switch self {
        case .general:
            GeneralSettingsView()
        case .display:
            DisplaySettingsView()
        case .sound:
            SoundSettingsView()
        case .shortcuts:
            ShortcutSettingsView()
        case .about:
            AboutSettingsView()
        }
    }
}

// MARK: - Settings Section

enum SettingsSection: String, CaseIterable, Sendable {
    case main
    case advanced
    case app

    var displayName: String {
        switch self {
        case .main: return ""
        case .advanced: return "高级"
        case .app: return "AgentIsland"
        }
    }

    var tabs: [SettingsTab] {
        SettingsTab.allCases.filter { $0.section == self }
    }
}
