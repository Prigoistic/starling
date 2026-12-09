import AppKit
import StarlingCore
import SwiftUI

struct IdlePanel: View {
    let model: NowPlaying

    @State private var system = SystemMonitor()

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(spacing: 12) {
                ForEach(orderedPlayers, id: \.self) { player in
                    PlayerLaunchButton(player: player, highlighted: player == model.lastPlayed?.player) { model.resume(player) }
                }
            }
            .frame(width: 100, alignment: .leading)
            .reveal(after: 0.12)

            Spacer(minLength: 0)
            clock.fixedSize().layoutPriority(1).reveal()
            Spacer(minLength: 0)

            stats
                .frame(width: 100, alignment: .trailing)
                .reveal(after: 0.18)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.9), radius: 5)
        .task { await system.run() }
    }

    private var clock: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 46, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.spring, value: context.date)
                if let last = model.lastPlayed {
                    Text("\(last.title) · \(last.artist)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                        .frame(maxWidth: 150)
                }
            }
        }
    }

    private var stats: some View {
        VStack(alignment: .leading, spacing: 6) {
            Meter(label: "CPU", value: system.cpu)
            Meter(label: "MEM", value: system.memory)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(system.busiest, id: \.pid) { process in
                    HStack(spacing: 4) {
                        Text(process.name).lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 2)
                        Text("\(Int(process.percent.rounded()))%").foregroundStyle(.white.opacity(0.55))
                    }
                    .transition(.opacity)
                }
            }
            .font(.system(size: 10, weight: .medium))
            .monospacedDigit()
            .animation(.easeInOut(duration: 0.3), value: system.busiest.map(\.pid))
        }
    }

    private var orderedPlayers: [PlayerKind] {
        let last = model.lastPlayed?.player
        return model.installed.filter { $0 == last } + model.installed.filter { $0 != last }
    }
}

private struct Meter: View {
    var label: String
    var value: Double

    private static let columns = 10

    var body: some View {
        HStack(spacing: 5) {
            Text(label).frame(width: 26, alignment: .leading)
            Canvas { [value] context, _ in
                let lit = Int((value * Double(Self.columns)).rounded())
                for c in 0..<Self.columns {
                    for r in 0..<2 {
                        let rect = CGRect(x: CGFloat(c) * 4, y: CGFloat(r) * 4, width: 3, height: 3)
                        context.fill(Path(rect), with: .color(.white.opacity(c < lit ? 0.85 : 0.12)))
                    }
                }
            }
            .frame(width: CGFloat(Self.columns) * 4 - 1, height: 7)
            Text("\(Int((value * 100).rounded()))").foregroundStyle(.white.opacity(0.55)).frame(width: 18, alignment: .trailing)
        }
        .font(.system(size: 10, weight: .semibold))
        .monospacedDigit()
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
            VStack(spacing: 4) {
                ZStack {
                    if let icon { Image(nsImage: icon).resizable().interpolation(.high) }
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(9)
                        .background(.black.opacity(0.55), in: Circle())
                        .opacity(hovering ? 1 : 0)
                        .scaleEffect(hovering ? 1 : 0.6)
                }
                .frame(width: 44, height: 44)
                .shadow(color: .white.opacity(hovering ? 0.35 : 0), radius: 10)
                Text(player.appName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(highlighted || hovering ? 0.9 : 0.55))
            }
            .scaleEffect(hovering ? 1.1 : 1)
            .offset(y: hovering ? -2 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: hovering)
        .help("Play in \(player.appName)")
    }
}
