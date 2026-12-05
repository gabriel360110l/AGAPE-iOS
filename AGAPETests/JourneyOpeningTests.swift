import XCTest
@testable import AGAPE

/** The cloud opening of the Journey (JourneyOpeningTest.kt). */
final class JourneyOpeningTests: XCTestCase {
    func testItPlaysAtMostOnceADayAndNeverWithReduceMotion() {
        XCTAssertTrue(JourneyOpening.due(nil, 100, reducedMotion: false))
        XCTAssertTrue(JourneyOpening.due(99, 100, reducedMotion: false))
        XCTAssertFalse(JourneyOpening.due(100, 100, reducedMotion: false))
        XCTAssertFalse(JourneyOpening.due(nil, 100, reducedMotion: true))
        XCTAssertFalse(JourneyOpening.due(99, 100, reducedMotion: true))
    }

    func testItLastsNoMoreThanOnePointEightSeconds() {
        XCTAssertLessThanOrEqual(JourneyOpening.durationMs, 1_800)
        XCTAssertFalse(JourneyOpening.finished(JourneyOpening.durationMs - 1))
        XCTAssertTrue(JourneyOpening.finished(JourneyOpening.durationMs))
    }

    func testTheCloudsPartSteadilyAndAreGoneAtTheEnd() {
        XCTAssertEqual(JourneyOpening.parted(0), 0)
        var last = 0.0
        for ms in stride(from: 0, through: JourneyOpening.durationMs, by: 50) {
            let p = JourneyOpening.parted(ms)
            XCTAssertGreaterThanOrEqual(p, last)
            last = p
        }
        XCTAssertEqual(JourneyOpening.parted(JourneyOpening.durationMs), 1)
    }
}
