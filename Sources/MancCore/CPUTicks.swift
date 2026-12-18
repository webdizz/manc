/// Cumulative CPU tick counters for one logical core, as reported by the kernel.
public struct CPUTicks: Equatable, Sendable {
    public var user: UInt32
    public var system: UInt32
    public var idle: UInt32
    public var nice: UInt32

    public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

/// Turns successive cumulative tick samples into per-core load in 0...1.
public struct LoadCalculator: Sendable {
    private var previous: [CPUTicks]?

    public init() {}

    /// Returns per-core load since the previous call. The first call, or a call
    /// after the core count changed, has no baseline and returns zeros.
    public mutating func update(_ samples: [CPUTicks]) -> [Double] {
        defer { previous = samples }
        guard let previous, previous.count == samples.count else {
            return Array(repeating: 0, count: samples.count)
        }
        return zip(samples, previous).map { current, last in
            // UInt32 subtraction wraps, so &- yields the correct delta across a counter wrap.
            let userDelta = current.user &- last.user
            let systemDelta = current.system &- last.system
            let niceDelta = current.nice &- last.nice
            let idleDelta = current.idle &- last.idle
            let busy = Double(userDelta) + Double(systemDelta) + Double(niceDelta)
            let total = busy + Double(idleDelta)
            guard total > 0 else { return 0 }
            return busy / total
        }
    }
}
