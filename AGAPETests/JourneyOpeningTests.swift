import XCTest
@testable import AGAPE

/** The cloud opening of the Journey (JourneyOpeningTest.kt). */
final class JourneyOpeningTests: XCTestCase {
    func testWithReduceMotionItIsOnlyAShortFade() {
        XCTAssertEqual(JourneyOpening.durationMs, JourneyOpening.durationMs(reducedMotion: false))
        XCTAssertLessThanOrEqual(JourneyOpening.durationMs(reducedMotion: true), 400)
        XCTAssertFalse(JourneyOpening.finished(JourneyOpening.fadeMs - 1, reducedMotion: true))
        XCTAssertTrue(JourneyOpening.finished(JourneyOpening.fadeMs, reducedMotion: true))
        XCTAssertEqual(JourneyOpening.faded(0), 0)
        XCTAssertEqual(JourneyOpening.faded(JourneyOpening.fadeMs), 1)
    }

    func testItLastsNoMoreThanOnePointEightSeconds() {
        XCTAssertTrue((1_500...1_800).contains(JourneyOpening.durationMs))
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
