import AppKit
import StarlingCore
import SwiftUI

struct DissolvingCover: View {
    var image: NSImage?
    var change: CoverChange?
    var size: CGFloat
    var corner: CGFloat

    @State private var plan: Dissolve?

    var body: some View {
        Group {
            if let change, let plan {
                TimelineView(.animation(minimumInterval: 1 / 15)) { context in
                    let t = context.date.timeIntervalSince(change.startedAt)
                    Canvas { ctx, _ in draw(change, plan, at: t, in: ctx) }
                }
                .frame(width: size, height: size)
            } else {
                CoverArt(image: image, size: size, corner: corner)
            }
        }
        .task(id: change?.startedAt) {
            guard let change, Date.now.timeIntervalSince(change.startedAt) < Dissolve.duration else { return }
            var rng = SplitMix64(seed: .random(in: 0...UInt64.max))
            plan = Dissolve(side: CoverChange.side, using: &rng)
            try? await Task.sleep(for: .seconds(Dissolve.duration - Date.now.timeIntervalSince(change.startedAt)))
            plan = nil
        }
    }

    private func draw(_ change: CoverChange, _ plan: Dissolve, at t: Double, in context: GraphicsContext) {
        let side = CoverChange.side
        let pitch = size / CGFloat(side)
        let inset = max(0.5, pitch * 0.12)
        for i in 0..<side * side {
            let x = CGFloat(i % side) * pitch
            let y = CGFloat(i / side) * pitch
            for (colors, cell) in [(change.from, plan.outgoing(i, at: t)), (change.to, plan.incoming(i, at: t))] where cell.alpha > 0 && i < colors.count {
                let rect = CGRect(x: x, y: y + CGFloat(cell.offset) * pitch, width: pitch, height: pitch).insetBy(dx: inset, dy: inset)
                context.fill(Path(rect), with: .color(Color(nsColor: colors[i]).opacity(cell.alpha)))
            }
        }
    }
}
