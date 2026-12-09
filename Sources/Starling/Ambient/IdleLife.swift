import StarlingCore
import SwiftUI

struct IdleLife: View {
    var rows: Int
    var columns: Int
    var tint: Color
    var dim = Color.white.opacity(0.08)

    @State private var rng: SplitMix64
    @State private var life: LifeGrid

    private static let pitch: CGFloat = 4
    private static let cell: CGFloat = 3

    init(rows: Int, columns: Int, tint: Color, dim: Color = .white.opacity(0.08)) {
        self.rows = rows
        self.columns = columns
        self.tint = tint
        self.dim = dim
        var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
        _life = State(initialValue: LifeGrid(rows: rows, columns: columns, using: &rng))
        _rng = State(initialValue: rng)
    }

    var body: some View {
        Canvas { [life] context, _ in
            var lit = Path(), dim = Path()
            for r in 0..<life.rows {
                for c in 0..<life.columns {
                    let rect = CGRect(x: CGFloat(c) * Self.pitch, y: CGFloat(r) * Self.pitch, width: Self.cell, height: Self.cell)
                    if life[r, c] { lit.addRect(rect) } else { dim.addRect(rect) }
                }
            }
            context.fill(dim, with: .color(self.dim))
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
