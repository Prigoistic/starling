import StarlingCore
import SwiftUI

struct LockCard: View {
    let model: NowPlaying
    let onOpen: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 28, style: .continuous) }

    var body: some View {
        Group {
            if let snapshot = model.snapshot {
                PlayerPanel(model: model, snapshot: snapshot) {
                    CoverArt(image: model.artwork, size: 84, corner: 14)
                }
                .padding(.horizontal, 24)
                .background(
                    BlurredArt(image: model.artwork, blur: 40, opacity: 0.45)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(Palette.hairline, lineWidth: 1))
                        .contentShape(shape)
                        .onTapGesture(perform: onOpen)
                )
            }
        }
        .frame(width: LockScreenController.widgetSize.width, height: LockScreenController.widgetSize.height)
        .environment(\.colorScheme, .dark)
    }
}

struct LockFull: View {
    let model: NowPlaying
    let ui: LockUI
    let onClose: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                BlurredArt(image: model.artwork, blur: 100, opacity: 0.22)
                if ui.isFull, let snapshot = model.snapshot {
                    AmbientField(rule: rule(for: snapshot), tint: model.tint, size: proxy.size)
                        .id(snapshot.track.id)
                        .transition(.opacity)
                    RadialGradient(stops: [.init(color: .black.opacity(0.75), location: 0), .init(color: .black.opacity(0), location: 1)],
                                   center: .center, startRadius: 0, endRadius: min(proxy.size.width, proxy.size.height) * 0.6)
                        .allowsHitTesting(false)
                    content(snapshot)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onClose)
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .animation(Motion.move, value: model.snapshot?.track.id)
    }

    private func rule(for snapshot: Snapshot) -> Automaton.Rule {
        snapshot.track.id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % 2 == 0 ? .life : .brain
    }

    private func content(_ snapshot: Snapshot) -> some View {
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
        .frame(maxWidth: .infinity)
    }
}

private struct BlurredArt: View {
    var image: NSImage?
    var blur: CGFloat
    var opacity: Double

    var body: some View {
        Color.black
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                        .blur(radius: blur).opacity(opacity)
                }
            }
            .clipped()
    }
}
