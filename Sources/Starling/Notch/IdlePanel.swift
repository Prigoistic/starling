import AppKit
import StarlingCore
import SwiftUI

struct IdlePanel: View {
    let model: NowPlaying

    @State private var system = SystemMonitor()

    private let sideWidth: CGFloat = 112

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(spacing: 8) {
                ForEach(orderedPlayers, id: \.self) { player in
                    PlayerLaunchButton(player: player, highlighted: player == model.lastPlayed?.player) { model.resume(player) }
                }
            }
            .frame(width: sideWidth, alignment: .leading)
            .reveal(after: 0.04)

            Spacer(minLength: 0)
            clock.fixedSize().layoutPriority(1).reveal()
            Spacer(minLength: 0)

            stats
                .frame(width: sideWidth, alignment: .trailing)
                .reveal(after: 0.08)
        }
        .task { await system.run() }
    }

    private var clock: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.text(12))
                    .foregroundStyle(Palette.secondary)
                Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.text(44))
                    .monospacedDigit()
                    .foregroundStyle(Palette.primary)
                    .contentTransition(.numericText())
                    .animation(Motion.move, value: context.date)
                if let last = model.lastPlayed {
                    Text("\(last.title) · \(last.artist)")
                        .font(.text(11))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                        .frame(maxWidth: 160)
                }
            }
        }
    }

    private var stats: some View {
        VStack(alignment: .leading, spacing: 8) {
            Meter(label: "CPU", value: system.cpu)
            Meter(label: "Memory", value: system.memory)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(system.busiest, id: \.pid) { process in
                    HStack(spacing: 4) {
                        Text(process.name).font(.text(10)).foregroundStyle(Palette.secondary).lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 4)
                        Text("\(Int(process.percent.rounded()))%").font(.figures(10)).foregroundStyle(Palette.muted)
                    }
                    .transition(.opacity)
                }
            }
            .animation(Motion.move, value: system.busiest.map(\.pid))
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
        HStack(spacing: 4) {
            Text(label).font(.text(10)).foregroundStyle(Palette.secondary).frame(width: 40, alignment: .leading)
            Canvas { [value] context, _ in
                let lit = Int((value * Double(Self.columns)).rounded())
                var on = Path(), off = Path()
                for c in 0..<Self.columns {
                    for r in 0..<2 {
                        let rect = CGRect(x: CGFloat(c) * 4, y: CGFloat(r) * 4, width: 3, height: 3)
                        if c < lit { on.addRect(rect) } else { off.addRect(rect) }
                    }
                }
                context.fill(off, with: .color(Palette.hairline))
                context.fill(on, with: .color(Palette.primary))
            }
            .frame(width: CGFloat(Self.columns) * 4 - 1, height: 7)
            Text("\(Int((value * 100).rounded()))").font(.figures(10)).foregroundStyle(Palette.muted).frame(width: 20, alignment: .trailing)
        }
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
                        .font(.icon)
                        .foregroundStyle(Palette.primary)
                        .frame(width: 32, height: 32)
                        .background(.black.opacity(0.6), in: Circle())
                        .opacity(hovering ? 1 : 0)
                }
                .frame(width: 44, height: 44)
                Text(player.appName)
                    .font(.text(10))
                    .foregroundStyle(highlighted || hovering ? Palette.primary : Palette.secondary)
            }
            .padding(4)
        }
        .buttonStyle(QuietButton(shape: RoundedRectangle(cornerRadius: 12, style: .continuous)))
        .onHover { hovering = $0 }
        .animation(Motion.quick, value: hovering)
        .help("Play in \(player.appName)")
    }
}
