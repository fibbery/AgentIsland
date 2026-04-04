import SwiftUI

struct SimpleNotchBar: View {
    let sessions: [SessionData]
    let notchSize: CGSize

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: notchSize.width - 14)

            if !sessions.isEmpty {
                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text("\(sessions.count)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                }
                .offset(x: 15)
            }
        }
    }

    private var statusColor: Color {
        // green if any working, blue if idle
        sessions.contains { $0.state.task == .working } ? .green : .blue
    }
}
