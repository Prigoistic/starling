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
                Marquee(text: snapshot.track.title, font: .system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .id(snapshot.track.id)
                Text(snapshot.track.artist)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .padding(.top, 2)
                Scrubber(snapshot: snapshot, tint: model.tint) { model.perform(.seek($0)) }
                    .padding(.top, 10)
                HStack(spacing: 18) {
                    ControlButton(symbol: "backward.fill", size: 13) { model.perform(.previous) }
                    ControlButton(symbol: snapshot.state == .playing ? "pause.fill" : "play.fill", size: 17) { model.perform(.playPause) }
                    ControlButton(symbol: "forward.fill", size: 13) { model.perform(.next) }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            }
        }
        .frame(maxHeight: .infinity)
    }
}
