import SwiftUI

struct AboutSettingsView: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // App icon placeholder
            Image(systemName: "island")
                .font(.system(size: 48))
                .foregroundStyle(.blue.opacity(0.8))

            // App name
            Text("AgentIsland")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.primary)

            // Version
            Text(versionString)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Spacer()

            // Quit button
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                    Text("退出 AgentIsland")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.8))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)

            Spacer()
                .frame(height: 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private var versionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(version) (\(build))"
    }
}
