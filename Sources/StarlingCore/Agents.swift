import Foundation

public struct AgentSession: Codable, Equatable, Sendable, Identifiable {
    public enum State: String, Codable, Sendable {
        case working, waiting, stuck
    }

    public var id: String
    public var source: String
    public var title: String
    public var project: String?
    public var state: State
    public var startedAt: Date?
    public var lastActivityAt: Date?
    public var revealURL: String?
}

public struct AgentFeed: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var publisherPID: Int32
    public var publishedAt: Date
    public var sessions: [AgentSession]

    public static func decode(_ data: Data) throws -> AgentFeed {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AgentFeed.self, from: data)
    }
}

public struct TrackedAgent: Equatable, Sendable, Identifiable {
    public enum Status: Equatable, Sendable {
        case live(AgentSession.State)
        case done(at: Date)
    }

    public var session: AgentSession
    public var status: Status
    public var id: String { session.id }
}

public enum AgentRoster {
    public static let doneLinger: TimeInterval = 4

    public static func merge(_ previous: [TrackedAgent], with live: [AgentSession], at now: Date) -> [TrackedAgent] {
        let liveIDs = Set(live.map(\.id))
        let ended = previous.compactMap { agent -> TrackedAgent? in
            guard !liveIDs.contains(agent.id) else { return nil }
            if case .done = agent.status { return agent }
            return TrackedAgent(session: agent.session, status: .done(at: now))
        }
        return live.map { TrackedAgent(session: $0, status: .live($0.state)) } + pruned(ended, at: now)
    }

    public static func pruned(_ agents: [TrackedAgent], at now: Date) -> [TrackedAgent] {
        agents.filter {
            guard case .done(let at) = $0.status else { return true }
            return now.timeIntervalSince(at) < doneLinger
        }
    }
}

public enum NotchPage: Equatable, Sendable {
    case primary, agents

    public static let rotation: TimeInterval = 6

    public static func collapsed(hasMusic: Bool, agents: [TrackedAgent], at now: Date) -> NotchPage {
        guard !agents.isEmpty else { return .primary }
        guard hasMusic else { return .agents }
        if agents.contains(where: { $0.status == .live(.waiting) || $0.status == .live(.stuck) }) { return .agents }
        return Int(now.timeIntervalSinceReferenceDate / rotation) % 2 == 0 ? .primary : .agents
    }
}
