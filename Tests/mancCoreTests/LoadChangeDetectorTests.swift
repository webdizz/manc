import CoreGraphics
import XCTest
@testable import mancCore

final class LoadChangeDetectorTests: XCTestCase {
    func testFirstCallReportsBothChanged() {
        var d = LoadChangeDetector()
        let r = d.evaluate(loads: [0.5, 0.5], total: 0.5)
        XCTAssertTrue(r.iconChanged)
        XCTAssertTrue(r.percentChanged)
    }

    func testIdenticalInputsReportNoChange() {
        var d = LoadChangeDetector()
        _ = d.evaluate(loads: [0.5, 0.2], total: 0.35)
        let r = d.evaluate(loads: [0.5, 0.2], total: 0.35)
        XCTAssertFalse(r.iconChanged)
        XCTAssertFalse(r.percentChanged)
    }

    func testSubLevelChangeDoesNotChangeIcon() {
        var d = LoadChangeDetector()
        _ = d.evaluate(loads: [0.5, 0.5], total: 0.5)
        let r = d.evaluate(loads: [0.501, 0.499], total: 0.5)
        XCTAssertFalse(r.iconChanged)
    }

    func testLevelCrossingChangesIcon() {
        var d = LoadChangeDetector()
        _ = d.evaluate(loads: [0.0, 0.0], total: 0)
        let r = d.evaluate(loads: [1.0, 0.0], total: 0.5)
        XCTAssertTrue(r.iconChanged)
    }

    func testPercentChangeIndependentOfIcon() {
        var d = LoadChangeDetector()
        _ = d.evaluate(loads: [0.5, 0.5], total: 0.50)
        let r = d.evaluate(loads: [0.5, 0.5], total: 0.51)
        XCTAssertFalse(r.iconChanged)
        XCTAssertTrue(r.percentChanged)
        let r2 = d.evaluate(loads: [0.5, 0.5], total: 0.5104)
        XCTAssertFalse(r2.percentChanged)
    }

    func testStatusItemWidthMatchesImageSize() {
        for n in [1, 2, 4, 8, 10, 12, 16, 24, 64] {
            XCTAssertEqual(LoadChangeDetector.statusItemWidth(coreCount: n),
                           MatrixGeometry.imageSize(for: GridLayout.forCoreCount(n)).width)
        }
    }

    func testEmptyLoadsDoNotTrap() {
        var d = LoadChangeDetector()
        let first = d.evaluate(loads: [], total: 0)
        XCTAssertTrue(first.iconChanged)
        let second = d.evaluate(loads: [], total: 0)
        XCTAssertFalse(second.iconChanged)
        XCTAssertFalse(second.percentChanged)
    }
}
