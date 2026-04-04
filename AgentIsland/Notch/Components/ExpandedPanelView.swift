import SwiftUI

/// Placeholder for the expanded panel content (Task 14).
/// Shows session activity, settings, and usage information
/// when the notch panel is expanded.
struct ExpandedPanelView: View {
    var sessionStore: SessionStore
    var showingSettings: Binding<Bool>
    var showingSessionActivity: Binding<Bool>
    var isActivityCollapsed: Binding<Bool>

    var body: some View {
        VStack {
            Text("Expanded Panel")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(TerminalColors.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
