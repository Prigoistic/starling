import AppKit
import StarlingCore
import SwiftUI

struct Equalizer: View {
    var isPlaying: Bool
    var tint: Color

    private static let phases: [Double] = [0, 1.7, 3.1, 4.4]
    private static let speeds: [Double] = [7.1, 9.3, 6.2, 8.4]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2.5) {
                ForEach(0..<4, id: \.self) { i in
                    let wave = (sin(t * Self.speeds[i] + Self.phases[i]) + sin(t * Self.speeds[i] * 0.53)) / 4 + 0.5
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: isPlaying ? 4 + 12 * wave : 3)
                }
            }
            .frame(height: 16)
            .animation(.spring(response: 0.3), value: isPlaying)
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

    @State private var dragFraction: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let duration = max(snapshot.track.duration, 1)
            let live = snapshot.position(at: context.date) / duration
            let fraction = min(max(dragFraction ?? live, 0), 1)
            VStack(spacing: 3) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule().fill(tint).frame(width: g.size.width * fraction)
                    }
                    .frame(height: dragFraction == nil ? 4 : 6)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { dragFraction = $0.location.x / g.size.width }
                        .onEnded { value in
                            let f = min(max(value.location.x / g.size.width, 0), 1)
                            onSeek(f * duration)
                            dragFraction = nil
                        })
                    .animation(.easeOut(duration: 0.15), value: dragFraction == nil)
                }
                .frame(height: 10)
                HStack {
                    Text(clock(fraction * duration))
                    Spacer()
                    Text("-" + clock(duration - fraction * duration))
                }
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.5))
            }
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
