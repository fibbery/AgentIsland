import SwiftUI

struct SoundSettingsView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("声音")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Sound settings will appear here.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
