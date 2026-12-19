import Foundation
import Testing
@testable import mancCore

@Suite struct UpdateIntervalTests {
    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "UpdateIntervalTests-\(UUID().uuidString)")!
    }

    @Test func defaultsToOneSecond() {
        #expect(UpdateInterval.stored(in: defaults()) == .one)
    }

    @Test func roundTripsEachChoice() {
        let store = defaults()
        for interval in UpdateInterval.allCases {
            interval.store(in: store)
            #expect(UpdateInterval.stored(in: store) == interval)
        }
    }

    @Test func invalidStoredValueFallsBack() {
        let store = defaults()
        store.set(7, forKey: UpdateInterval.defaultsKey)
        #expect(UpdateInterval.stored(in: store) == .one)
    }

    @Test func durationMatchesSeconds() {
        #expect(UpdateInterval.five.duration == .seconds(5))
    }
}
