public struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public struct Ripple: Equatable, Sendable {
    public var origin: Int
    public var radius: Int
}

public struct CellGrid: Equatable, Sendable {
    public let rows: Int
    public let columns: Int
    public private(set) var cells: [Bool]
    public private(set) var ripple: Ripple?

    public static let playedBirth = 0.14
    public static let unplayedBirth = 0.004
    public static let unplayedDeath = 0.45

    public init(rows: Int, columns: Int) {
        self.rows = rows
        self.columns = columns
        cells = Array(repeating: false, count: rows * columns)
    }

    public subscript(row: Int, column: Int) -> Bool {
        cells[row * columns + column]
    }

    public func playheadColumn(progress: Double) -> Int {
        min(columns - 1, max(0, Int((progress * Double(columns)).rounded(.down))))
    }

    public mutating func startRipple(at column: Int) {
        ripple = Ripple(origin: column, radius: 0)
    }

    public mutating func step<R: RandomNumberGenerator>(progress: Double, using rng: inout R) {
        let head = playheadColumn(progress: progress)
        var next = cells
        for r in 0..<rows {
            for c in 0..<columns {
                let alive = self[r, c]
                let n = neighbours(r, c)
                var live = alive ? (n == 2 || n == 3) : n == 3
                let roll = Double.random(in: 0..<1, using: &rng)
                if c <= head {
                    live = live || roll < Self.playedBirth
                } else {
                    live = live ? roll >= Self.unplayedDeath : roll < Self.unplayedBirth
                }
                next[r * columns + c] = live
            }
        }
        if var ripple {
            for c in 0..<columns where abs(c - ripple.origin) == ripple.radius || abs(c - ripple.origin) == ripple.radius - 1 {
                for r in 0..<rows { next[r * columns + c] = true }
            }
            ripple.radius += 1
            self.ripple = ripple.radius > columns ? nil : ripple
        }
        cells = next
    }

    private func neighbours(_ r: Int, _ c: Int) -> Int {
        var count = 0
        for dr in -1...1 {
            for dc in -1...1 where dr != 0 || dc != 0 {
                let rr = (r + dr + rows) % rows
                let cc = c + dc
                if cc >= 0, cc < columns, self[rr, cc] { count += 1 }
            }
        }
        return count
    }
}
