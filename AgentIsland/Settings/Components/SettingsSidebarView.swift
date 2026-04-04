import SwiftUI

struct SettingsSidebarView: View {
    @Binding var selectedTab: SettingsTab

    var body: some View {
        List(selection: $selectedTab) {
            ForEach(SettingsSection.allCases, id: \.self) { section in
                Section {
                    ForEach(section.tabs, id: \.self) { tab in
                        sidebarRow(for: tab)
                            .tag(tab)
                    }
                } header: {
                    if !section.displayName.isEmpty {
                        Text(section.displayName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4))
                            .textCase(.none)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 200, idealWidth: 220)
    }

    @ViewBuilder
    private func sidebarRow(for tab: SettingsTab) -> some View {
        Label {
            Text(tab.rawValue)
                .font(.system(size: 13))
        } icon: {
            Image(systemName: tab.icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(tab.iconColor.gradient)
                )
        }
    }
}
