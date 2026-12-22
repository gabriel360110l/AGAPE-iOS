import XCTest
@testable import AGAPE

/** PortaSantaTimelineTest.kt, with the same moments and expectations. */
final class PortaSantaTimelineTests: XCTestCase {
    private typealias T = PortaSantaTimeline
    private func frame(_ ms: Double, skippedAt: Double? = nil) -> PortaSantaFrame { T.frame(ms, skippedAt: skippedAt) }

    func testLastsAboutSixSeconds() {
        XCTAssert((4500...6200).contains(T.totalMs))
        XCTAssert(T.isFinished(T.totalMs, skippedAt: nil))
        XCTAssertFalse(T.isFinished(T.totalMs - 1, skippedAt: nil))
    }

    func testStartsInvisibleAndEndsInvisible() {
        XCTAssertEqual(frame(0).overlayAlpha, 0, accuracy: 0.001)
        XCTAssertEqual(frame(T.totalMs).overlayAlpha, 0, accuracy: 0.001)
    }

    func testTraditionSwapsWhileTheScreenIsFullyCovered() {
        XCTAssertEqual(frame(T.swapMs).overlayAlpha, 1, accuracy: 0.001)
        XCTAssertLessThan(T.swapMs, T.keysSeatedMs)
    }

    func testKeysStartCrossedThenSlideIntoTheLocksAndTurnOutward() {
        let start = frame(0)
        XCTAssertEqual(start.goldKey.rotation, 40, accuracy: 0.01)
        XCTAssertEqual(start.silver.rotation, -40, accuracy: 0.01)
        XCTAssertEqual(start.silver.x, -start.goldKey.x, accuracy: 0.01)
        XCTAssertEqual(start.goldKey.scale, 0.86, accuracy: 0.001)
        XCTAssertEqual(start.goldKey.insert, 0, accuracy: 0.001)

        // Seated: the collars in the middle of the keyholes, the blades inside the door.
        let seated = frame(T.keysSeatedMs)
        XCTAssertEqual(seated.goldKey.x, -T.keyholeX, accuracy: 0.01)
        XCTAssertEqual(seated.silver.x, T.keyholeX, accuracy: 0.01)
        XCTAssertEqual(seated.goldKey.y, T.keyholeY, accuracy: 0.01)
        XCTAssertEqual(seated.goldKey.scale, 0.40, accuracy: 0.001)
        XCTAssertEqual(seated.goldKey.rotation, 0, accuracy: 0.01)
        XCTAssertEqual(seated.goldKey.insert, 1, accuracy: 0.001)
        XCTAssertEqual(seated.goldKey.turn, 0, accuracy: 0.01)

        let turned = frame(T.locksOpenMs)
        XCTAssertEqual(turned.goldKey.turn, 90, accuracy: 0.01)
        XCTAssertEqual(turned.silver.turn, -90, accuracy: 0.01)
        XCTAssertGreaterThan(frame(2900).goldKey.turn, 90, "the turn runs a touch past and settles back")
    }

    func testPanelsBrightenAndJewelsLightWithTheGold() {
        XCTAssertEqual(frame(0).panels, 0.44, accuracy: 0.001)
        XCTAssertEqual(frame(2200).panels, 0.88, accuracy: 0.001)
        XCTAssertEqual(frame(600).gems, 0, accuracy: 0.001)
        XCTAssertEqual(frame(1200).gems, 1, accuracy: 0.001)
        XCTAssertEqual(frame(0).backdrop, 0.92, accuracy: 0.001)
        XCTAssertEqual(frame(2000).backdrop, 0, accuracy: 0.001)
    }

    func testLockRingSpreadsAndFadesAsTheLocksOpen() {
        XCTAssertEqual(frame(2900).lockRing, 0, accuracy: 0.001)
        XCTAssertEqual(frame(3280).lockRing, 1, accuracy: 0.001)
        XCTAssertEqual(frame(3280).lockRingScale, 1.55, accuracy: 0.001)
        XCTAssertEqual(frame(3700).lockRing, 0, accuracy: 0.001)
        XCTAssertEqual(frame(3700).lockRingScale, 2.1, accuracy: 0.001)
    }

    func testMotesRiseOneAfterAnother() {
        let f = frame(4000)
        for i in 1..<T.motes { XCTAssertLessThan(f.moteRise[i], f.moteRise[i - 1]) }
        for r in frame(5400).moteRise { XCTAssertEqual(r, 1, accuracy: 0.001) }
    }

    func testKeysFlyInAnArcNotAStraightLine() {
        XCTAssertLessThan(frame(1790).silver.y, 28.1 + (71.5 - 28.1) * 0.5, "lifted above the straight path")
    }

    func testDoorsStayShutUntilTheLocksHaveTurned() {
        XCTAssertEqual(frame(T.locksOpenMs).doorAngle, 0, accuracy: 0.001)
        XCTAssertEqual(frame(T.doorsEndMs).doorAngle, T.doorSwing, accuracy: 0.01)
        XCTAssertEqual(frame(T.doorsEndMs).doorScale, 1.07, accuracy: 0.001)
        let a = frame(3900).doorAngle, b = frame(4300).doorAngle
        XCTAssert(a >= 0.1 && a <= b)
    }

    func testGoldGlidesUpAndNeverJumpsBack() {
        var last = -1.0
        var ms = 0.0
        while ms <= T.totalMs {
            let g = frame(ms).gold
            XCTAssertGreaterThanOrEqual(g, last - 1e-4, "gold went back at \(ms)")
            last = g
            ms += 10
        }
        XCTAssertEqual(frame(0).gold, 0, accuracy: 0.001)
        XCTAssertEqual(frame(2000).gold, 1, accuracy: 0.001)
        XCTAssertEqual(frame(4000).gold, 2, accuracy: 0.001)
    }

    func testTapSkipsWithAShortFade() {
        let at = 1200.0
        XCTAssertEqual(frame(at, skippedAt: at).overlayAlpha, frame(at).overlayAlpha, accuracy: 0.001)
        XCTAssertEqual(frame(at + T.skipFadeMs, skippedAt: at).overlayAlpha, 0, accuracy: 0.001)
        XCTAssert(T.isFinished(at + T.skipFadeMs, skippedAt: at))
    }

    /** It plays at a calm pace (the design's PortaSantaTimeline.totalMs, sped up a little); the Church swaps early under full cover. */
    func testPlaysAtACalmPace() {
        XCTAssert((3300.0...3700.0).contains(PortaSantaTimeline.realMs(PortaSantaTimeline.totalMs)))
        XCTAssertGreaterThan(PortaSantaTimeline.speed, 1)
        XCTAssertLessThan(PortaSantaTimeline.realMs(PortaSantaTimeline.swapMs), 500)
        XCTAssertLessThanOrEqual(PortaSantaTimeline.realMs(PortaSantaTimeline.skipFadeMs), 250)
    }
}
