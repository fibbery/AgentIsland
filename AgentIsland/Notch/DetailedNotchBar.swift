import SwiftUI

struct DetailedNotchBar: View {
    let sessions: [SessionData]
    let notchSize: CGSize

    private var sideWidth: CGFloat {
        max(0, notchSize.height - 12) + 24
    }

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: notchSize.width - 14)

            HStack(spacing: 8) {
                // Sprite from top session
                if let topSession = sessions.first {
                    SessionSpriteView(state: topSession.state, isSelected: true)
                        .frame(width: 24, height: 24)
                }

                // Status text
                Text(statusText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)

                Spacer()

                // Session count
                HStack(spacing: 2) {
                    Text("\(sessions.count)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.blue)
                    Text("sessions")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            .offset(x: 15)
            .frame(width: sideWidth)
        }
    }

    private var statusText: String {
        if sessions.isEmpty { return "" }
        let workingCount = sessions.filter { $0.state.task == .working }.count
        if workingCount > 0 { return "Working..." }
        let waitingCount = sessions.filter { $0.state.task == .waiting }.count
        if waitingCount > 0 { return "Waiting..." }
        return "Idle"
    }
}
