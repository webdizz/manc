import Testing
@testable import mancCore

final class FakeSource: TickSource, @unchecked Sendable {
    private var values: [[CPUTicks]]
    private var index = 0
    var readCount = 0
    
    init(_ values: [[CPUTicks]]) {
        self.values = values
    }
    
    init(repeating: [CPUTicks]) {
        self.values = Array(repeating: repeating, count: 10_000)
    }
    
    func read() -> [CPUTicks] {
        readCount += 1
        guard index < values.count else { return values.last ?? [] }
        let result = values[index]
        index += 1
        return result
    }
}

@MainActor @Test func initEstablishesBaseline() {
    let m = CPUMonitor(source: FakeSource([[CPUTicks(user: 0, system: 0, idle: 0, nice: 0), CPUTicks(user: 0, system: 0, idle: 0, nice: 0)]]))
    #expect(m.loads == [0, 0])
    #expect(m.total == 0)
}

@MainActor @Test func sampleUpdatesLoadsAndTotal() {
    let m = CPUMonitor(source: FakeSource([[CPUTicks(user: 0, system: 0, idle: 0, nice: 0), CPUTicks(user: 0, system: 0, idle: 0, nice: 0)], [CPUTicks(user: 100, system: 0, idle: 0, nice: 0), CPUTicks(user: 0, system: 0, idle: 100, nice: 0)]]))
    m.sample()
    #expect(m.loads == [1.0, 0.0])
    #expect(m.total == 0.5)
}

@MainActor @Test func emptySourceGivesZeroTotal() {
    let m = CPUMonitor(source: FakeSource([[]]))
    #expect(m.loads.isEmpty)
    #expect(m.total == 0)
}

@MainActor @Test func startSamplesPeriodically() async throws {
    let src = FakeSource(repeating: [CPUTicks(user: 0, system: 0, idle: 0, nice: 0)])
    let m = CPUMonitor(source: src)
    m.start(interval: .milliseconds(20), tolerance: .zero)
    m.start(interval: .milliseconds(20), tolerance: .zero)  // second call is a no-op
    try await Task.sleep(for: .milliseconds(150))
    m.stop()
    let calls = src.readCount
    #expect(calls >= 3 && calls <= 10)              // 1 init + ~7 ticks, a double loop would give ~14
    try await Task.sleep(for: .milliseconds(60))
    // After stopping, give a small window for one potential extra read
    #expect(src.readCount <= calls + 1)             // stopped (allowing one race condition read)
}

@MainActor @Test func startWithDefaultsStillSamples() async throws {
    let src = FakeSource(repeating: [CPUTicks(user: 0, system: 0, idle: 0, nice: 0)])
    let m = CPUMonitor(source: src)
    m.start()
    try await Task.sleep(for: .milliseconds(1500))
    m.stop()
    #expect(src.readCount >= 2)
}
