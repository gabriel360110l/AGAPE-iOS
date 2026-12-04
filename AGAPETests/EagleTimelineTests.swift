import XCTest
@testable import AGAPE

/** EagleTimelineTest.kt, with the same moments and expectations. */
final class EagleTimelineTests: XCTestCase {
    private func frame(_ ms: Double, skippedAt: Double? = nil) -> EagleFrame { EagleTimeline.frame(ms, skippedAt: skippedAt) }

    func testLastsAboutFiveSeconds() {
        XCTAssert((4500...6200).contains(EagleTimeline.totalMs))
        XCTAssertEqual(frame(0).overlayAlpha, 0, accuracy: 0.001)
        XCTAssertEqual(frame(EagleTimeline.totalMs).overlayAlpha, 0, accuracy: 0.001)
    }

    func testTraditionSwapsWhileTheScreenIsFullyCovered() {
        XCTAssertEqual(frame(EagleTimeline.swapMs).overlayAlpha, 1, accuracy: 0.001)
        XCTAssertLessThan(EagleTimeline.swapMs, EagleTimeline.regaliaSetMs)
    }

    func testSwordAndOrbStartOutsideAndRestInTheClaws() {
        let start = frame(0)
        XCTAssertEqual(start.sword.x, -74, accuracy: 0.01)
        XCTAssertEqual(start.orb.x, 74, accuracy: 0.01)
        XCTAssertEqual(start.sword.alpha, 0, accuracy: 0.001)
        let set = frame(EagleTimeline.regaliaSetMs + 40)
        for r in [set.sword, set.orb] {
            XCTAssertEqual(r.x, 0, accuracy: 0.01)
            XCTAssertEqual(r.y, 0, accuracy: 0.01)
            XCTAssertEqual(r.rotation, 0, accuracy: 0.01)
            XCTAssertEqual(r.scale, 1, accuracy: 0.001)
            XCTAssertEqual(r.alpha, 1, accuracy: 0.001)
        }
        XCTAssertLessThan(frame(1500).sword.y, frame(1150).sword.y, "swoops on an arc")
    }

    func testClawsStartOpenAndClampShut() {
        let open = frame(0).claws
        XCTAssertEqual(open, Claws(leftToes: 38, leftThumb: -28, rightToeTop: -36, rightToesBottom: 32, rightThumb: 24))
        XCTAssertGreaterThan(frame(1500).claws.leftToes, 30)
        let shut = frame(EagleTimeline.regaliaSetMs).claws
        for deg in [shut.leftToes, shut.leftThumb, shut.rightToeTop, shut.rightToesBottom, shut.rightThumb] {
            XCTAssertEqual(deg, 0, accuracy: 0.01)
        }
    }

    func testCrownBlazesAndItsRubyLightsAsItSettles() {
        XCTAssertEqual(frame(EagleTimeline.crownIgniteMs - 1).crownRuby, 0, accuracy: 0.001)
        XCTAssertEqual(frame(EagleTimeline.crownIgniteMs - 1).haloAlpha, 0, accuracy: 0.001)
        let lit = frame(EagleTimeline.crownIgniteMs + 700)
        XCTAssertEqual(lit.crownIgnite, 1, accuracy: 0.001)
        XCTAssertEqual(lit.crownRuby, 1, accuracy: 0.001)
        XCTAssertEqual(lit.haloAlpha, 0.88, accuracy: 0.001)
        XCTAssertEqual(lit.haloScale, 1, accuracy: 0.001)
    }

    func testCrownDescendsLastAndSettles() {
        XCTAssertEqual(frame(EagleTimeline.regaliaSetMs).crown.alpha, 0, accuracy: 0.001)
        let set = frame(EagleTimeline.crownSetMs + 60)
        XCTAssertEqual(set.crown.y, 0, accuracy: 0.01)
        XCTAssertEqual(set.crown.alpha, 1, accuracy: 0.001)
        XCTAssertEqual(frame(4000).wingLift, EagleTimeline.wingLift, accuracy: 0.01)
    }

    func testGoldGlidesUpAndNeverJumpsBack() {
        var last = -1.0
        for ms in stride(from: 0.0, through: EagleTimeline.totalMs, by: 10) {
            let g = frame(ms).gold
            XCTAssertGreaterThanOrEqual(g, last - 1e-4, "gold went back at \(ms)")
            last = g
        }
        XCTAssertEqual(frame(2000).gold, 1, accuracy: 0.001)
        XCTAssertEqual(frame(3700).gold, 2, accuracy: 0.001)
    }

    func testTapSkipsWithAShortFade() {
        let at = 1600.0
        XCTAssertEqual(frame(at + EagleTimeline.skipFadeMs, skippedAt: at).overlayAlpha, 0, accuracy: 0.001)
        XCTAssert(EagleTimeline.isFinished(at + EagleTimeline.skipFadeMs, at))
    }

    func testTheArtParses() {
        // Every piece of the eagle has drawable paths (the SVG parser read them).
        for art in [EagleArt.body, EagleArt.leftWing, EagleArt.crown, EagleArt.haloRays] {
            XCTAssertFalse(art.marks.isEmpty)
            for mark in art.marks { XCTAssertFalse(mark.path.isEmpty) }
        }
        let box = EagleArt.haloRays.marks[0].path.boundingRect
        XCTAssertEqual(box.minX, 164, accuracy: 0.5)
        XCTAssertEqual(box.maxX, 256, accuracy: 0.5)
    }

    /** It plays in 1.5 s at most (the design's EagleTimeline.totalMs, sped up); the Church swaps early under full cover. */
    func testPlaysInOneAndAHalfSecondsAtMost() {
        XCTAssertLessThanOrEqual(EagleTimeline.realMs(EagleTimeline.totalMs), 1500 + 0.01)
        XCTAssertGreaterThan(EagleTimeline.speed, 1)
        XCTAssertLessThan(EagleTimeline.realMs(EagleTimeline.swapMs), 250)
        XCTAssertLessThanOrEqual(EagleTimeline.realMs(EagleTimeline.skipFadeMs), 150)
    }
}
