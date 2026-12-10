import StarlingCore
import SwiftUI

struct PlayerPanel<Cover: View>: View {
    let model: NowPlaying
    let snapshot: Snapshot
    @ViewBuilder var cover: () -> Cover

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            cover()
            VStack(alignment: .leading, spacing: 0) {
                Marquee(text: snapshot.track.title, font: .text(14, .medium))
                    .foregroundStyle(Palette.primary)
                    .id(snapshot.track.id)
                Text(snapshot.track.artist)
                    .font(.text(12))
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
                    .padding(.top, 2)
                Scrubber(snapshot: snapshot, tint: model.tint) { model.perform(.seek($0)) }
                    .padding(.top, 12)
                HStack(spacing: 16) {
                    ControlButton(symbol: "backward.fill") { model.perform(.previous) }
                    ControlButton(symbol: snapshot.state == .playing ? "pause.fill" : "play.fill") { model.perform(.playPause) }
                    ControlButton(symbol: "forward.fill") { model.perform(.next) }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }
        }
        .frame(maxHeight: .infinity)
    }
}
