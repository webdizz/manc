import Testing
@testable import mancCore

@Suite struct SamplingGateTests {
    @Test func startsActive() {
        #expect(SamplingGate().isActive)
    }

    @Test func sleepMakesInactiveAndWakeRestores() {
        var gate = SamplingGate()
        #expect(gate.screensDidSleep() == true)
        #expect(!gate.isActive)
        #expect(gate.screensDidWake() == true)
        #expect(gate.isActive)
    }

    @Test func wakeAfterSleepAndResignStaysInactiveUntilBecomeActive() {
        var gate = SamplingGate()
        gate.screensDidSleep()
        gate.sessionDidResign()
        #expect(gate.screensDidWake() == false)
        #expect(!gate.isActive)
        #expect(gate.sessionDidBecomeActive() == true)
        #expect(gate.isActive)
    }

    @Test func repeatedEventReturnsFalseAndKeepsState() {
        var gate = SamplingGate()
        #expect(gate.screensDidSleep() == true)
        #expect(gate.screensDidSleep() == false)
        #expect(!gate.isActive)
        #expect(gate.sessionDidResign() == false)
        #expect(gate.screensDidWake() == false)
        #expect(gate.sessionDidBecomeActive() == true)
        #expect(gate.sessionDidBecomeActive() == false)
        #expect(gate.isActive)
    }
}
