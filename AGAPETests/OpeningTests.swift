import XCTest
@testable import AGAPE

/** OpeningChoiceTest.kt, and the timing of the medallion opening (AgapeOpening.kt). */
final class OpeningTests: XCTestCase {
    private typealias T = EmblemTimeline
    private let sunday = CivilDate(2026, 12, 13)
    private var monday: CivilDate { sunday.plusDays(1) }

    func testTheFirstLaunchAndAReplayAreAlwaysLong() {
        XCTAssertEqual(OpeningChoice.version(firstOrReplay: true, tradition: nil, date: monday, lastLongDay: nil), .long)
        XCTAssertEqual(OpeningChoice.version(firstOrReplay: true, tradition: .catholic, date: monday, lastLongDay: monday.julianDay), .long)
    }

    func testSundaysAreLongOncePerDay() {
        func version(_ day: CivilDate, _ last: CivilDate?) -> OpeningVersion {
            OpeningChoice.version(firstOrReplay: false, tradition: .easternOrthodox, date: day, lastLongDay: last?.julianDay)
        }
        XCTAssertEqual(version(sunday, nil), .long)
        XCTAssertEqual(version(sunday, sunday.plusDays(-7)), .long)
        XCTAssertEqual(version(sunday, sunday), .short)
        XCTAssertEqual(version(monday, nil), .short)
    }

    func testFeastsFollowTheReadersOwnChurch() {
        // 25 December 2026 is a Friday: Christmas for EO and Catholics, not yet for the Coptic Church (7 January).
        let christmas = CivilDate(2026, 12, 25)
        XCTAssertTrue(OpeningChoice.isHolyDay(.easternOrthodox, christmas))
        XCTAssertTrue(OpeningChoice.isHolyDay(.catholic, christmas))
        XCTAssertFalse(OpeningChoice.isHolyDay(.orientalOrthodox, christmas))
        XCTAssertTrue(OpeningChoice.isHolyDay(.orientalOrthodox, CivilDate(2027, 1, 7)))
        // Ash Wednesday 2027 is a season, not a feast; then a plain weekday.
        XCTAssertFalse(OpeningChoice.isHolyDay(.catholic, CivilDate(2027, 2, 10)))
        XCTAssertFalse(OpeningChoice.isHolyDay(.catholic, CivilDate(2026, 12, 16)))
    }

    func testItIsShortAndNeverHoldsHomeBackForLong() {
        for version in [OpeningVersion.long, .short] {
            let played = T.playMs(version, still: false)
            XCTAssertLessThanOrEqual(played + T.leaveMs(version, still: false), 3200)
            XCTAssertFalse(T.mayLeave(version, played - 1, homeReady: true, still: false))
            XCTAssertTrue(T.mayLeave(version, played, homeReady: true, still: false))
            XCTAssertFalse(T.mayLeave(version, played + 100, homeReady: false, still: false))
            XCTAssertTrue(T.mayLeave(version, played + T.maxWaitMs, homeReady: false, still: false))
        }
        XCTAssertLessThan(T.playMs(.short, still: false), T.playMs(.long, still: false))
    }

    func testComesUpOutOfTheBlackLaunchScreenAndFadesAway() {
        XCTAssertEqual(T.black(0, still: false), 1, accuracy: 0.001)
        XCTAssertEqual(T.black(T.fromBlackMs, still: false), 0, accuracy: 0.001)
        XCTAssertEqual(T.overlayAlpha(900, leaveAt: nil, leaveMs: 450), 1, accuracy: 0.001)
        XCTAssertEqual(T.overlayAlpha(1225, leaveAt: 1000, leaveMs: 450), 0.5, accuracy: 0.001)
        XCTAssertEqual(T.overlayAlpha(1450, leaveAt: 1000, leaveMs: 450), 0, accuracy: 0.001)
    }

    func testStandsStillWithReduceMotion() {
        XCTAssertEqual(T.progress(.long, 0, still: true), 1)
        XCTAssertEqual(T.black(0, still: true), 0)
        XCTAssertEqual(T.hint(.long, 1500, leaving: false, still: true), 0)
        XCTAssertEqual(T.hint(.short, 1200, leaving: false, still: false), 0)
        XCTAssertEqual(T.hint(.long, 1500, leaving: false, still: false), 1, accuracy: 0.001)
    }

    func testEveryCrossFitsItsPlaceInTheMedallion() {
        for tradition in Tradition.allCases.map(Optional.some) + [nil] {
            let bounds = EmblemCross.outline(tradition).boundingRect
            let box = EmblemCross.box(tradition)
            XCTAssertFalse(bounds.isEmpty)
            XCTAssertLessThanOrEqual(bounds.width, box.width + 0.01)
            XCTAssertLessThanOrEqual(bounds.height, box.height + 0.01)
            XCTAssertEqual(bounds.midX, 0, accuracy: 0.01)
            XCTAssertEqual(bounds.midY, 0, accuracy: 0.01)
        }
    }

    func testTheFirstLaunchOpeningPlaysOnlyOnce() {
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
