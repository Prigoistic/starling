public struct LifeGrid: Equatable, Sendable {
    public static let seedDensity = 0.4
    public static let patience = 6

    public let rows: Int
    public let columns: Int
    public private(set) var cells: [Bool]
    private var previous: [Bool] = []
    private var stagnant = 0

    public init<R: RandomNumberGenerator>(rows: Int, columns: Int, using rng: inout R) {
        self.rows = rows
        self.columns = columns
        cells = []
        reseed(using: &rng)
    }

    public subscript(row: Int, column: Int) -> Bool {
        cells[row * columns + column]
    }

    public mutating func step<R: RandomNumberGenerator>(using rng: inout R) {
        var next = cells
        for r in 0..<rows {
            for c in 0..<columns {
                let n = neighbours(r, c)
                next[r * columns + c] = self[r, c] ? (n == 2 || n == 3) : n == 3
            }
        }
        stagnant = next == cells || next == previous ? stagnant + 1 : 0
        previous = cells
        cells = next
        if !cells.contains(true) || stagnant >= Self.patience { reseed(using: &rng) }
    }

    private mutating func reseed<R: RandomNumberGenerator>(using rng: inout R) {
        cells = (0..<rows * columns).map { _ in Double.random(in: 0..<1, using: &rng) < Self.seedDensity }
        previous = []
        stagnant = 0
    }

    private func neighbours(_ r: Int, _ c: Int) -> Int {
        var count = 0
        for dr in -1...1 {
            for dc in -1...1 where (dr != 0 || dc != 0) && self[(r + dr + rows) % rows, (c + dc + columns) % columns] {
                count += 1
            }
        }
        return count
    }
}
