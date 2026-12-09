public struct Dissolve: Equatable, Sendable {
    public static let duration = 0.8
    public static let fallCells = 6.0
    public static let dropCells = 3.0

    public struct Cell: Equatable, Sendable {
        public var offset: Int
        public var alpha: Double
    }

    public let side: Int
    private let outDelay: [Double]
    private let inDelay: [Double]

    public init<R: RandomNumberGenerator>(side: Int, using rng: inout R) {
        self.side = side
        let count = side * side
        outDelay = (0..<count).map { _ in Double.random(in: 0...0.35, using: &rng) }
        inDelay = (0..<count).map { _ in Double.random(in: 0.3...0.55, using: &rng) }
    }

    public func outgoing(_ index: Int, at t: Double) -> Cell {
        let p = progress(t, start: outDelay[index], length: 0.4)
        return Cell(offset: Int((p * p * Self.fallCells).rounded()), alpha: 1 - p)
    }

    public func incoming(_ index: Int, at t: Double) -> Cell {
        let p = progress(t, start: inDelay[index], length: 0.25)
        return Cell(offset: -Int(((1 - p) * Self.dropCells).rounded()), alpha: p)
    }

    private func progress(_ t: Double, start: Double, length: Double) -> Double {
        min(max((t - start) / length, 0), 1)
    }
}
