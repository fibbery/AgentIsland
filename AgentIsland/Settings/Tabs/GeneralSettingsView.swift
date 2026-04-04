import SwiftUI

struct GeneralSettingsView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("通用")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("General settings will appear here.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
