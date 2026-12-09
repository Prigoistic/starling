public struct Runner: Equatable, Sendable {
    public struct Obstacle: Equatable, Sendable {
        public var column: Int
        public var height: Int
    }

    public enum Activity: Equatable, Sendable {
        case running
        case jumping(Int)
        case pecking(Int)
    }

    public static let birdColumn = 2
    public static let birdWidth = 6
    public static let jumpArc = [1, 2, 3, 3, 4, 4, 4, 4, 3, 3, 2, 1]
    static let takeoffDistance = 2
    static let peckSteps = 18
    static let peckChance = 1.0 / 80
    static let spawnGap = 18...40

    public let columns: Int
    public private(set) var activity: Activity = .running
    public private(set) var obstacles: [Obstacle] = []
    public private(set) var tick = 0
    private var untilSpawn: Int

    public init<R: RandomNumberGenerator>(columns: Int, using rng: inout R) {
        self.columns = columns
        untilSpawn = Int.random(in: Self.spawnGap, using: &rng) / 2
    }

    public var lift: Int {
        if case .jumping(let i) = activity { return Self.jumpArc[i] }
        return 0
    }

    public var collides: Bool {
        obstacles.contains { $0.column >= Self.birdColumn && $0.column < Self.birdColumn + Self.birdWidth && lift < $0.height }
    }

    public mutating func step<R: RandomNumberGenerator>(using rng: inout R) {
        tick += 1
        switch activity {
        case .pecking(let left):
            activity = left > 1 ? .pecking(left - 1) : .running
            return
        case .jumping(let i):
            activity = i + 1 < Self.jumpArc.count ? .jumping(i + 1) : .running
        case .running:
            let front = Self.birdColumn + Self.birdWidth
            if obstacles.contains(where: { $0.column - front == Self.takeoffDistance }) {
                activity = .jumping(0)
            } else if !obstacles.contains(where: { $0.column >= front && $0.column - front < 10 }), Double.random(in: 0..<1, using: &rng) < Self.peckChance {
                activity = .pecking(Self.peckSteps)
                return
            }
        }
        obstacles = obstacles.map { Obstacle(column: $0.column - 1, height: $0.height) }.filter { $0.column >= 0 }
        untilSpawn -= 1
        if untilSpawn <= 0 {
            obstacles.append(Obstacle(column: columns - 1, height: Int.random(in: 1...2, using: &rng)))
            untilSpawn = Int.random(in: Self.spawnGap, using: &rng)
        }
    }
}
