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

    @Test func actionFollowsActiveState() {
        var gate = SamplingGate()
        #expect(gate.action == .resume)
        gate.screensDidSleep()
        #expect(gate.action == .pause)
        gate.screensDidWake()
        #expect(gate.action == .resume)
    }
}

@Suite struct SamplingGateEventTests {
    @Test func handleMapsEventsAndReportsTransitionsOnly() {
        var gate = SamplingGate()
        let r978 = gate.handle(.screensDidSleep)
        #expect(r978)
        #expect(gate.action == .pause)
        let r58 = gate.handle(.sessionDidResign)
        #expect(!r58)
        let r854 = gate.handle(.screensDidWake)
        #expect(!r854)
        #expect(gate.action == .pause)
        let r641 = gate.handle(.sessionDidBecomeActive)
        #expect(r641)
        #expect(gate.action == .resume)
    }
}
