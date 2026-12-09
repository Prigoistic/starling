import AppKit
import StarlingCore
import SwiftUI

struct IdlePanel: View {
    let model: NowPlaying

    @State private var system = SystemMonitor()

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 2) {
                TimelineView(.everyMinute) { context in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(context.date, format: .dateTime.hour().minute())
                            .font(.system(size: 34, weight: .semibold, design: .monospaced))
                        Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    ForEach(orderedPlayers, id: \.self) { player in
                        PlayerLaunchButton(player: player, highlighted: player == model.lastPlayed?.player) { model.resume(player) }
                    }
                }
                if let last = model.lastPlayed {
                    Text("\(last.title) · \(last.artist)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                        .padding(.top, 4)
                }
            }
            VStack(alignment: .leading, spacing: 7) {
                Meter(label: "CPU", value: system.cpu)
                Meter(label: "MEM", value: system.memory)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(system.busiest, id: \.pid) { process in
                        HStack(spacing: 6) {
                            Text(process.name).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 4)
                            Text("\(Int(process.percent.rounded()))%").foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }
                .font(.system(size: 10, design: .monospaced))
                .padding(.top, 2)
            }
            .frame(width: 150)
        }
        .foregroundStyle(.white)
        .shadow(color: .black, radius: 4)
        .padding(.top, 4)
        .task { await system.run() }
    }

    private var orderedPlayers: [PlayerKind] {
        let last = model.lastPlayed?.player
        return model.installed.filter { $0 == last } + model.installed.filter { $0 != last }
    }
}

private struct Meter: View {
    var label: String
    var value: Double

    private static let columns = 22

    var body: some View {
        HStack(spacing: 6) {
            Text(label).frame(width: 26, alignment: .leading)
            Canvas { [value] context, _ in
                let lit = Int((value * Double(Self.columns)).rounded())
                for c in 0..<Self.columns {
                    for r in 0..<2 {
                        let rect = CGRect(x: CGFloat(c) * 4, y: CGFloat(r) * 4, width: 3, height: 3)
                        context.fill(Path(rect), with: .color(.white.opacity(c < lit ? 0.85 : 0.1)))
                    }
                }
            }
            .frame(width: CGFloat(Self.columns) * 4 - 1, height: 7)
            Text("\(Int((value * 100).rounded()))%").foregroundStyle(.white.opacity(0.55))
        }
        .font(.system(size: 10, weight: .medium, design: .monospaced))
    }
}

private struct PlayerLaunchButton: View {
    var player: PlayerKind
    var highlighted: Bool
    var action: () -> Void

    @State private var hovering = false

    private var icon: NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(nsImage: icon).resizable().frame(width: 20, height: 20) }
                Image(systemName: "play.fill").font(.system(size: 8))
            }
            .padding(.leading, 3)
            .padding(.trailing, 8)
            .padding(.vertical, 3)
            .background(.white.opacity(hovering ? 0.25 : highlighted ? 0.16 : 0.08), in: Capsule())
            .scaleEffect(hovering ? 1.06 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hovering)
        .help("Play in \(player.appName)")
    }
}
