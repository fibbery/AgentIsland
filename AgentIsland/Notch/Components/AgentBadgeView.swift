import SwiftUI

struct AgentBadgeView: View {
    let agentType: AgentType

    var body: some View {
        Text(agentType.displayName)
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(agentType.badgeColor)
            .cornerRadius(4)
    }
}
