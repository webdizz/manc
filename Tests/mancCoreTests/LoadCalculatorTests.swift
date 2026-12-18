import Testing
@testable import mancCore

@Test func firstSampleIsAllZero() {
    var calculator = LoadCalculator()
    #expect(calculator.update([ticks(10, 10, 80), ticks(5, 5, 90)]) == [0, 0])
}

@Test func computesPerCoreLoad() {
    var calculator = LoadCalculator()
    _ = calculator.update([ticks(0, 0, 0), ticks(0, 0, 0)])
    // busy 50/100 on core 0, 0/100 on core 1
    #expect(calculator.update([ticks(30, 20, 50), ticks(0, 0, 100)]) == [0.5, 0.0])
}

@Test func niceCountsAsBusy() {
    var calculator = LoadCalculator()
    _ = calculator.update([CPUTicks(user: 0, system: 0, idle: 0, nice: 0)])
    #expect(calculator.update([CPUTicks(user: 0, system: 0, idle: 75, nice: 25)]) == [0.25])
}

@Test func identicalSamplesGiveZeroNotNaN() {
    var calculator = LoadCalculator()
    _ = calculator.update([ticks(10, 10, 10)])
    let result = calculator.update([ticks(10, 10, 10)])
    #expect(result == [0])
    #expect(!result[0].isNaN)
}

@Test func handlesUInt32Wraparound() {
    var calculator = LoadCalculator()
    _ = calculator.update([ticks(UInt32.max - 9, 0, UInt32.max - 9)])
    // +20 busy, +20 idle across the wrap
    #expect(calculator.update([ticks(10, 0, 10)]) == [0.5])
}

@Test func coreCountChangeResetsBaseline() {
    var calculator = LoadCalculator()
    _ = calculator.update([ticks(0, 0, 0), ticks(0, 0, 0)])
    #expect(calculator.update([ticks(50, 0, 50)]) == [0])
    #expect(calculator.update([ticks(100, 0, 100)]) == [0.5])
}

@Test func emptyInputReturnsEmpty() {
    var calculator = LoadCalculator()
    #expect(calculator.update([]) == [])
}

private func ticks(_ user: UInt32, _ system: UInt32, _ idle: UInt32) -> CPUTicks {
    CPUTicks(user: user, system: system, idle: idle, nice: 0)
}
