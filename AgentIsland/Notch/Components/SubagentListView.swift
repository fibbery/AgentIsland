import SwiftUI

struct SubagentItem: Identifiable {
    let id: String
    let description: String
    let isRunning: Bool
    let duration: String?
    let toolCalls: [String]
}

struct SubagentListView: View {
    let items: [SubagentItem]
    @State private var isExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            headerButton
            if isExpanded {
                subagentRows
            }
        }
        .padding(.vertical, 4)
    }

    private var headerButton: some View {
        Button(action: {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(TerminalColors.secondaryText)
                Text("Subagents (\(items.count))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .buttonStyle(.plain)
    }

    private var subagentRows: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(items) { item in
                SubagentRowView(item: item)
            }
        }
        .padding(.leading, 12)
    }
}

private struct SubagentRowView: View {
    let item: SubagentItem
    @State private var showTools = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(item.isRunning ? TerminalColors.iMessageBlue : TerminalColors.green)
                    .frame(width: 5, height: 5)

                Text(item.description)
                    .font(.system(size: 12))
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)

                Spacer()

                if let duration = item.duration {
                    Text(duration)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(TerminalColors.dimmedText)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard !item.toolCalls.isEmpty else { return }
                withAnimation(.easeInOut(duration: 0.15)) {
                    showTools.toggle()
                }
            }

            if showTools {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(item.toolCalls, id: \.self) { tool in
                        Text(tool)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(1)
                    }
                }
                .padding(.leading, 11)
            }
        }
        .padding(.vertical, 2)
    }
}
