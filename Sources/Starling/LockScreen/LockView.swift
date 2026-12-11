import StarlingCore
import SwiftUI

struct LockView: View {
    let model: NowPlaying
    let ui: LockUI
    let onToggle: (Bool) -> Void

    @Namespace private var space

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let snapshot = model.snapshot {
                if ui.isFull {
                    full(snapshot)
                } else {
                    card(snapshot)
                        .frame(width: LockScreenController.widgetSize.width, height: LockScreenController.widgetSize.height)
                        .padding(.leading, ui.cardOrigin.x)
                        .padding(.top, ui.cardOrigin.y)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.colorScheme, .dark)
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: 28, style: .continuous) }

    private func card(_ snapshot: Snapshot) -> some View {
        PlayerPanel(model: model, snapshot: snapshot) {
            CoverArt(image: model.artwork, size: 84, corner: 14)
                .matchedGeometryEffect(id: "cover", in: space)
        }
        .padding(.horizontal, 24)
        .background(
            cardShape.fill(Palette.card.opacity(0.92))
                .overlay(cardShape.strokeBorder(Palette.hairline, lineWidth: 1))
                .matchedGeometryEffect(id: "backdrop", in: space)
                .contentShape(cardShape)
                .onTapGesture { onToggle(true) }
        )
    }

    private func full(_ snapshot: Snapshot) -> some View {
        ZStack {
            ZStack {
                Color.black
                if let art = model.artwork {
                    Image(nsImage: art).resizable().aspectRatio(contentMode: .fill)
                        .blur(radius: 90).opacity(0.35)
                }
            }
            .matchedGeometryEffect(id: "backdrop", in: space)
            .ignoresSafeArea()

            VStack(spacing: 32) {
                CoverArt(image: model.artwork, size: 320, corner: 24)
                    .matchedGeometryEffect(id: "cover", in: space)
                VStack(spacing: 8) {
                    Text(snapshot.track.title).font(.text(24, .medium)).foregroundStyle(Palette.primary)
                    Text(snapshot.track.artist).font(.text(16)).foregroundStyle(Palette.secondary)
                }
                .lineLimit(1)
                Scrubber(snapshot: snapshot, tint: model.tint) { model.perform(.seek($0)) }
                    .frame(width: 440)
                HStack(spacing: 40) {
                    ControlButton(symbol: "backward.fill") { model.perform(.previous) }
                    ControlButton(symbol: snapshot.state == .playing ? "pause.fill" : "play.fill") { model.perform(.playPause) }
                    ControlButton(symbol: "forward.fill") { model.perform(.next) }
                }
                .scaleEffect(1.5)
            }
            .frame(maxWidth: 520)

            ControlButton(symbol: "chevron.down") { onToggle(false) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
