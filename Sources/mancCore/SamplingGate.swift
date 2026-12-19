/// Tracks whether sampling should run: it must pause while screens sleep
/// or the user session is resigned. Mutators return true only when
/// `isActive` changed, so callers start/stop on transitions only.
public struct SamplingGate: Sendable {
    private var screensAsleep = false
    private var sessionResigned = false

    public init() {}

    public enum Action: Sendable, Equatable { case resume, pause }

    public enum Event: Sendable, Equatable {
        case screensDidSleep, screensDidWake, sessionDidResign, sessionDidBecomeActive
    }

    /// Applies a workspace event; returns true only when `isActive` changed.
    @discardableResult
    public mutating func handle(_ event: Event) -> Bool {
        switch event {
        case .screensDidSleep: screensDidSleep()
        case .screensDidWake: screensDidWake()
        case .sessionDidResign: sessionDidResign()
        case .sessionDidBecomeActive: sessionDidBecomeActive()
        }
    }

    public var isActive: Bool { !screensAsleep && !sessionResigned }

    /// What the sampler should do given the current state.
    public var action: Action { isActive ? .resume : .pause }

    @discardableResult
    public mutating func screensDidSleep() -> Bool { update { $0.screensAsleep = true } }

    @discardableResult
    public mutating func screensDidWake() -> Bool { update { $0.screensAsleep = false } }

    @discardableResult
    public mutating func sessionDidResign() -> Bool { update { $0.sessionResigned = true } }

    @discardableResult
    public mutating func sessionDidBecomeActive() -> Bool { update { $0.sessionResigned = false } }

    private mutating func update(_ change: (inout SamplingGate) -> Void) -> Bool {
        let before = isActive
        change(&self)
        return before != isActive
    }
}
