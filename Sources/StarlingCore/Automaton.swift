public struct Automaton: Equatable, Sendable {
    public enum Rule: Sendable, CaseIterable {
        case life, brain

        var seedDensity: Double { self == .life ? 0.4 : 0.12 }
    }

    public enum Cell: UInt8, Sendable {
        case off, on, dying
    }

    public static let patience = 6

    public let rule: Rule
    public let rows: Int
    public let columns: Int
    public private(set) var cells: [Cell]
    private var previous: [Cell] = []
    private var stagnant = 0

    public init<R: RandomNumberGenerator>(rule: Rule, rows: Int, columns: Int, using rng: inout R) {
        self.init(rule: rule, rows: rows, columns: columns, cells: [])
        reseed(using: &rng)
    }

    public init(rule: Rule, rows: Int, columns: Int, cells: [Cell]) {
        self.rule = rule
        self.rows = rows
        self.columns = columns
        self.cells = cells
    }

    public subscript(row: Int, column: Int) -> Cell {
        cells[row * columns + column]
    }

    public mutating func step<R: RandomNumberGenerator>(using rng: inout R) {
        var next = cells
        for r in 0..<rows {
            for c in 0..<columns {
                let n = liveNeighbours(r, c)
                next[r * columns + c] = switch (rule, self[r, c]) {
                case (.life, .on): n == 2 || n == 3 ? .on : .off
                case (.life, _): n == 3 ? .on : .off
                case (.brain, .on): .dying
                case (.brain, .dying): .off
                case (.brain, .off): n == 2 ? .on : .off
                }
            }
        }
        stagnant = next == cells || next == previous ? stagnant + 1 : 0
        previous = cells
        cells = next
        if !cells.contains(.on) || stagnant >= Self.patience { reseed(using: &rng) }
    }

    private mutating func reseed<R: RandomNumberGenerator>(using rng: inout R) {
        cells = (0..<rows * columns).map { _ in Double.random(in: 0..<1, using: &rng) < rule.seedDensity ? .on : .off }
        if !cells.contains(.on) { cells[Int.random(in: 0..<cells.count, using: &rng)] = .on }
        previous = []
        stagnant = 0
    }

    private func liveNeighbours(_ r: Int, _ c: Int) -> Int {
        var count = 0
        for dr in -1...1 {
            for dc in -1...1 where (dr != 0 || dc != 0) && self[(r + dr + rows) % rows, (c + dc + columns) % columns] == .on {
                count += 1
            }
        }
        return count
    }
}
