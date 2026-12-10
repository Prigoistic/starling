import AppKit
import StarlingCore
import SwiftUI

struct Equalizer: View {
    var isPlaying: Bool
    var tint: Color

    @State private var levels = [1, 3, 2, 4]

    private static let rows = 5
    private static let cell: CGFloat = 3
    private static let gap: CGFloat = 1

    var body: some View {
        Canvas { [levels] context, size in
            var lit = Path(), dim = Path()
            for (c, level) in levels.enumerated() {
                for r in 0..<Self.rows {
                    let rect = CGRect(x: CGFloat(c) * (Self.cell + Self.gap), y: size.height - CGFloat(r + 1) * (Self.cell + Self.gap) + Self.gap, width: Self.cell, height: Self.cell)
                    if r < (isPlaying ? level : 1) { lit.addRect(rect) } else { dim.addRect(rect) }
                }
            }
            context.fill(dim, with: .color(.white.opacity(0.08)))
            context.fill(lit, with: .color(tint))
        }
        .frame(width: 4 * (Self.cell + Self.gap) - Self.gap, height: CGFloat(Self.rows) * (Self.cell + Self.gap) - Self.gap)
        .task(id: isPlaying) {
            while isPlaying, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(125))
                levels = levels.map { min(Self.rows, max(1, $0 + Int.random(in: -2...2))) }
            }
        }
    }
}

struct CoverArt: View {
    var image: NSImage?
    var size: CGFloat
    var corner: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(.white.opacity(0.12))
                    .overlay(Image(systemName: "music.note").foregroundStyle(.white.opacity(0.6)))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(.white.opacity(0.1), lineWidth: 1))
    }
}

struct Marquee: View {
    var text: String
    var font: Font

    @State private var textWidth: CGFloat = 0
    @State private var boxWidth: CGFloat = 0

    private let gap: CGFloat = 36
    private let speed: Double = 28

    var body: some View {
        let overflow = textWidth > boxWidth + 1
        TimelineView(.animation(paused: !overflow)) { context in
            let cycle = Double(textWidth + gap)
            let offset = overflow ? -(context.date.timeIntervalSinceReferenceDate * speed).truncatingRemainder(dividingBy: cycle) : 0
            HStack(spacing: gap) {
                label.background(GeometryReader { g in Color.clear.onAppear { textWidth = g.size.width }.onChange(of: g.size.width) { textWidth = $1 } })
                if overflow { label }
            }
            .offset(x: offset)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GeometryReader { g in Color.clear.onAppear { boxWidth = g.size.width }.onChange(of: g.size.width) { boxWidth = $1 } })
        .clipped()
        .mask {
            if overflow {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.05), .init(color: .black, location: 0.95), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
            } else {
                Rectangle()
            }
        }
    }

    private var label: some View {
        Text(text).font(font).lineLimit(1).fixedSize()
    }
}

struct Scrubber: View {
    var snapshot: Snapshot
    var tint: Color
    var onSeek: (TimeInterval) -> Void

    @Environment(Ambient.self) private var ambient
    @State private var dragFraction: Double?
    @State private var grid = CellGrid(rows: rows, columns: 0)
    @State private var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
    @State private var now = Date.now

    private static let rows = 4
    private static let cell: CGFloat = 3
    private static let gap: CGFloat = 1
    private static let tick = Duration.milliseconds(125)

    private var duration: Double { max(snapshot.track.duration, 1) }
    private var fraction: Double { min(max(dragFraction ?? snapshot.position(at: now) / duration, 0), 1) }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { g in
                Canvas { [grid, fraction] context, _ in draw(grid, progress: fraction, in: context) }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged {
                            dragFraction = min(max($0.location.x / g.size.width, 0), 1)
                            grid.step(progress: fraction, using: &rng)
                        }
                        .onEnded { _ in
                            onSeek(fraction * duration)
                            dragFraction = nil
                        })
                    .onAppear { resize(to: g.size.width) }
                    .onChange(of: g.size.width) { resize(to: $1) }
                    .onChange(of: snapshot.state) { _, state in
                        guard state == .playing, ambient.policy.ripple else { return }
                        grid.startRipple(at: grid.playheadColumn(progress: fraction))
                    }
                    .opacity(snapshot.state == .playing ? 1 : 0.5)
                    .animation(.easeOut(duration: 0.3), value: snapshot.state)
            }
            .frame(height: CGFloat(Self.rows) * (Self.cell + Self.gap) - Self.gap)
            HStack {
                Text(clock(fraction * duration))
                Spacer()
                Text("-" + clock(duration - fraction * duration))
            }
            .font(.system(size: 10, weight: .medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.5))
        }
        .task(id: snapshot) {
            now = .now
            while snapshot.state == .playing, !Task.isCancelled {
                try? await Task.sleep(for: Self.tick)
                now = .now
                if dragFraction == nil { grid.step(progress: fraction, using: &rng) }
            }
        }
    }

    private func resize(to width: CGFloat) {
        let columns = max(1, Int((width + Self.gap) / (Self.cell + Self.gap)))
        guard columns != grid.columns else { return }
        grid = CellGrid(rows: Self.rows, columns: columns)
        for _ in 0..<24 { grid.step(progress: fraction, using: &rng) }
    }

    private func draw(_ grid: CellGrid, progress: Double, in context: GraphicsContext) {
        guard grid.columns > 0 else { return }
        let head = grid.playheadColumn(progress: progress)
        var empty = Path(), played = Path(), ahead = Path(), playhead = Path()
        for r in 0..<grid.rows {
            for c in 0..<grid.columns {
                let rect = CGRect(x: CGFloat(c) * (Self.cell + Self.gap), y: CGFloat(r) * (Self.cell + Self.gap), width: Self.cell, height: Self.cell)
                if c == head { playhead.addRect(rect) }
                else if !grid[r, c] { empty.addRect(rect) }
                else if c < head { played.addRect(rect) }
                else { ahead.addRect(rect) }
            }
        }
        context.fill(empty, with: .color(.white.opacity(0.07)))
        context.fill(ahead, with: .color(.white.opacity(0.3)))
        context.fill(played, with: .color(.white.opacity(0.85)))
        context.fill(playhead, with: .color(tint))
        guard let ripple = grid.ripple else { return }
        for c in 0..<grid.columns {
            let glow = ripple.glow(at: c)
            guard glow > 0 else { continue }
            var column = Path()
            for r in 0..<grid.rows {
                column.addRect(CGRect(x: CGFloat(c) * (Self.cell + Self.gap), y: CGFloat(r) * (Self.cell + Self.gap), width: Self.cell, height: Self.cell))
            }
            context.fill(column, with: .color(tint.opacity(glow)))
        }
    }

    private func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

struct ControlButton: View {
    var symbol: String
    var size: CGFloat
    var action: () -> Void

    @State private var taps = 0
    @State private var hovering = false

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: taps)
                .frame(width: size * 2, height: size * 2)
                .background(Circle().fill(.white.opacity(hovering ? 0.12 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}
