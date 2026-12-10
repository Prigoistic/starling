import StarlingCore
import SwiftUI

struct AgentCompact: View {
    let agents: Agents
    var wingWidth: CGFloat
    var height: CGFloat

    var body: some View {
        let headline = AgentHeadline(agents.roster, at: agents.now)
        ThinkingTicker(running: agents.working > 0) { tick in
            HStack(spacing: 0) {
                HStack(spacing: 4) {
                    ThinkingGlyph(tick: agents.working > 0 ? tick + 4 : 4, size: 14)
                    Text("\(headline.count)")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(headline.tint)
                }
                .frame(width: wingWidth)
                Spacer(minLength: 0)
                Group {
                    if case .working = headline {
                        ShimmerText(text: Thinking.verb(for: tick), tick: tick, size: 11)
                    } else {
                        Text(headline.label).font(.system(size: 11, weight: .semibold)).foregroundStyle(headline.tint)
                    }
                }
                .lineLimit(1)
                .frame(width: wingWidth)
            }
            .frame(height: height)
        }
    }
}

private extension AgentHeadline {
    var count: Int {
        switch self { case .needsYou(let n), .working(let n), .idle(let n), .done(let n): n }
    }
    var label: String {
        switch self {
        case .needsYou: "needs you"
        case .working: "working"
        case .idle: "idle"
        case .done: "done"
        }
    }
    var tint: Color {
        switch self {
        case .needsYou: .orange
        case .working: .white.opacity(0.85)
        case .idle: .white.opacity(0.5)
        case .done: .green
        }
    }
}

struct AgentsPanel: View {
    let agents: Agents

    var body: some View {
        ThinkingTicker(running: agents.working > 0) { tick in
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    ThinkingGlyph(tick: agents.working > 0 ? tick + 4 : 4, size: 13)
                    Text("Agents").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text(summary)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
                ForEach(sorted.prefix(4)) { agent in
                    AgentRow(agent: agent, tick: tick, attention: agent.needsAttention(at: agents.now)) { agents.reveal(agent) }
                        .contextMenu {
                            if agent.session.sessionID != nil, !agents.shareTargets.isEmpty {
                                Section("Share with") {
                                    ForEach(agents.shareTargets, id: \.target) { share in
                                        Button(share.target.name) { agents.share(agent, with: share.target, executable: share.executable) }
                                    }
                                }
                            }
                        }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.top, 6)
            .padding(.trailing, 10)
        }
    }

    private var summary: String {
        var parts: [String] = []
        if agents.working > 0 { parts.append("\(agents.working) working") }
        if agents.waiting > 0 { parts.append("\(agents.waiting) idle") }
        if agents.roster.count > 4 { parts.append("+\(agents.roster.count - 4) more") }
        return parts.joined(separator: " · ")
    }

    private var sorted: [TrackedAgent] {
        agents.roster.sorted { rank($0) < rank($1) }
    }

    private func rank(_ agent: TrackedAgent) -> Int {
        if agent.needsAttention(at: agents.now) { return 0 }
        switch agent.status {
        case .live(.working): return 1
        case .done: return 2
        case .live(.waiting), .live(.stuck): return 3
        }
    }
}

private struct AgentRow: View {
    let agent: TrackedAgent
    var tick: Int
    var attention: Bool
    var action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                status.frame(width: 16)
                Text(agent.session.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(detail)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                    .lineLimit(1)
                Spacer(minLength: 4)
                stateLabel
            }
            .padding(.horizontal, 6)
            .frame(height: 20)
            .background(.white.opacity(hovering ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .opacity(agent.status == .live(.working) || attention ? 1 : 0.6)
    }

    private var detail: String {
        [agent.session.project.flatMap { $0 == agent.session.title ? nil : $0 }, agent.session.source.capitalized].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private var status: some View {
        switch agent.status {
        case .live(.working): ThinkingGlyph(tick: tick + 4, size: 12)
        case .live(.waiting) where attention: Circle().fill(.orange).frame(width: 7, height: 7)
        case .live(.waiting): Circle().stroke(.white.opacity(0.4), lineWidth: 1.2).frame(width: 7, height: 7)
        case .live(.stuck): Circle().fill(.red).frame(width: 7, height: 7)
        case .done: Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.green)
        }
    }

    @ViewBuilder
    private var stateLabel: some View {
        switch agent.status {
        case .live(.working): ShimmerText(text: Thinking.verb(for: tick + 32 * agent.id.utf8.reduce(0) { $0 &+ Int($1) }), tick: tick, size: 10)
        case .live(.waiting) where attention: Text("needs you").font(.system(size: 10, weight: .semibold)).foregroundStyle(.orange)
        case .live(.waiting): Text("idle").font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.45))
        case .live(.stuck): Text("stuck").font(.system(size: 10, weight: .semibold)).foregroundStyle(.red)
        case .done: Text("done").font(.system(size: 10, weight: .semibold)).foregroundStyle(.green)
        }
    }
}
