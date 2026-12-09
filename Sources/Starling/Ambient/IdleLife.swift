import StarlingCore
import SwiftUI

struct IdleLife: View {
    @State private var rng: SplitMix64
    @State private var life: LifeGrid

    private static let pitch: CGFloat = 4
    private static let cell: CGFloat = 3

    init() {
        var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
        _life = State(initialValue: LifeGrid(rows: 4, columns: 3, using: &rng))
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
            context.fill(dim, with: .color(.white.opacity(0.05)))
            context.fill(lit, with: .color(.white.opacity(0.35)))
        }
        .frame(width: 3 * Self.pitch - 1, height: 4 * Self.pitch - 1)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                life.step(using: &rng)
            }
        }
    }
}
