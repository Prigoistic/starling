import StarlingCore
import SwiftUI

struct AmbientField: View {
    var tint: Color
    var size: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rng: SplitMix64
    @State private var field: Automaton
    @State private var glow: [Float]

    private static let pitch: CGFloat = 14
    private static let cell: CGFloat = 10
    private static let levels = 6

    init(rule: Automaton.Rule, tint: Color, size: CGSize) {
        self.tint = tint
        self.size = size
        var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
        let field = Automaton(rule: rule, rows: Int(size.height / Self.pitch) + 1, columns: Int(size.width / Self.pitch) + 1, using: &rng)
        _field = State(initialValue: field)
        _glow = State(initialValue: field.cells.map { $0 == .on ? 1 : 0 })
        _rng = State(initialValue: rng)
    }

    var body: some View {
        Canvas { [glow, field] context, _ in
            var paths = Array(repeating: Path(), count: Self.levels)
            for r in 0..<field.rows {
                for c in 0..<field.columns {
                    let level = Int(glow[r * field.columns + c] * Float(Self.levels - 1) + 0.5)
                    guard level > 0 else { continue }
                    paths[level].addRect(CGRect(x: CGFloat(c) * Self.pitch, y: CGFloat(r) * Self.pitch, width: Self.cell, height: Self.cell))
                }
            }
            for level in 1..<Self.levels {
                context.fill(paths[level], with: .color(tint.opacity(Double(level) / Double(Self.levels - 1) * 0.42)))
            }
        }
        .frame(width: size.width, height: size.height)
        .task {
            let interval: Duration = reduceMotion ? .seconds(1) : field.rule == .life ? .milliseconds(220) : .milliseconds(140)
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                field.step(using: &rng)
                glow = zip(field.cells, glow).map { cell, old in
                    switch cell {
                    case .on: 1
                    case .dying: 0.6
                    case .off: old * 0.72
                    }
                }
            }
        }
    }
}
