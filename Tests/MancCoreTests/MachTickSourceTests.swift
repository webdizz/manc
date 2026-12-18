import Testing
import Foundation
@testable import MancCore
import Darwin

@Test func returnsOneEntryPerLogicalCPU() {
    #expect(MachTickSource().read().count == ProcessInfo.processInfo.processorCount)
}

@Test func ticksAdvance() async throws {
    let s = MachTickSource()
    let a = s.read()
    try await Task.sleep(for: .milliseconds(200))
    let b = s.read()
    let sum: ([CPUTicks]) -> UInt64 = { $0.reduce(0) { $0 + UInt64($1.user) + UInt64($1.system) + UInt64($1.idle) + UInt64($1.nice) } }
    #expect(sum(b) > sum(a))
}

@Test func repeatedReadsDoNotLeak() {
    let s = MachTickSource()
    for _ in 0..<1_000 { _ = s.read() }          // warm-up
    let before = residentBytes()
    #expect(before > 0)
    for _ in 0..<10_000 { _ = s.read() }
    let delta = residentBytes() - before
    #expect(delta < 32 * 1024 * 1024)   // parallel tests add ~4 MB of noise; a leak costs ≥16 KB per call ≈ 160 MB per 10k
}

// Test helper to read resident memory. Returns -1 on failure so the test cannot pass vacuously.
private func residentBytes() -> Int {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
    let kerr = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    return kerr == KERN_SUCCESS ? Int(info.resident_size) : -1
}
