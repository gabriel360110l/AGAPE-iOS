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

/** The daily opening on every later launch (DailyOpeningTimelineTest.kt): about two seconds, calm, skippable. */
final class DailyOpeningTimelineTests: XCTestCase {
    private typealias T = DailyOpeningTimeline
    private func frame(_ ms: Double, _ leaveAt: Double? = nil, _ leaveMs: Double = T.leaveMs, still: Bool = false) -> DailyFrame {
        T.frame(ms, leaveAt: leaveAt, leaveMs: leaveMs, still: still)
    }

    func testStartsAsTheLaunchScreenAndEndsWithCrossDoveAndGreeting() {
        let first = frame(0)
        XCTAssertEqual(first.splashLogo, 1, accuracy: 0.001)
        XCTAssertEqual(first.dawn, 0, accuracy: 0.001)
        XCTAssertEqual(first.cross, 0, accuracy: 0.001)
        XCTAssertEqual(first.doveAlpha, 0, accuracy: 0.001)
        let last = frame(T.playMs)
        XCTAssertEqual(last.splashLogo, 0, accuracy: 0.001)
        XCTAssertEqual(last.cross, 1, accuracy: 0.001)
        XCTAssertEqual(last.ray, 1, accuracy: 0.001)
        XCTAssertEqual(last.halo, 1, accuracy: 0.001)
        XCTAssertEqual(last.motes, 1, accuracy: 0.001)
        XCTAssertEqual(last.dove, 1, accuracy: 0.001)
        XCTAssertEqual(last.greeting, 1, accuracy: 0.001)
        XCTAssertEqual(last.overlayAlpha, 1, accuracy: 0.001)
    }

    func testLastsAboutTwoSecondsWhenHomeIsReady() {
        XCTAssertFalse(T.mayLeave(T.playMs - 1, homeReady: true, still: false))
        XCTAssertTrue(T.mayLeave(T.playMs, homeReady: true, still: false))
        let total = T.playMs + T.leaveMs
        XCTAssert((1800...2100).contains(total), "total \(total)")
        XCTAssertTrue(T.isFinished(total, leaveAt: T.playMs, leaveMs: T.leaveMs))
        XCTAssertEqual(frame(total, T.playMs).overlayAlpha, 0, accuracy: 0.001)
    }

    func testNeverHoldsHomeBackForLong() {
        XCTAssertFalse(T.mayLeave(T.playMs + 100, homeReady: false, still: false))
        XCTAssertTrue(T.mayLeave(T.playMs + T.maxWaitMs, homeReady: false, still: false))
    }

    func testStandsStillWithReduceMotion() {
        let f = frame(0, still: true)
        XCTAssertEqual(f.splashLogo, 0, accuracy: 0.001)
        XCTAssertEqual(f.cross, 1, accuracy: 0.001)
        XCTAssertEqual(f.greeting, 1, accuracy: 0.001)
        XCTAssertEqual(f.halo, 1, accuracy: 0.001)
        // Nothing drifts or shimmers when motion is reduced.
        XCTAssertEqual(f.drift, 0, accuracy: 0.001)
        XCTAssertEqual(f, frame(900, still: true))
        XCTAssertTrue(T.mayLeave(0, homeReady: true, still: true))
        XCTAssertEqual(frame(150, 0, T.stillFadeMs, still: true).overlayAlpha, 0.5, accuracy: 0.001)
    }

    func testATapSkipsQuickly() {
        let at = 400.0
        XCTAssertEqual(frame(at + T.skipMs, at, T.skipMs).overlayAlpha, 0, accuracy: 0.001)
        XCTAssertTrue(T.isFinished(at + T.skipMs, leaveAt: at, leaveMs: T.skipMs))
    }

    func testUnfoldsInOrderGlowCrossRaysDoveGreeting() {
        // Halfway the cross is lit and the rays are opening, but the greeting has not yet begun.
        let mid = frame(700)
        XCTAssertGreaterThan(mid.dawn, 0.9)
        XCTAssertGreaterThan(mid.cross, 0.5)
        XCTAssert(mid.ray > 0 && mid.ray < 1)
        XCTAssert(mid.dove > 0 && mid.dove < 1)
        XCTAssertEqual(mid.greeting, 0, accuracy: 0.001)
        // The greeting is fully there before the animation ends, so it can be read.
        XCTAssertEqual(frame(1500).greeting, 1, accuracy: 0.001)
    }

    func testLeavesWithASoftFade() {
        let at = T.playMs, l = T.leaveMs
        XCTAssertEqual(frame(at + l / 2, at).overlayAlpha, 0.5, accuracy: 0.001)
        XCTAssertGreaterThan(frame(at + l * 0.1, at).overlayAlpha, 0.95)
    }

    func testMovesSmoothlySoNoFrameJumps() {
        var last = frame(0)
        var ms = 4.0
        while ms <= T.playMs {
            let f = frame(ms)
            XCTAssertLessThan(abs(f.dove - last.dove), 0.03, "dove jumped at \(ms)")
            XCTAssertLessThan(abs(f.flap - last.flap), 0.15, "wings jumped at \(ms)")
            XCTAssertLessThan(abs(f.cross - last.cross), 0.05, "cross jumped at \(ms)")
            XCTAssertLessThan(abs(f.ray - last.ray), 0.03, "rays jumped at \(ms)")
            XCTAssertLessThan(abs(f.greeting - last.greeting), 0.03, "greeting jumped at \(ms)")
            last = f
            ms += 4
        }
    }
}
