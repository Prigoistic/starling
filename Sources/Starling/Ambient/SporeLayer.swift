import StarlingCore
import SwiftUI

struct SporeLayer: View {
    var spawning: Bool
    var tint: Color
    var innerWidth: CGFloat
    var height: CGFloat

    @State private var field: SporeField
    @State private var rng = SplitMix64(seed: .random(in: 0...UInt64.max))

    private static let pitch: CGFloat = 4
    private static let cell: CGFloat = 3
    private static let margin = CGFloat(SporeField.lifeRange.upperBound + 1) * pitch

    init(spawning: Bool, tint: Color, innerWidth: CGFloat, height: CGFloat) {
        self.spawning = spawning
        self.tint = tint
        self.innerWidth = innerWidth
        self.height = height
        _field = State(initialValue: SporeField(rows: Int(height / Self.pitch)))
    }

    var body: some View {
        Canvas { [field] context, _ in
            let top = (height - CGFloat(field.rows) * Self.pitch) / 2
            for spore in field.spores {
                let x = switch spore.side {
                case .left: Self.margin - CGFloat(spore.hop + 1) * Self.pitch
                case .right: Self.margin + innerWidth + CGFloat(spore.hop) * Self.pitch + 1
                }
                let rect = CGRect(x: x, y: top + CGFloat(spore.row) * Self.pitch, width: Self.cell, height: Self.cell)
                context.fill(Path(rect), with: .color(tint.opacity(spore.opacity)))
            }
        }
        .frame(width: innerWidth + 2 * Self.margin, height: height)
        .allowsHitTesting(false)
        .task(id: spawning) {
            while (spawning || !field.spores.isEmpty) && !Task.isCancelled {
                if field.spores.isEmpty {
                    try? await Task.sleep(for: .seconds(Double.random(in: 1...3, using: &rng)))
                    guard spawning, !Task.isCancelled else { return }
                    field.spawn(using: &rng)
                } else {
                    try? await Task.sleep(for: .milliseconds(125))
                    field.step(spawning: spawning, using: &rng)
                }
            }
        }
    }
}
