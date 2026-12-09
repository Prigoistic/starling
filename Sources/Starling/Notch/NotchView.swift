import AppKit
import StarlingCore
import SwiftUI

struct NotchView: View {
    let model: NowPlaying
    let ui: NotchUI

    @Environment(Ambient.self) private var ambient
    @Environment(Agents.self) private var agents
    @Namespace private var space

    private let flare: CGFloat = 8
    private let spring = Animation.spring(response: 0.42, dampingFraction: 0.8)

    var body: some View {
        let layout = ui.layout
        let expanded = ui.isExpanded
        let agentPage = (expanded ? ui.expandedPage : ui.collapsedPage) == .agents && !agents.roster.isEmpty
        let size = targetSize(layout, expanded: expanded, agentPage: agentPage)

        ZStack(alignment: .top) {
            if !expanded, !agentPage, let snapshot = model.snapshot, ambient.policy.spill {
                SporeLayer(spawning: snapshot.state == .playing, tint: model.tint, innerWidth: size.width, height: layout.notchHeight)
                    .transition(.opacity)
            }
            NotchShape(topRadius: flare, bottomRadius: expanded ? 26 : 12)
                .fill(.black)
                .overlay {
                    if expanded, agentPage {
                        LinearGradient(colors: [Thinking.orange.opacity(0.22), .clear], startPoint: .bottom, endPoint: .top)
                            .clipShape(NotchShape(topRadius: flare, bottomRadius: 26))
                            .transition(.opacity)
                    } else if expanded, model.display == .idle, ambient.policy.idleLife {
                        IdleLife(rows: Int(size.height / 4) + 1, columns: Int((size.width + 2 * flare) / 4) + 1, tint: .white.opacity(0.13), dim: .white.opacity(0.03))
                            .frame(width: size.width + 2 * flare, height: size.height, alignment: .topLeading)
                            .bloom()
                            .clipShape(NotchShape(topRadius: flare, bottomRadius: 26))
                            .transition(.opacity)
                    } else if expanded {
                        LinearGradient(colors: [model.tint.opacity(0.28), .clear], startPoint: .bottom, endPoint: .top)
                            .clipShape(NotchShape(topRadius: flare, bottomRadius: 26))
                            .transition(.opacity)
                    }
                }
                .frame(width: size.width + 2 * flare, height: size.height)
                .shadow(color: .black.opacity(expanded ? 0.5 : 0), radius: 16, y: 6)

            Group {
                if expanded {
                    Group {
                        if agentPage {
                            VStack(spacing: 0) {
                                Color.clear.frame(height: layout.notchHeight)
                                AgentsPanel(agents: agents).padding(.bottom, 12)
                            }
                            .padding(.horizontal, 30)
                            .transition(.push(from: .trailing))
                        } else {
                            expandedContent(layout)
                                .transition(.push(from: .leading))
                        }
                    }
                    .overlay(alignment: .trailing) {
                        if !agents.roster.isEmpty { pageArrow(layout) }
                    }
                } else if agentPage {
                    AgentCompact(agents: agents, wingWidth: NotchLayout.agentWingWidth, height: layout.notchHeight)
                        .transition(.blurReplace)
                } else if model.display != .idle {
                    compactContent(layout)
                        .transition(.blurReplace)
                } else if ambient.policy.idleLife {
                    HStack(spacing: 0) {
                        IdleLife(rows: 5, columns: 4, tint: .white.opacity(0.6)).frame(width: NotchLayout.idleWingWidth)
                        Spacer(minLength: 0)
                        IdleLife(rows: 5, columns: 4, tint: .white.opacity(0.6)).frame(width: NotchLayout.idleWingWidth)
                    }
                    .frame(height: layout.notchHeight)
                    .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipped()
        }
        .opacity(size == .zero ? 0 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(spring, value: expanded)
        .animation(spring, value: agentPage)
        .animation(spring, value: model.display == .idle)
        .animation(spring, value: ambient.policy)
        .animation(.easeInOut(duration: 0.6), value: model.tint)
        .environment(\.colorScheme, .dark)
    }

    private func pageArrow(_ layout: NotchLayout) -> some View {
        Button {
            ui.expandedPage = ui.expandedPage == .agents ? .primary : .agents
        } label: {
            Image(systemName: ui.expandedPage == .agents ? "chevron.left" : "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 22, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, layout.notchHeight)
        .padding(.trailing, 4)
    }

    private func targetSize(_ layout: NotchLayout, expanded: Bool, agentPage: Bool) -> CGSize {
        if expanded { return layout.expandedSize }
        if agentPage { return layout.agentCompactSize }
        if model.display != .idle { return layout.compactSize }
        if ambient.policy.idleLife { return layout.idleSize }
        return layout.hasHardwareNotch ? CGSize(width: layout.notchWidth, height: layout.notchHeight) : .zero
    }

    @ViewBuilder
    private func compactContent(_ layout: NotchLayout) -> some View {
        HStack(spacing: 0) {
            Group {
                if case .needsPermission = model.display {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                } else {
                    cover(size: layout.notchHeight - 10, corner: 6)
                }
            }
            .frame(width: layout.wingWidth)
            Spacer(minLength: 0)
            Group {
                if model.snapshot?.state == .paused, ambient.policy.idleLife {
                    IdleLife(rows: 5, columns: 4, tint: model.tint.opacity(0.7))
                } else {
                    Equalizer(isPlaying: model.snapshot?.state == .playing, tint: model.tint)
                }
            }
            .frame(width: layout.wingWidth)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.4), value: model.snapshot?.state)
        }
        .frame(height: layout.notchHeight)
    }

    @ViewBuilder
    private func expandedContent(_ layout: NotchLayout) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: layout.notchHeight)
            switch model.display {
            case .playing(let snapshot):
                PlayerPanel(model: model, snapshot: snapshot) { cover(size: 84, corner: 14) }
                    .padding(.bottom, 14)
            case .needsPermission(let player):
                permissionPrompt(player)
            case .idle:
                IdlePanel(model: model)
                    .padding(.bottom, 14)
            }
        }
        .padding(.horizontal, 30)
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
    }

    private func permissionPrompt(_ player: PlayerKind) -> some View {
        VStack(spacing: 10) {
            Text("Starling needs permission to control \(player.appName).")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Button("Open Automation Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder
    private func cover(size: CGFloat, corner: CGFloat) -> some View {
        Group {
            if ambient.policy.dissolve {
                DissolvingCover(image: model.artwork, change: model.coverChange, size: size, corner: corner)
            } else {
                CoverArt(image: model.artwork, size: size, corner: corner)
                    .id(model.snapshot?.track.id)
                    .transition(.asymmetric(insertion: .push(from: .trailing), removal: .push(from: .leading)).combined(with: .opacity))
                    .animation(spring, value: model.snapshot?.track.id)
            }
        }
        .matchedGeometryEffect(id: "cover", in: space)
    }
}
