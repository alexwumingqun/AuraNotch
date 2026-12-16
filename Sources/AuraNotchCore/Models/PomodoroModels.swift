import Foundation

public enum PomodoroPhase: String, CaseIterable, Codable, Identifiable, Sendable {
    case focus = "focus"
    case shortBreak = "shortBreak"
    case longBreak = "longBreak"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus: return AuraL10n.t("深度专注", en: "Focus")
        case .shortBreak: return AuraL10n.t("短休放松", en: "Short Break")
        case .longBreak: return AuraL10n.t("长休充电", en: "Long Break")
        }
    }

    public var badgeSymbol: String {
        switch self {
        case .focus: return "flame.fill"
        case .shortBreak: return "cup.and.saucer.fill"
        case .longBreak: return "leaf.fill"
        }
    }
}

public struct PomodoroConfiguration: Codable, Equatable, Sendable {
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var cyclesBeforeLongBreak: Int
    public var autoStartNextPhase: Bool
    public var playSoundOnCompletion: Bool

    public init(
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        cyclesBeforeLongBreak: Int = 4,
        autoStartNextPhase: Bool = true,
        playSoundOnCompletion: Bool = true
    ) {
        self.focusMinutes = max(1, min(120, focusMinutes))
        self.shortBreakMinutes = max(1, min(60, shortBreakMinutes))
        self.longBreakMinutes = max(1, min(90, longBreakMinutes))
        self.cyclesBeforeLongBreak = max(2, min(10, cyclesBeforeLongBreak))
        self.autoStartNextPhase = autoStartNextPhase
        self.playSoundOnCompletion = playSoundOnCompletion
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            focusMinutes: try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25,
            shortBreakMinutes: try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5,
            longBreakMinutes: try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15,
            cyclesBeforeLongBreak: try c.decodeIfPresent(Int.self, forKey: .cyclesBeforeLongBreak) ?? 4,
            autoStartNextPhase: try c.decodeIfPresent(Bool.self, forKey: .autoStartNextPhase) ?? true,
            playSoundOnCompletion: try c.decodeIfPresent(Bool.self, forKey: .playSoundOnCompletion) ?? true
        )
    }

    public func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: return focusMinutes * 60
        case .shortBreak: return shortBreakMinutes * 60
        case .longBreak: return longBreakMinutes * 60
        }
    }
}

public struct PomodoroSessionRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var phase: PomodoroPhase
    public var durationMinutes: Int
    public var linkedTodoId: UUID?
    public var linkedTodoTitle: String?
    public var completedAt: Date

    public init(
        id: UUID = UUID(),
        phase: PomodoroPhase = .focus,
        durationMinutes: Int,
        linkedTodoId: UUID? = nil,
        linkedTodoTitle: String? = nil,
        completedAt: Date = Date()
    ) {
        self.id = id
        self.phase = phase
        self.durationMinutes = durationMinutes
        self.linkedTodoId = linkedTodoId
        self.linkedTodoTitle = linkedTodoTitle
        self.completedAt = completedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.phase = (try? c.decode(PomodoroPhase.self, forKey: .phase)) ?? .focus
        self.durationMinutes = max(1, try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 25)
        self.linkedTodoId = try c.decodeIfPresent(UUID.self, forKey: .linkedTodoId)
        self.linkedTodoTitle = try c.decodeIfPresent(String.self, forKey: .linkedTodoTitle)
        self.completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date()
    }
}
