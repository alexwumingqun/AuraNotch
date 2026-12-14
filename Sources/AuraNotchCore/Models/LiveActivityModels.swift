import Foundation

/// Represents an external developer or AI agent Live Activity displayed directly inside the MacBook Notch
/// (e.g. Codex CLI task, Xcode/Swift build, test runner, or custom terminal script via `auranotch://`).
public struct LiveTaskActivity: Identifiable, Equatable, Codable, Sendable {
    public enum TaskState: String, Codable, Sendable {
        case running
        case success
        case failure

        public var defaultAccentHex: String {
            switch self {
            case .running: return "#38BDF8"
            case .success: return "#10B981"
            case .failure: return "#EF4444"
            }
        }

        public var defaultSymbol: String {
            switch self {
            case .running: return "terminal.fill"
            case .success: return "checkmark.seal.fill"
            case .failure: return "xmark.octagon.fill"
            }
        }
    }

    public var id: String
    public var title: String
    public var subtitle: String
    /// Normalized `0.0...1.0` progress, or `nil` for an indeterminate live running indicator.
    public var progress: Double?
    public var state: TaskState
    public var accentHex: String
    public var sfSymbol: String
    public var updatedAt: Date

    public init(
        id: String,
        title: String,
        subtitle: String = "",
        progress: Double? = nil,
        state: TaskState = .running,
        accentHex: String? = nil,
        sfSymbol: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.progress = progress.map { min(max($0, 0.0), 1.0) }
        self.state = state
        self.accentHex = accentHex ?? state.defaultAccentHex
        self.sfSymbol = sfSymbol ?? state.defaultSymbol
        self.updatedAt = updatedAt
    }
}

public enum PomodoroURLAction: String, Equatable, Sendable {
    case start
    case pause
    case reset
}

public enum NotchURLCommand: Equatable, Sendable {
    case notify(title: String, subtitle: String, accentHex: String, sfSymbol: String)
    case progress(LiveTaskActivity)
    case clearProgress(id: String?)
    case pomodoro(action: PomodoroURLAction, minutes: Int?, taskTitle: String?)
    case ask(prompt: String)
}

/// Pure, zero-dependency parser for the `auranotch://` Live Activity & automation URL scheme.
///
/// Examples:
/// - `auranotch://notify?title=Build%20Passed&subtitle=9/9%20tests&accent=%2310B981&icon=checkmark.seal.fill`
/// - `auranotch://progress?id=codex&title=Codex%20Refactor&percent=65&subtitle=Updating%20tests&state=running`
/// - `auranotch://clear-progress?id=codex`
/// - `auranotch://pomodoro?action=start&minutes=25&task=Ship%20v1.1.0`
/// - `auranotch://ask?prompt=Summarize%20this%20build%20log`
public struct NotchURLCommandParser: Sendable {
    public static let scheme = "auranotch"

    public static func parse(_ url: URL) -> NotchURLCommand? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == scheme,
              let rawHost = components.host?.lowercased(),
              !rawHost.isEmpty else {
            return nil
        }

        var params: [String: String] = [:]
        for item in components.queryItems ?? [] {
            if let value = item.value {
                params[item.name.lowercased()] = value.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        switch rawHost {
        case "notify":
            let title = params["title"] ?? ""
            guard !title.isEmpty else { return nil }
            let subtitle = params["subtitle"] ?? ""
            let accent = sanitizeHexColor(params["accent"]) ?? "#38BDF8"
            let icon = (params["icon"]?.isEmpty == false) ? params["icon"]! : "sparkles"
            return .notify(title: title, subtitle: subtitle, accentHex: accent, sfSymbol: icon)

        case "progress":
            let title = params["title"] ?? ""
            guard !title.isEmpty else { return nil }
            let id = (params["id"]?.isEmpty == false) ? params["id"]! : "default"
            let subtitle = params["subtitle"] ?? ""
            let state = LiveTaskActivity.TaskState(rawValue: (params["state"] ?? "running").lowercased()) ?? .running
            let progress: Double?
            if let pctStr = params["percent"], let pct = Double(pctStr) {
                progress = min(max(pct / 100.0, 0.0), 1.0)
            } else if state == .success {
                progress = 1.0
            } else {
                progress = nil
            }
            let accent = sanitizeHexColor(params["accent"])
            let icon = (params["icon"]?.isEmpty == false) ? params["icon"] : nil
            return .progress(
                LiveTaskActivity(
                    id: id,
                    title: title,
                    subtitle: subtitle,
                    progress: progress,
                    state: state,
                    accentHex: accent,
                    sfSymbol: icon
                )
            )

        case "clear-progress", "clear":
            let id = (params["id"]?.isEmpty == false) ? params["id"] : nil
            return .clearProgress(id: id)

        case "pomodoro":
            let actionStr = (params["action"] ?? "start").lowercased()
            guard let action = PomodoroURLAction(rawValue: actionStr) else { return nil }
            let minutes: Int?
            if let minStr = params["minutes"], let parsed = Int(minStr), (1...180).contains(parsed) {
                minutes = parsed
            } else {
                minutes = nil
            }
            let task = (params["task"]?.isEmpty == false) ? params["task"] : nil
            return .pomodoro(action: action, minutes: minutes, taskTitle: task)

        case "ask":
            let prompt = params["prompt"] ?? ""
            guard !prompt.isEmpty else { return nil }
            return .ask(prompt: prompt)

        default:
            return nil
        }
    }

    private static func sanitizeHexColor(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let cleaned = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard cleaned.count == 6,
              cleaned.allSatisfy({ $0.isHexDigit }) else {
            return nil
        }
        return "#\(cleaned.uppercased())"
    }
}
