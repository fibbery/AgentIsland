import Foundation

enum SoundCategory: String, CaseIterable {
    case session = "会话"
    case interaction = "交互"
    case system = "系统"
}

enum SoundEventType: String, CaseIterable, Codable {
    case sessionStart
    case taskComplete
    case taskError
    case needsApproval
    case taskConfirmation
    case contextLimit
    case rapidSubmit

    var displayName: String {
        switch self {
        case .sessionStart:     return "会话开始"
        case .taskComplete:     return "任务完成"
        case .taskError:        return "任务出错"
        case .needsApproval:    return "需要审批"
        case .taskConfirmation: return "任务确认"
        case .contextLimit:     return "上下文临近上限"
        case .rapidSubmit:      return "快速提交"
        }
    }

    var subtitle: String {
        switch self {
        case .sessionStart:     return "新的 Agent 会话已启动"
        case .taskComplete:     return "Agent 已完成当前任务"
        case .taskError:        return "Agent 执行中遇到错误"
        case .needsApproval:    return "Agent 需要你的授权"
        case .taskConfirmation: return "任务执行结果确认"
        case .contextLimit:     return "上下文窗口即将耗尽"
        case .rapidSubmit:      return "连续快速提交提示"
        }
    }

    var defaultEnabled: Bool {
        switch self {
        case .sessionStart:     return false
        case .taskComplete:     return true
        case .taskError:        return true
        case .needsApproval:    return true
        case .taskConfirmation: return false
        case .contextLimit:     return true
        case .rapidSubmit:      return false
        }
    }

    var category: SoundCategory {
        switch self {
        case .sessionStart, .taskComplete, .taskError:
            return .session
        case .needsApproval, .taskConfirmation:
            return .interaction
        case .contextLimit, .rapidSubmit:
            return .system
        }
    }
}
