import SwiftUI

struct UsageBarView: View {
    let usage: UsageData?
    let isLoading: Bool
    let error: String?
    let statusMessage: String?
    let isStale: Bool
    let recoveryAction: String?
    var compact: Bool = false
    var sessionDuration: String? = nil
    var isEnabled: Bool = AppSettings.isUsageEnabled
    var onConnect: (() -> Void)?
    var onRetry: (() -> Void)?

    private var effectivePercentage: Int {
        guard let usage else { return 0 }
        let pct = Int((usage.percentage * 100).rounded())
        return max(0, min(100, pct))
    }

    private var usageColor: Color {
        guard usage != nil else { return TerminalColors.dimmedText }
        if isStale { return TerminalColors.dimmedText }
        switch effectivePercentage {
        case ..<50: return TerminalColors.green
        case ..<80: return TerminalColors.amber
        default: return TerminalColors.red
        }
    }

    private var shouldShowConnectPlaceholder: Bool {
        !isEnabled
            && usage == nil
            && !isLoading
            && error == nil
            && statusMessage == nil
            && !isStale
            && recoveryAction == nil
    }

    private var shouldAllowTapAction: Bool {
        switch recoveryAction {
        case "reconnect", "waitForClaudeCode":
            return true
        case "retry":
            return usage == nil
        default:
            return false
        }
    }

    private var actionHint: String? {
        switch recoveryAction {
        case "retry":
            return "(tap to retry)"
        default:
            return nil
        }
    }

    var body: some View {
        if let sessionDuration, usage == nil, !isLoading, error == nil {
            // Codex sessions or sessions without usage: show duration
            durationView(sessionDuration)
        } else if shouldShowConnectPlaceholder {
            Button(action: { onConnect?() }) {
                HStack(spacing: 4) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 10))
                    Text("Tap to show usage")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(TerminalColors.dimmedText)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.top, 3)
            .padding(.leading, 2)
            .padding(.bottom, -7)
        } else {
            connectedView
        }
    }

    private func durationView(_ duration: String) -> some View {
        HStack {
            Text("Session: \(duration)")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(TerminalColors.secondaryText)
            Spacer()
        }
        .padding(.top, compact ? 0 : 5)
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if let error, usage == nil {
                    HStack(spacing: 4) {
                        Text(error)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(TerminalColors.dimmedText)
                        if let actionHint {
                            Text(actionHint)
                                .font(.system(size: 10))
                                .foregroundColor(TerminalColors.dimmedText)
                        }
                    }
                } else if let usage, let resetTime = formattedResetTime(usage) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("Resets in \(resetTime)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(TerminalColors.secondaryText)
                            .lineLimit(1)
                        if let statusMessage {
                            Text("* \(statusMessage)")
                                .font(.system(size: 9))
                                .foregroundColor(TerminalColors.dimmedText)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                } else if let statusMessage, usage != nil {
                    Text(statusMessage)
                        .font(.system(size: 10))
                        .foregroundColor(TerminalColors.dimmedText)
                } else {
                    Text("Usage")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(TerminalColors.secondaryText)
                }
                Spacer()
                if isLoading {
                    ProgressView()
                        .controlSize(.mini)
                } else if usage != nil {
                    Text("\(effectivePercentage)%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(usageColor)
                }
            }

            progressBar
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard shouldAllowTapAction else { return }
            switch recoveryAction {
            case "retry":
                onRetry?()
            case "reconnect", "waitForClaudeCode":
                onConnect?()
            default:
                break
            }
        }
        .padding(.top, compact ? 0 : 5)
    }

    private var progressBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(TerminalColors.subtleBackground)

                if usage != nil {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(usageColor)
                        .frame(width: geometry.size.width * Double(effectivePercentage) / 100)
                }
            }
        }
        .frame(height: 4)
    }

    private func formattedResetTime(_ usage: UsageData) -> String? {
        guard let resetDate = usage.resetDate else { return nil }
        let remaining = resetDate.timeIntervalSinceNow
        guard remaining > 0 else { return nil }

        let hours = Int(remaining) / 3600
        let minutes = (Int(remaining) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
