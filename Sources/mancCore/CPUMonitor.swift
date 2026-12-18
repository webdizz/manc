import Observation

/// An observable CPU monitor that periodically samples load from a tick source.
@MainActor
@Observable
public final class CPUMonitor {
    public private(set) var loads: [Double] = []
    public var total: Double = 0
    
    private let source: any TickSource
    private var loadCalculator = LoadCalculator()
    private var samplingTask: Task<Void, Never>?
    
    public init(source: any TickSource = MachTickSource()) {
        self.source = source
        sample()
    }
    
    public func sample() {
        let ticks = source.read()
        loads = loadCalculator.update(ticks)
        total = loads.isEmpty ? 0 : loads.reduce(0, +) / Double(loads.count)
    }
    
    public func start(interval: Duration = .seconds(1)) {
        // Only start if no task is running
        guard samplingTask == nil else { return }
        
        samplingTask = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: interval)
                    if !Task.isCancelled {
                        await MainActor.run {
                            self.sample()
                        }
                    }
                } catch {
                    break
                }
            }
        }
    }
    
    public func stop() {
        samplingTask?.cancel()
        samplingTask = nil
    }
}
