import SwiftUI

struct ShortcutSettingsView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("快捷键")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Shortcut settings will appear here.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
