import XCTest
@testable import AGAPE

/** OpeningTimelineTest.kt, with the same moments and expectations. */
final class OpeningTimelineTests: XCTestCase {
    private typealias T = OpeningTimeline
    private func frame(_ ms: Double, skippedAt: Double? = nil) -> OpeningFrame { T.frame(ms, skippedAt: skippedAt) }

    func testCoversTheScreenUntilTheLightAndThenFades() {
        XCTAssertEqual(frame(0).overlayAlpha, 1, accuracy: 0.001)
        XCTAssertEqual(frame(7900).overlayAlpha, 1, accuracy: 0.001)
        XCTAssertEqual(frame(T.totalMs).overlayAlpha, 0, accuracy: 0.001)
        XCTAssertEqual(frame(7900).flash, 1, accuracy: 0.001)
        XCTAssert(T.isFinished(T.totalMs, skippedAt: nil))
        XCTAssertFalse(T.isFinished(5000, skippedAt: nil))
    }

    func testATapFadesItOutQuickly() {
        XCTAssertEqual(frame(2000 + T.skipFadeMs, skippedAt: 2000).overlayAlpha, 0, accuracy: 0.001)
        XCTAssert(T.isFinished(2000 + T.skipFadeMs, skippedAt: 2000))
    }

    func testRiversReachTheTombBeforeTheStoneRolls() {
        XCTAssertEqual(frame(T.stoneMs).midRiver, 1, accuracy: 0.001)
        XCTAssertEqual(frame(T.stoneMs).sideRiver, 1, accuracy: 0.001)
        XCTAssertEqual(frame(T.stoneMs).stone, 0, accuracy: 0.001)
        XCTAssertEqual(frame(5000).stone, 1, accuracy: 0.001)
    }

    func testTheDoveRisesOnlyAfterTheTombIsOpen() {
        XCTAssertFalse(frame(T.doveMs - 1).dove)
        XCTAssert(frame(T.doveMs).dove)
        XCTAssertGreaterThan(frame(T.doveMs).stone, 0.9)
        let layout = T.layout(1080, 2340)
        let low = T.dovePose(frame(T.doveMs), layout)
        let high = T.dovePose(frame(6500), layout)
        XCTAssertLessThan(high.y, low.y - layout.h * 0.3, "rises")
        XCTAssertGreaterThan(high.scale, low.scale * 3, "comes closer")
    }

    func testWingsBeatWhileClimbingAndRestWideOpenAfterwards() {
        var lo = 9.0, hi = -9.0
        var ms = T.doveMs
        while ms < 5900 {
            let f = frame(ms).flap
            lo = min(lo, f); hi = max(hi, f)
            ms += 8
        }
        XCTAssertGreaterThan(hi - lo, 1, "full beats")
        let a = frame(6700), b = frame(6800)
        XCTAssertEqual(a.fold, 0, accuracy: 0.001)
        XCTAssertLessThan(abs(a.flap - b.flap), 0.01, "held still")
    }

    func testTimeIsContinuousSoNoFrameRateJumps() {
        var last = frame(0)
        var ms = 4.0
        while ms <= T.totalMs {
            let f = frame(ms)
            XCTAssertLessThan(abs(f.flap - last.flap), 0.05, "flap jumped at \(ms)")
            XCTAssertLessThan(abs(f.stone - last.stone), 0.02, "stone jumped at \(ms)")
            last = f
            ms += 4
        }
    }

    func testDoveIsSymmetricWhenStraight() {
        let s = DoveModel.shape(DoveModel.Pose(flap: 0.3, hand: -0.1, fold: 0, spread: 1, tailSpread: 1, pitch: 0.2, roll: 0, yaw: 0, x: 0, y: 0, scale: 100))
        func xSum(_ parts: [DoveModel.Part]) -> Double {
            parts.flatMap(\.points).enumerated().filter { $0.offset % 2 == 0 }.map(\.element).reduce(0, +)
        }
        XCTAssertEqual(xSum(s.farWing) + xSum(s.nearWing), 0, accuracy: 0.5)
        XCTAssertEqual(s.headX, 0, accuracy: 0.001)
    }

    func testOpeningPlaysOnlyOnTheVeryFirstLaunch() {
        let name = "opening-test"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        XCTAssert(SettingsStore(defaults: d).showsOpening)
        d.set(true, forKey: "opening_seen")
        XCTAssertFalse(SettingsStore(defaults: d).showsOpening)
        d.removePersistentDomain(forName: name)
        d.set(true, forKey: "welcome_seen")
        XCTAssertFalse(SettingsStore(defaults: d).showsOpening)
        // Asked for again in Settings, it plays once more.
        d.set(true, forKey: "opening_replay")
        XCTAssert(SettingsStore(defaults: d).showsOpening)
        d.removePersistentDomain(forName: name)
    }
}
