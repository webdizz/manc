import Foundation

/// How often the CPU is sampled and the icon refreshed.
public enum UpdateInterval: Int, CaseIterable, Sendable {
    case one = 1, two = 2, five = 5

    public static let defaultsKey = "updateIntervalSeconds"

    public var duration: Duration { .seconds(rawValue) }
    public var title: String { "\(rawValue) s" }

    /// The persisted choice; falls back to 1 s when unset or invalid.
    public static func stored(in defaults: UserDefaults = .standard) -> UpdateInterval {
        UpdateInterval(rawValue: defaults.integer(forKey: defaultsKey)) ?? .one
    }

    public func store(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }
}
