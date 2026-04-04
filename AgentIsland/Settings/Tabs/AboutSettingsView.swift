import SwiftUI

struct AboutSettingsView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("关于")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("About information will appear here.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
