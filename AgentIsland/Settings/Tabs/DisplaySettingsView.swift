import SwiftUI

struct DisplaySettingsView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("显示")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Display settings will appear here.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
