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
                    ThinkingGlyph(tick: agents.working > 0 ? tick + 4 : 4, size: 14, kind: agents.lead)
                    Text("\(headline.count)")
                        .font(.figures(12))
                        .foregroundStyle(Palette.primary)
                }
                .frame(width: wingWidth)
                Spacer(minLength: 0)
                Group {
                    switch headline {
                    case .working: ShimmerText(text: Thinking.verb(for: tick), tick: tick, size: 11)
                    case .needsYou: AttentionLabel(text: "needs you", size: 11)
                    case .idle: Text("idle").font(.text(11)).foregroundStyle(Palette.muted)
                    case .done: Text("done").font(.text(11)).foregroundStyle(Palette.secondary)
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
}

private extension Agents {
    var lead: AgentKind {
        (roster.first { $0.status == .live(.working) } ?? roster.first)?.session.kind ?? .other("")
    }
}

private struct AttentionLabel: View {
    var text: String
    var size: CGFloat

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(Palette.attention).frame(width: 6, height: 6)
            Text(text).font(.text(size)).foregroundStyle(Palette.primary)
        }
    }
}

struct AgentsPanel: View {
    let agents: Agents

    var body: some View {
        ThinkingTicker(running: agents.working > 0) { tick in
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    ThinkingGlyph(tick: agents.working > 0 ? tick + 4 : 4, size: 13, kind: agents.lead)
                        .frame(width: 16)
                    Text("Agents").font(.text(13, .medium)).foregroundStyle(Palette.primary)
                    Spacer()
                    Text(summary)
                        .font(.text(11))
                        .foregroundStyle(Palette.muted)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 4)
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

    private var active: Bool { agent.status == .live(.working) || attention }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                status.frame(width: 16)
                Text(agent.session.title)
                    .font(.text(12, .medium))
                    .foregroundStyle(active ? Palette.primary : Palette.secondary)
                    .lineLimit(1)
                Text(detail)
                    .font(.text(10))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 4)
                stateLabel
            }
            .padding(.horizontal, 8)
            .frame(height: 20)
        }
        .buttonStyle(QuietButton(shape: RoundedRectangle(cornerRadius: 6, style: .continuous)))
    }

    private var detail: String {
        [agent.session.project.flatMap { $0 == agent.session.title ? nil : $0 }, agent.session.source.capitalized].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private var status: some View {
        switch agent.status {
        case .live(.working): ThinkingGlyph(tick: tick + 4, size: 12, kind: agent.session.kind)
        case .live(.waiting) where attention, .live(.stuck): Circle().fill(Palette.attention).frame(width: 6, height: 6)
        case .live(.waiting): Circle().strokeBorder(agent.session.kind.color, lineWidth: 1.5).frame(width: 8, height: 8)
        case .done: Image(systemName: "checkmark").font(.icon).foregroundStyle(Palette.muted)
        }
    }

    @ViewBuilder
    private var stateLabel: some View {
        switch agent.status {
        case .live(.working): ShimmerText(text: Thinking.verb(for: tick + 32 * agent.id.utf8.reduce(0) { $0 &+ Int($1) }), tick: tick, size: 10)
        case .live(.waiting) where attention: Text("needs you").font(.text(10)).foregroundStyle(Palette.primary)
        case .live(.waiting): Text("idle").font(.text(10)).foregroundStyle(Palette.muted)
        case .live(.stuck): Text("stuck").font(.text(10)).foregroundStyle(Palette.primary)
        case .done: Text("done").font(.text(10)).foregroundStyle(Palette.secondary)
        }
    }
}
