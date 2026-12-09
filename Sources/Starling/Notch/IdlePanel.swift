import StarlingCore
import SwiftUI

struct IdlePanel: View {
    let model: NowPlaying

    @Environment(Ambient.self) private var ambient

    private static let rows = Int((NotchLayout.expandedContentHeight - 14) / 4)
    private static let columns = Int((NotchLayout.expandedWidth - 60) / 4)

    var body: some View {
        ZStack {
            if ambient.policy.idleLife {
                IdleLife(rows: Self.rows, columns: Self.columns, tint: .white.opacity(0.22))
            }
            VStack(spacing: 6) {
                Text("Nothing playing")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                if let last = model.lastPlayed {
                    Text("Last: \(last.title) · \(last.artist)")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                HStack(spacing: 10) {
                    ForEach(orderedPlayers, id: \.self) { player in
                        Button {
                            model.resume(player)
                        } label: {
                            Label(player.appName, systemImage: "play.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(.white.opacity(player == model.lastPlayed?.player ? 0.22 : 0.1), in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 16))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var orderedPlayers: [PlayerKind] {
        let last = model.lastPlayed?.player
        return model.installed.filter { $0 == last } + model.installed.filter { $0 != last }
    }
}
