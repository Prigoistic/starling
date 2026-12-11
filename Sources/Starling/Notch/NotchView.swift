import AppKit
import StarlingCore
import SwiftUI

struct NotchView: View {
    let model: NowPlaying
    let ui: NotchUI
    let search: RaphaelSearchModel

    @Environment(Ambient.self) private var ambient
    @Environment(Agents.self) private var agents
    @Namespace private var space

    private let flare: CGFloat = 8

    var body: some View {
        let layout = ui.layout
        let expanded = ui.isExpanded
        let agentPage = (expanded ? ui.expandedPage : ui.collapsedPage) == .agents && !agents.roster.isEmpty
        let size = targetSize(layout, expanded: expanded, agentPage: agentPage)

        ZStack(alignment: .top) {
            NotchShape(topRadius: flare, bottomRadius: expanded ? 24 : 12)
                .fill(.black)
                .frame(width: size.width + 2 * flare, height: size.height)
                .shadow(color: .black.opacity(0.4), radius: expanded ? 12 : 0, y: expanded ? 4 : 0)

            Group {
                if expanded && ui.isSearching {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: layout.notchHeight + 4)
                        SearchPanel(search: search) { ui.setSearching(false) }
                    }
                    .padding(.horizontal, 20)
                    .transition(.opacity)
                } else if expanded {
                    Group {
                        if agentPage {
                            VStack(spacing: 0) {
                                Color.clear.frame(height: layout.notchHeight)
                                AgentsPanel(agents: agents).padding(.bottom, 16)
                            }
                            .padding(.horizontal, 32)
                            .transition(.push(from: .trailing))
                        } else {
                            expandedContent(layout)
                                .transition(.push(from: .leading))
                        }
                    }
                    .overlay(alignment: .trailing) {
                        if !agents.roster.isEmpty { pageArrow(layout) }
                    }
                    .overlay(alignment: .topLeading) { searchButton(layout) }
                } else if agentPage {
                    AgentCompact(agents: agents, wingWidth: NotchLayout.agentWingWidth, height: layout.notchHeight)
                        .transition(.blurReplace)
                } else if model.display != .idle {
                    compactContent(layout)
                        .transition(.blurReplace)
                } else if ambient.policy.idleLife {
                    HStack(spacing: 0) {
                        IdleLife(rows: 5, columns: 4, tint: Palette.secondary).frame(width: NotchLayout.idleWingWidth)
                        Spacer(minLength: 0)
                        IdleLife(rows: 5, columns: 4, tint: Palette.secondary).frame(width: NotchLayout.idleWingWidth)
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
        .animation(Motion.move, value: expanded)
        .animation(Motion.move, value: agentPage)
        .animation(Motion.move, value: ui.isSearching)
        .animation(Motion.move, value: search.rowCount)
        .animation(Motion.move, value: model.display == .idle)
        .animation(Motion.move, value: ambient.policy)
        .animation(Motion.move, value: model.tint)
        .environment(\.colorScheme, .dark)
    }

    private func searchButton(_ layout: NotchLayout) -> some View {
        Button { ui.setSearching(true) } label: {
            Image(systemName: "magnifyingglass")
                .font(.text(12, .medium))
                .foregroundStyle(Palette.secondary)
                .frame(width: 28, height: layout.notchHeight - 4)
        }
        .buttonStyle(QuietButton(shape: RoundedRectangle(cornerRadius: 8, style: .continuous)))
        .help("Search Raphael (⇧⌘Space)")
        .padding(.leading, 14)
    }

    private func pageArrow(_ layout: NotchLayout) -> some View {
        Button {
            ui.expandedPage = ui.expandedPage == .agents ? .primary : .agents
        } label: {
            Image(systemName: ui.expandedPage == .agents ? "chevron.left" : "chevron.right")
                .font(.icon)
                .foregroundStyle(Palette.secondary)
                .frame(width: 24, height: 44)
        }
        .buttonStyle(QuietButton(shape: RoundedRectangle(cornerRadius: 8, style: .continuous)))
        .padding(.top, layout.notchHeight)
        .padding(.trailing, 4)
    }

    private func targetSize(_ layout: NotchLayout, expanded: Bool, agentPage: Bool) -> CGSize {
        if expanded && ui.isSearching { return layout.searchSize(rows: search.rowCount) }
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
                    Image(systemName: "exclamationmark.triangle.fill").font(.icon).foregroundStyle(Palette.attention)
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
            .animation(Motion.move, value: model.snapshot?.state)
        }
        .frame(height: layout.notchHeight)
    }

    @ViewBuilder
    private func expandedContent(_ layout: NotchLayout) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: layout.notchHeight)
            switch model.display {
            case .playing(let snapshot):
                PlayerPanel(model: model, snapshot: snapshot) { cover(size: 84, corner: 12) }
                    .padding(.bottom, 16)
            case .needsPermission(let player):
                permissionPrompt(player)
            case .idle:
                IdlePanel(model: model)
                    .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 32)
        .transition(.opacity.combined(with: .offset(y: -4)))
    }

    private func permissionPrompt(_ player: PlayerKind) -> some View {
        VStack(spacing: 12) {
            Text("Starling needs permission to control \(player.appName)")
                .font(.text(13, .medium))
                .foregroundStyle(Palette.primary)
            Button {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
            } label: {
                Text("Open automation settings")
                    .font(.text(12, .medium))
                    .foregroundStyle(Palette.primary)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
            }
            .buttonStyle(QuietButton(shape: RoundedRectangle(cornerRadius: 8, style: .continuous), rest: Palette.card, hover: Palette.raised))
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
                    .animation(Motion.move, value: model.snapshot?.track.id)
            }
        }
        .matchedGeometryEffect(id: "cover", in: space)
    }
}
