import StarlingCore
import SwiftUI

struct RunnerView: View {
    var width: CGFloat
    var height: CGFloat

    @State private var rng: SplitMix64
    @State private var runner: Runner

    private static let pitch: CGFloat = 4
    private static let cell: CGFloat = 3
    private static let beak = Color(red: 1, green: 0.76, blue: 0.22)

    private static let standing = ["...##.", "..#.#b", "#####.", ".###..", "..#.#."]
    private static let striding = ["...##.", "..#.#b", "#####.", ".###..", ".#..#."]
    private static let airborne = ["...##.", "..#.#b", "######", ".###..", "......"]
    private static let pecking = ["......", "##....", "#####.", ".####.", "..#.#b"]

    init(width: CGFloat, height: CGFloat) {
        self.width = width
        self.height = height
        var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
        _runner = State(initialValue: Runner(columns: Int(width / Self.pitch), using: &rng))
        _rng = State(initialValue: rng)
    }

    var body: some View {
        Canvas { [runner] context, size in
            let rows = Int(size.height / Self.pitch)
            let ground = rows - 1
            var dirt = Path(), sprouts = Path(), body = Path(), beak = Path()
            for c in stride(from: (runner.tick % 2 == 0 ? 0 : 1), to: runner.columns, by: 2) {
                dirt.addRect(rect(row: ground, column: c))
            }
            for o in runner.obstacles {
                for h in 0..<o.height { sprouts.addRect(rect(row: ground - 1 - h, column: o.column)) }
            }
            let sprite = sprite(for: runner)
            let top = ground - runner.lift - sprite.count
            for (r, line) in sprite.enumerated() {
                for (c, ch) in line.enumerated() where ch != "." {
                    let cell = rect(row: top + r, column: Runner.birdColumn + c)
                    if ch == "b" { beak.addRect(cell) } else { body.addRect(cell) }
                }
            }
            context.fill(dirt, with: .color(.white.opacity(0.12)))
            context.fill(sprouts, with: .color(.white.opacity(0.45)))
            context.fill(body, with: .color(.white.opacity(0.9)))
            context.fill(beak, with: .color(Self.beak))
        }
        .frame(width: width, height: height)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(125))
                runner.step(using: &rng)
            }
        }
    }

    private func rect(row: Int, column: Int) -> CGRect {
        CGRect(x: CGFloat(column) * Self.pitch, y: CGFloat(row) * Self.pitch, width: Self.cell, height: Self.cell)
    }

    private func sprite(for runner: Runner) -> [String] {
        switch runner.activity {
        case .jumping: Self.airborne
        case .pecking(let left): left / 3 % 2 == 0 ? Self.pecking : Self.standing
        case .running: runner.tick / 2 % 2 == 0 ? Self.standing : Self.striding
        }
    }
}
