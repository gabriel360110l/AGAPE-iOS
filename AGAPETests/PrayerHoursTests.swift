import XCTest
@testable import AGAPE

/** PrayerArtTest.kt, ShortHoursTest.kt and PrayerRopeGeometryTest.kt, and the countdown on the cards. */
final class PrayerHoursTests: XCTestCase {
    private let content = ContentRepository()

    func testEveryHourHasItsPainting() {
        for scene in PrayerArtScene.allCases { XCTAssertTrue(BibleArt.exists(scene.path), scene.path) }
        XCTAssertEqual(PrayerArtScene.of("compline", minutes: 18 * 60), .vespers)
        XCTAssertEqual(PrayerArtScene.of("compline", minutes: 21 * 60 + 30), .compline)
        XCTAssertEqual(PrayerArtScene.of("canon", minutes: 12 * 60), .midday)
    }

    func testTimesAreWrittenTheSameOnEveryPhone() {
        XCTAssertEqual(clockText(5 * 60 + 30), "05:30")
        XCTAssertEqual(clockText(0), "00:00")
        XCTAssertEqual(clockText(24 * 60 + 5), "00:05")
        XCTAssertEqual(clockText(-15), "23:45")
    }

    func testTheCountdownSpeaksTheReadersLanguage() {
        XCTAssertEqual(untilLabel(now: 540, target: 675, .dutch), "2u 15m")
        XCTAssertEqual(untilLabel(now: 540, target: 660, .english), "2h")
        XCTAssertEqual(untilLabel(now: 540, target: 565, .english), "25m")
        XCTAssertNil(untilLabel(now: 540, target: 540, .dutch))
        XCTAssertNil(untilLabel(now: 540, target: 300, .dutch))
    }

    func testEveryShortHourOfTheAgpeyaIsValidAndShorter() throws {
        let book = try XCTUnwrap(content.prayerBook(.orientalOrthodox))
        for hour in book.hours {
            let rule = try XCTUnwrap(content.shortHour(.orientalOrthodox, hour.id), hour.id)
            XCTAssertEqual(rule.sections, Array(Set(rule.sections)).sorted(), hour.id)
            XCTAssertTrue(rule.sections.allSatisfy(hour.sections.indices.contains), hour.id)
            let short = rule.apply(hour.sections)
            XCTAssertFalse(short.isEmpty, hour.id)
            XCTAssertLessThan(short.count, hour.sections.count, hour.id)
            XCTAssertTrue(short.contains { $0.kind == .scripture }, hour.id)
            let counters = short.filter { $0.kind == .counter }
            XCTAssertFalse(counters.isEmpty, hour.id)
            XCTAssertTrue(counters.allSatisfy { $0.count == 12 }, hour.id)
            // The title names the shortened number too: "(12 times)", "(12 keer)".
            XCTAssertTrue(counters.allSatisfy { $0.title?.en.contains("(12 ") == true && $0.title?.nl.contains("(12 ") == true }, hour.id)
        }
        XCTAssertNil(content.shortHour(.catholic, "vespers"))
    }

    func testAPsalmWithoutADutchTextOfItsOwnIsNotCalledEnglish() throws {
        func section(_ kind: String, nl: String) throws -> PrayerSection {
            try JSONDecoder().decode(PrayerSection.self, from: Data(#"{"kind":"\#(kind)","body":{"en":["Amen."],"nl":[\#(nl)]}}"#.utf8))
        }
        XCTAssertTrue(try section("text", nl: "").onlyInEnglish)
        XCTAssertTrue(try section("rubric", nl: "").onlyInEnglish)
        XCTAssertFalse(try section("text", nl: "\"Amen.\"").onlyInEnglish)
        // That one is read from the Dutch Bible.
        XCTAssertFalse(try section("scripture", nl: "").onlyInEnglish)
    }

    func testTheRopeRunsAnticlockwiseFromTheCross() {
        XCTAssertEqual(RopeGeometry.startDegrees, 90)
        XCTAssertEqual(RopeGeometry.sweep(0, 33), 0, accuracy: 0.001)
        XCTAssertEqual(RopeGeometry.sweep(5, 33), -5.0 / 34 * 360, accuracy: 0.01)
        XCTAssertEqual(RopeGeometry.sweep(33, 33), -33.0 / 34 * 360, accuracy: 0.01)
    }
}
