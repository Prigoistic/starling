import StarlingCore
import SwiftUI

struct IdleLife: View {
    var rows: Int
    var columns: Int
    var tint: Color

    @State private var rng: SplitMix64
    @State private var life: Automaton

    private static let pitch: CGFloat = 4
    private static let cell: CGFloat = 3

    init(rows: Int, columns: Int, tint: Color) {
        self.rows = rows
        self.columns = columns
        self.tint = tint
        var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
        _life = State(initialValue: Automaton(rule: .life, rows: rows, columns: columns, using: &rng))
        _rng = State(initialValue: rng)
    }

    var body: some View {
        Canvas { [life] context, _ in
            var lit = Path(), dim = Path()
            for r in 0..<life.rows {
                for c in 0..<life.columns {
                    let rect = CGRect(x: CGFloat(c) * Self.pitch, y: CGFloat(r) * Self.pitch, width: Self.cell, height: Self.cell)
                    if life[r, c] == .on { lit.addRect(rect) } else { dim.addRect(rect) }
                }
            }
            context.fill(dim, with: .color(Palette.hairline))
            context.fill(lit, with: .color(tint))
        }
        .frame(width: CGFloat(columns) * Self.pitch - 1, height: CGFloat(rows) * Self.pitch - 1)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                life.step(using: &rng)
            }
        }
    }
}
