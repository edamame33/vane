import Foundation

public enum OutcomeState: String, Codable, Sendable {
    case pending, done, partial, missed, archived
}

public struct Outcome: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var state: OutcomeState
    public var urgent: Bool
    public var carriedFrom: String? // day key (yyyy-MM-dd) when promoted
    public var focusSeconds: Int
    public var timerStartedAt: Date? // non-nil while the focus timer runs
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "",
        state: OutcomeState = .pending,
        urgent: Bool = false,
        carriedFrom: String? = nil,
        focusSeconds: Int = 0,
        timerStartedAt: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.state = state
        self.urgent = urgent
        self.carriedFrom = carriedFrom
        self.focusSeconds = focusSeconds
        self.timerStartedAt = timerStartedAt
        self.createdAt = createdAt
    }
}

public struct DayRecord: Codable, Equatable, Sendable {
    public var key: String // yyyy-MM-dd
    public var mission: String
    public var outcomes: [Outcome]

    public init(key: String, mission: String = "", outcomes: [Outcome] = []) {
        self.key = key
        self.mission = mission
        self.outcomes = outcomes
    }
}

public struct StoreFile: Codable, Sendable {
    public var schemaVersion: Int
    public var days: [String: DayRecord]

    public init(schemaVersion: Int = 1, days: [String: DayRecord] = [:]) {
        self.schemaVersion = schemaVersion
        self.days = days
    }
}
