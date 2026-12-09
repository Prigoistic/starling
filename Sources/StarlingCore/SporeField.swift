public struct Spore: Equatable, Sendable {
    public enum Side: Sendable { case left, right }

    public var side: Side
    public var row: Int
    public var hop: Int
    public var life: Int

    public var opacity: Double { 1 - Double(hop) / Double(life + 1) }
}

public struct SporeField: Equatable, Sendable {
    public static let spawnChance = 1.0 / 16
    public static let lifeRange = 4...6

    public let rows: Int
    public private(set) var spores: [Spore] = []

    public init(rows: Int) {
        self.rows = rows
    }

    public mutating func step<R: RandomNumberGenerator>(spawning: Bool, using rng: inout R) {
        spores = spores.compactMap { spore in
            var s = spore
            s.hop += 1
            return s.hop > s.life ? nil : s
        }
        guard spawning, Double.random(in: 0..<1, using: &rng) < Self.spawnChance else { return }
        spawn(using: &rng)
    }

    public mutating func spawn<R: RandomNumberGenerator>(using rng: inout R) {
        guard rows > 0 else { return }
        spores.append(Spore(
            side: Bool.random(using: &rng) ? .left : .right,
            row: Int.random(in: 0..<rows, using: &rng),
            hop: 0,
            life: Int.random(in: Self.lifeRange, using: &rng)
        ))
    }
}
