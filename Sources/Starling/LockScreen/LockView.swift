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

    private func ambient(blur: CGFloat, opacity: Double) -> some View {
        Color.black
            .overlay {
                if let art = model.artwork {
                    Image(nsImage: art).resizable().aspectRatio(contentMode: .fill)
                        .blur(radius: blur).opacity(opacity)
                }
            }
            .clipped()
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: 28, style: .continuous) }

    private func card(_ snapshot: Snapshot) -> some View {
        PlayerPanel(model: model, snapshot: snapshot) {
            CoverArt(image: model.artwork, size: 84, corner: 14)
                .matchedGeometryEffect(id: "cover", in: space)
        }
        .padding(.horizontal, 24)
        .background(
            ambient(blur: 40, opacity: 0.45)
                .clipShape(cardShape)
                .overlay(cardShape.strokeBorder(Palette.hairline, lineWidth: 1))
                .matchedGeometryEffect(id: "backdrop", in: space)
                .contentShape(cardShape)
                .onTapGesture { onToggle(true) }
        )
    }

    private func full(_ snapshot: Snapshot) -> some View {
        ZStack {
            ambient(blur: 100, opacity: 0.28)
            .matchedGeometryEffect(id: "backdrop", in: space)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { onToggle(false) }

            VStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: 4) {
                        Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                            .font(.text(20, .medium))
                            .foregroundStyle(Palette.secondary)
                        Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                            .font(.lockClock(132))
                            .foregroundStyle(Palette.primary)
                    }
                }
                .padding(.top, 72)

                Spacer(minLength: 32)

                CoverArt(image: model.artwork, size: 300, corner: 24)
                    .matchedGeometryEffect(id: "cover", in: space)
                VStack(spacing: 6) {
                    Text(snapshot.track.title).font(.text(22, .medium)).foregroundStyle(Palette.primary)
                    Text(snapshot.track.artist).font(.text(15)).foregroundStyle(Palette.secondary)
                }
                .lineLimit(1)
                .padding(.top, 28)
                Scrubber(snapshot: snapshot, tint: model.tint) { model.perform(.seek($0)) }
                    .frame(width: 420)
                    .padding(.top, 20)
                HStack(spacing: 40) {
                    ControlButton(symbol: "backward.fill") { model.perform(.previous) }
                    ControlButton(symbol: snapshot.state == .playing ? "pause.fill" : "play.fill") { model.perform(.playPause) }
                    ControlButton(symbol: "forward.fill") { model.perform(.next) }
                }
                .scaleEffect(1.4)
                .padding(.top, 16)

                Spacer(minLength: 32)

                Text("Click anywhere to go back")
                    .font(.text(12))
                    .foregroundStyle(Palette.muted)
                    .padding(.bottom, 40)
            }
            .frame(maxWidth: 520)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
