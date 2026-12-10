import StarlingCore
import SwiftUI

enum Thinking {
    static let frames = ["·", "✢", "✳", "✶", "✻", "✽", "✻", "✶", "✳", "✢"]
    static let verbs = ["Thinking", "Pondering", "Brewing", "Musing", "Tinkering", "Conjuring", "Noodling", "Percolating", "Mulling", "Scheming"]
    static let interval = Duration.milliseconds(125)
}

struct ThinkingTicker<Content: View>: View {
    var running: Bool
    @ViewBuilder var content: (Int) -> Content

    @State private var tick = 0

    var body: some View {
        content(tick)
            .task(id: running) {
                while running, !Task.isCancelled {
                    try? await Task.sleep(for: Thinking.interval)
                    tick &+= 1
                }
            }
    }
}

struct ThinkingGlyph: View {
    var tick: Int
    var size: CGFloat
    var kind: AgentKind

    var body: some View {
        Text(Thinking.frames[tick % Thinking.frames.count])
            .font(.text(size, .medium))
            .foregroundStyle(kind.color)
            .frame(width: size * 1.2, height: size * 1.2)
    }
}

struct ShimmerText: View {
    var text: String
    var tick: Int
    var size: CGFloat

    var body: some View {
        let characters = Array(text)
        let span = characters.count + 6
        let head = tick % span - 3
        var attributed = AttributedString()
        for (i, ch) in characters.enumerated() {
            var piece = AttributedString(String(ch))
            piece.foregroundColor = abs(i - head) <= 1 ? Palette.primary : Palette.muted
            attributed.append(piece)
        }
        return Text(attributed).font(.text(size))
    }
}

extension Thinking {
    static func verb(for tick: Int) -> String {
        verbs[(tick / 32) % verbs.count] + "…"
    }
}
