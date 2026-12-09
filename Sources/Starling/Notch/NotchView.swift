import AppKit
import StarlingCore
import SwiftUI

struct NotchView: View {
    let model: NowPlaying
    let ui: NotchUI

    @Namespace private var space

    private let flare: CGFloat = 8
    private let spring = Animation.spring(response: 0.42, dampingFraction: 0.8)

    var body: some View {
        let layout = ui.layout
        let expanded = ui.isExpanded && model.display != .idle
        let size = targetSize(layout, expanded: expanded)

        ZStack(alignment: .top) {
            NotchShape(topRadius: flare, bottomRadius: expanded ? 26 : 12)
                .fill(.black)
                .overlay {
                    if expanded {
                        LinearGradient(colors: [model.tint.opacity(0.28), .clear], startPoint: .bottom, endPoint: .top)
                            .clipShape(NotchShape(topRadius: flare, bottomRadius: 26))
                            .transition(.opacity)
                    }
                }
                .frame(width: size.width + 2 * flare, height: size.height)
                .shadow(color: .black.opacity(expanded ? 0.5 : 0), radius: 16, y: 6)

            Group {
                if expanded {
                    expandedContent(layout)
                } else if model.display != .idle {
                    compactContent(layout)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipped()
        }
        .opacity(size == .zero ? 0 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(spring, value: expanded)
        .animation(spring, value: model.display == .idle)
        .animation(.easeInOut(duration: 0.6), value: model.tint)
        .environment(\.colorScheme, .dark)
    }

    private func targetSize(_ layout: NotchLayout, expanded: Bool) -> CGSize {
        if expanded { return layout.expandedSize }
        if model.display != .idle { return layout.compactSize }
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
            Equalizer(isPlaying: model.snapshot?.state == .playing, tint: model.tint)
                .frame(width: layout.wingWidth)
        }
        .frame(height: layout.notchHeight)
    }

    @ViewBuilder
    private func expandedContent(_ layout: NotchLayout) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: layout.notchHeight)
            switch model.display {
            case .playing(let snapshot):
                player(snapshot)
            case .needsPermission(let player):
                permissionPrompt(player)
            case .idle:
                EmptyView()
            }
        }
        .padding(.horizontal, 22)
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
    }

    private func player(_ snapshot: Snapshot) -> some View {
        HStack(alignment: .center, spacing: 16) {
            cover(size: 84, corner: 14)
                .shadow(color: model.tint.opacity(0.45), radius: 14)
            VStack(alignment: .leading, spacing: 4) {
                Marquee(text: snapshot.track.title, font: .system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .id(snapshot.track.id)
                Text(snapshot.track.artist)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                Scrubber(snapshot: snapshot, tint: model.tint) { model.perform(.seek($0)) }
                    .padding(.top, 2)
                HStack(spacing: 18) {
                    ControlButton(symbol: "backward.fill", size: 13) { model.perform(.previous) }
                    ControlButton(symbol: snapshot.state == .playing ? "pause.fill" : "play.fill", size: 17) { model.perform(.playPause) }
                    ControlButton(symbol: "forward.fill", size: 13) { model.perform(.next) }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
        .padding(.bottom, 6)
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

    private func cover(size: CGFloat, corner: CGFloat) -> some View {
        CoverArt(image: model.artwork, size: size, corner: corner)
            .id(model.snapshot?.track.id)
            .transition(.asymmetric(insertion: .push(from: .trailing), removal: .push(from: .leading)).combined(with: .opacity))
            .animation(spring, value: model.snapshot?.track.id)
            .matchedGeometryEffect(id: "cover", in: space)
    }
}
