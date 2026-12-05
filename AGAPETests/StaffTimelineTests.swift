import XCTest
@testable import AGAPE

/** StaffTimelineTest.kt, with the same moments and expectations. */
final class StaffTimelineTests: XCTestCase {
    private func frame(_ ms: Double, skippedAt: Double? = nil) -> StaffFrame { StaffTimeline.frame(ms, skippedAt: skippedAt) }

    func testLastsAboutFiveAndAHalfSeconds() {
        XCTAssert((4500...6200).contains(StaffTimeline.totalMs))
        XCTAssertEqual(frame(0).overlayAlpha, 0, accuracy: 0.001)
        XCTAssertEqual(frame(StaffTimeline.totalMs).overlayAlpha, 0, accuracy: 0.001)
    }

    func testTraditionSwapsWhileTheScreenIsFullyCovered() {
        XCTAssertEqual(frame(StaffTimeline.swapMs).overlayAlpha, 1, accuracy: 0.001)
    }

    func testSerpentsClimbAllTheWayBeforeTheCrossIgnites() {
        XCTAssertEqual(frame(600).headDist, 0, accuracy: 0.001)
        XCTAssertEqual(frame(StaffTimeline.igniteMs).headDist, SerpentSpline.totalLength, accuracy: 0.01)
        XCTAssertEqual(frame(StaffTimeline.igniteMs - 1).ignite, 0, accuracy: 0.001)
        XCTAssert((1...(SerpentSpline.totalLength - 1)).contains(frame(1600).headDist))
    }

    func testSerpentsFreezeWithRubyEyesAndTongues() {
        XCTAssertEqual(frame(2000).swayAmp, StaffTimeline.sway, accuracy: 0.001)
        let frozen = frame(StaffTimeline.freezeMs + 600)
        XCTAssertEqual(frozen.swayAmp, 0, accuracy: 0.001)
        XCTAssertEqual(frozen.eyes, 1, accuracy: 0.001)
        XCTAssertEqual(frozen.tongues, 1, accuracy: 0.001)
        XCTAssertEqual(frozen.gems, 1, accuracy: 0.001)
        XCTAssertEqual(frozen.ignite, 1, accuracy: 0.001)
    }

    func testGoldGlidesUpAndNeverJumpsBack() {
        var last = -1.0
        for ms in stride(from: 0.0, through: StaffTimeline.totalMs, by: 10) {
            let g = frame(ms).gold
            XCTAssertGreaterThanOrEqual(g, last - 1e-4, "gold went back at \(ms)")
            last = g
        }
        XCTAssertEqual(frame(2000).gold, 0, accuracy: 0.001)
        XCTAssertEqual(frame(3800).gold, 2, accuracy: 0.001)
    }

    func testSerpentHeadEndsFacingTheCrossWithTheTailInTheCalyx() {
        let spine = SerpentSpline.spine(SerpentSpline.totalLength, swayPhase: 0, swayAmp: 0)
        XCTAssertEqual(spine.count, SerpentSpline.segments + 1)
        let head = try! XCTUnwrap(SerpentSpline.headPose(spine))
        XCTAssertEqual(head.x, 145, accuracy: 1.5)
        XCTAssertEqual(head.y, 132, accuracy: 1.5)
        XCTAssert((-60...60).contains(head.angle), "head points right, toward the cross")
        XCTAssertEqual(spine[0].x, 174, accuracy: 3)
        XCTAssertEqual(spine[0].y, 218, accuracy: 3)
        XCTAssert(SerpentSpline.spine(3, swayPhase: 0, swayAmp: 0).isEmpty)
    }

    func testTapSkipsWithAShortFade() {
        let at = 2000.0
        XCTAssertEqual(frame(at + StaffTimeline.skipFadeMs, skippedAt: at).overlayAlpha, 0, accuracy: 0.001)
        XCTAssert(StaffTimeline.isFinished(at + StaffTimeline.skipFadeMs, at))
    }

    /** It plays in 1.5 s at most (the design's StaffTimeline.totalMs, sped up); the Church swaps early under full cover. */
    func testPlaysInOneAndAHalfSecondsAtMost() {
        XCTAssertLessThanOrEqual(StaffTimeline.realMs(StaffTimeline.totalMs), 1500 + 0.01)
        XCTAssertGreaterThan(StaffTimeline.speed, 1)
        XCTAssertLessThan(StaffTimeline.realMs(StaffTimeline.swapMs), 250)
        XCTAssertLessThanOrEqual(StaffTimeline.realMs(StaffTimeline.skipFadeMs), 150)
    }
}
