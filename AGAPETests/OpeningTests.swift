import XCTest
@testable import AGAPE

/** The logo at every start (SplashView), and the parchment opening of the very first one (AgapeOpening.kt). */
final class OpeningTests: XCTestCase {
    private typealias S = SplashTimeline
    private typealias T = EmblemTimeline

    // MARK: The logo at every start

    func testTheLogoGivesWayAsSoonAsItHasPlayedAndTheFirstScreenIsWhole() {
        XCTAssertFalse(S.mayLeave(S.playMs - 1, ready: true))
        XCTAssertTrue(S.mayLeave(S.playMs, ready: true))
        XCTAssertFalse(S.mayLeave(S.playMs + 100, ready: false))
        // However slow the phone, the app opens within a second.
        XCTAssertTrue(S.mayLeave(S.maxMs, ready: false))
        XCTAssertLessThan(S.maxMs + S.fadeMs, 1100)
    }

    func testEveryPartOfTheLogoHasArrivedWhenItGivesWay() {
        XCTAssertLessThanOrEqual(S.markMs, S.playMs)
        for i in 0..<5 {
            XCTAssertLessThanOrEqual(S.letterStart(i) + S.slideMs, S.playMs, "letter \(i)")
            XCTAssertLessThanOrEqual(S.letterStart(i) + S.showMs, S.playMs, "letter \(i)")
        }
    }

    // MARK: The opening

    func testTheOpeningIsShortAndFades() {
        XCTAssertLessThanOrEqual(T.playMs(still: false) + T.leaveMs(still: false), 2600)
        XCTAssertLessThan(T.playMs(still: true), T.playMs(still: false))
        XCTAssertEqual(T.overlayAlpha(900, leaveAt: nil, leaveMs: 400), 1, accuracy: 0.001)
        XCTAssertEqual(T.overlayAlpha(1200, leaveAt: 1000, leaveMs: 400), 0.5, accuracy: 0.001)
        XCTAssertEqual(T.overlayAlpha(1400, leaveAt: 1000, leaveMs: 400), 0, accuracy: 0.001)
    }

    func testAgapeSlidesOutAfterTheLogo() {
        XCTAssertEqual(T.logo(0), 0)
        XCTAssertEqual(T.word(0.28), 0)
        XCTAssertGreaterThan(T.logo(0.35), T.word(0.35))
        XCTAssertEqual(T.logo(1), 1)
        XCTAssertEqual(T.word(1), 1)
    }

    func testStandsStillWithReduceMotion() {
        XCTAssertEqual(T.progress(0, still: true), 1)
        XCTAssertEqual(T.progress(T.playMs(still: false) / 2, still: false), 0.5, accuracy: 0.001)
        XCTAssertEqual(T.hint(1200, leaving: false, still: true), 0)
        XCTAssertEqual(T.hint(1200, leaving: true, still: false), 0)
        XCTAssertEqual(T.hint(1200, leaving: false, still: false), 1, accuracy: 0.001)
        XCTAssertEqual(T.hint(T.playMs(still: false), leaving: false, still: false), 0, accuracy: 0.001)
    }

    func testEveryCrossFillsItsBox() {
        for tradition in Tradition.allCases.map(Optional.some) + [nil] {
            let bounds = EmblemCross.outline(tradition).boundingRect
            XCTAssertFalse(bounds.isEmpty)
            XCTAssertTrue(CGRect(x: 0, y: 0, width: 1, height: 1).insetBy(dx: -0.01, dy: -0.01).contains(bounds))
            XCTAssertEqual(bounds.midX, 0.5, accuracy: 0.01)
            XCTAssertEqual(bounds.midY, 0.5, accuracy: 0.01)
            // On the largest iPad the cross is still a sign on the page.
            XCTAssertLessThan(ParchmentArt.crossBox(tradition, CGSize(width: 1024, height: 1366)).height, 260)
        }
    }

    func testTheOpeningPlaysOnlyOnTheFirstLaunchAndOnRequest() {
        let name = "opening-test"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        XCTAssert(SettingsStore(defaults: d).showsOpening)
        d.set(true, forKey: "opening_seen")
        XCTAssertFalse(SettingsStore(defaults: d).showsOpening)
        // Asked for again in Settings, it plays once more.
        d.set(true, forKey: "opening_replay")
        XCTAssert(SettingsStore(defaults: d).showsOpening)
        d.removePersistentDomain(forName: name)
    }
}
