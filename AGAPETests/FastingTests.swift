import XCTest
@testable import AGAPE

/** The rule of a day and the seasons of the year on the Fasting page, per Church. */
final class FastingTests: XCTestCase {
    private func level(_ tradition: Tradition, _ y: Int, _ m: Int, _ d: Int) -> FastLevel {
        Fasting.rule(tradition, CivilDate(y, m, d)).level
    }

    func testEasternOrthodoxDays() {
        // Pascha 2025 is 20 April.
        XCTAssertEqual(level(.easternOrthodox, 2025, 4, 18), .total, "Holy Friday")
        XCTAssertEqual(level(.easternOrthodox, 2025, 4, 23), .fastFree, "Bright Week")
        XCTAssertEqual(level(.easternOrthodox, 2025, 10, 22), .strict, "an ordinary Wednesday")
        XCTAssertEqual(level(.easternOrthodox, 2025, 10, 23), .none, "an ordinary Thursday")
        XCTAssertEqual(level(.easternOrthodox, 2025, 12, 25), .fastFree, "Christmas")
        XCTAssertEqual(level(.easternOrthodox, 2025, 3, 25), .fish, "the Annunciation in Lent")
        XCTAssertEqual(level(.easternOrthodox, 2025, 8, 6), .fish, "the Transfiguration")
    }

    func testOrientalOrthodoxDays() {
        // The Holy Fifty Days after Pascha have no fast, not even on a Wednesday.
        XCTAssertEqual(level(.orientalOrthodox, 2025, 4, 30), .fastFree)
        XCTAssertEqual(level(.orientalOrthodox, 2025, 4, 18), .total)
        XCTAssertEqual(level(.orientalOrthodox, 2025, 1, 6), .strict, "the Paramoun of the Nativity")
    }

    func testCatholicDays() {
        // Easter 2025 is 20 April, so Ash Wednesday is 5 March.
        XCTAssertEqual(level(.catholic, 2025, 3, 5), .abstinence, "Ash Wednesday")
        XCTAssertEqual(level(.catholic, 2025, 4, 18), .abstinence, "Good Friday")
        XCTAssertEqual(level(.catholic, 2025, 4, 25), .none, "Friday in the Easter octave")
    }

    func testAllowedFoodsFollowTheLevel() {
        let strict = Fasting.rule(.easternOrthodox, CivilDate(2025, 10, 22))
        XCTAssertFalse(strict.allowed.contains(.meat))
        XCTAssertFalse(strict.allowed.contains(.fish))
        let free = Fasting.rule(.easternOrthodox, CivilDate(2025, 10, 23))
        XCTAssertEqual(free.allowed, Set(FastFood.allCases))
    }

    func testApostlesFastCanBeMissing() {
        // With Pascha on 5 May 2024 the fast would start after the feast of Peter and Paul.
        XCTAssertFalse(Fasting.periods(.easternOrthodox, 2024).contains { $0.id == "eo-apostles" })
        XCTAssertTrue(Fasting.periods(.easternOrthodox, 2025).contains { $0.id == "eo-apostles" })
    }

    func testPeriodsAreOrderedAndFound() {
        for tradition in Tradition.allCases {
            let periods = Fasting.periods(tradition, 2026)
            XCTAssertFalse(periods.isEmpty)
            XCTAssertEqual(periods, periods.sorted { $0.start < $1.start })
            XCTAssertTrue(periods.allSatisfy { $0.start <= $0.end })
        }
        XCTAssertEqual(Fasting.period(.easternOrthodox, on: CivilDate(2026, 12, 1))?.id, "eo-nativity")
        // The Coptic Nativity fast runs into the next year.
        XCTAssertEqual(Fasting.period(.orientalOrthodox, on: CivilDate(2027, 1, 3))?.id, "oo-nativity")
        XCTAssertFalse(Fasting.upcoming(.catholic, from: CivilDate(2026, 10, 24)).isEmpty)
    }
}
