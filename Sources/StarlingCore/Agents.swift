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
    public var sessionID: String?
    public var cwd: String?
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
    public var since: Date
    public var id: String { session.id }

    public static let attentionWindow: TimeInterval = 60

    public func needsAttention(at now: Date) -> Bool {
        guard status == .live(.waiting) || status == .live(.stuck) else { return false }
        return now.timeIntervalSince(since) < Self.attentionWindow
    }
}

public enum AgentRoster {
    public static let doneLinger: TimeInterval = 4

    public static func merge(_ previous: [TrackedAgent], with live: [AgentSession], at now: Date) -> [TrackedAgent] {
        let liveIDs = Set(live.map(\.id))
        let before = Dictionary(previous.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let ended = previous.compactMap { agent -> TrackedAgent? in
            guard !liveIDs.contains(agent.id) else { return nil }
            if case .done = agent.status { return agent }
            return TrackedAgent(session: agent.session, status: .done(at: now), since: now)
        }
        let current = live.map { session -> TrackedAgent in
            let status = TrackedAgent.Status.live(session.state)
            let since = before[session.id].flatMap { $0.status == status ? $0.since : nil }
            return TrackedAgent(session: session, status: status, since: since ?? (before[session.id] == nil && session.state != .working ? .distantPast : now))
        }
        return current + pruned(ended, at: now)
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
        if agents.contains(where: { $0.needsAttention(at: now) }) { return .agents }
        return Int(now.timeIntervalSinceReferenceDate / rotation) % 2 == 0 ? .primary : .agents
    }
}

public enum AgentHeadline: Equatable, Sendable {
    case needsYou(Int), working(Int), idle(Int), done(Int)

    public init(_ agents: [TrackedAgent], at now: Date) {
        func count(_ match: (TrackedAgent) -> Bool) -> Int { agents.filter(match).count }
        let attention = count { $0.needsAttention(at: now) }
        let working = count { $0.status == .live(.working) }
        let idle = count { $0.status == .live(.waiting) || $0.status == .live(.stuck) }
        if attention > 0 { self = .needsYou(attention) }
        else if working > 0 { self = .working(working) }
        else if idle > 0 { self = .idle(idle) }
        else { self = .done(agents.count) }
    }
}

public enum AgentKind: Equatable, Sendable {
    case claude, codex, cursor, other(String)

    public init(source: String) {
        switch source.lowercased() {
        case "claude": self = .claude
        case "codex": self = .codex
        case "cursor": self = .cursor
        default: self = .other(source)
        }
    }
}

extension AgentSession {
    public var kind: AgentKind { AgentKind(source: source) }
}
