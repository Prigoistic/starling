public struct CPUTicks: Equatable, Sendable {
    public var busy: UInt64
    public var total: UInt64

    public init(busy: UInt64, total: UInt64) {
        self.busy = busy
        self.total = total
    }

    public func usage(since earlier: CPUTicks) -> Double {
        guard total > earlier.total, busy >= earlier.busy else { return 0 }
        return min(1, Double(busy - earlier.busy) / Double(total - earlier.total))
    }
}

public struct ProcessSample: Equatable, Sendable {
    public var name: String
    public var cpuNanos: UInt64

    public init(name: String, cpuNanos: UInt64) {
        self.name = name
        self.cpuNanos = cpuNanos
    }
}

public struct ProcessLoad: Equatable, Sendable {
    public var pid: Int32
    public var name: String
    public var percent: Double
}

public func busiestProcesses(previous: [Int32: ProcessSample], current: [Int32: ProcessSample], elapsedNanos: UInt64, limit: Int) -> [ProcessLoad] {
    guard elapsedNanos > 0 else { return [] }
    return current.compactMap { pid, now -> ProcessLoad? in
        guard let before = previous[pid], now.cpuNanos > before.cpuNanos else { return nil }
        return ProcessLoad(pid: pid, name: now.name, percent: Double(now.cpuNanos - before.cpuNanos) / Double(elapsedNanos) * 100)
    }
    .sorted { $0.percent > $1.percent }
    .prefix(limit)
    .map { $0 }
}
