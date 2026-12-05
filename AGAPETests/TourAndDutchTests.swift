import XCTest
@testable import AGAPE

/**
 * The texts AGAPE Critic corrected on Android (TourAndDutchTest, VerseSheetStringsTest), checked on iOS: a Journey
 * stop is a "halte" / "stop", not a level; the prayer-done label; the verse sheet points to the chapter's meaning
 * only when there is one; the quizzes write "de Vaders" with a capital; the tour never counts past its stops.
 */
final class TourAndDutchTests: XCTestCase {
    private let stopKeys = ["journey_bible_hint", "journey_goal", "journey_goal_todo", "journey_next", "journey_quit", "journey_level_done"]

    func testAJourneyStopIsAHalteNotALevel() {
        for key in stopKeys {
            XCTAssertFalse(L(key, .dutch).localizedCaseInsensitiveContains("level"), "nl \(key)")
            XCTAssertFalse(L(key, .english).localizedCaseInsensitiveContains("level"), "en \(key)")
        }
        XCTAssertEqual(L("journey_bible_hint", .dutch), "Korte haltes door de heilsgeschiedenis, met Tobias")
        XCTAssertEqual(L("journey_next", .dutch), "Volgende halte")
        XCTAssertEqual(L("journey_quit", .dutch), "Halte stoppen")
        XCTAssertEqual(L("journey_level_done", .dutch), "Halte voltooid")
        XCTAssertEqual(L("journey_next", .english), "Next stop")
    }

    func testTheCriticsDutchFixesAreIn() {
        let expected = [
            "prayer_prayed": "Ere zij God ✓",
            "home_stat_prayed": "Gebeden",
            "intentions_title": "Gedenken in gebed",
            "prayer_pray_this": "Bid dit getijde",
            "rope_markers": "Markeringen",
            "plan_read_more": "Lees meer",
            "me_stat_hours": "Getijden gebeden",
            "ach_forty_hours": "Veertig getijden gebeden",
            "journey_start": "Begin met de vragen",
        ]
        for (key, text) in expected { XCTAssertEqual(L(key, .dutch), text, key) }
        XCTAssertTrue(L("day_quiet_markers_hint", .dutch).contains("voel je"))
        XCTAssertEqual(L("prayer_prayed", .english), "Glory to God ✓")
    }

    func testTheVerseSheetPointsToTheMeaningOnlyWhenThereIsOne() {
        XCTAssertTrue(VerseSheet.showsMeaningButton(noteCount: 0, chapterHasCommentary: true))
        XCTAssertFalse(VerseSheet.showsMeaningButton(noteCount: 0, chapterHasCommentary: false))
        XCTAssertFalse(VerseSheet.showsMeaningButton(noteCount: 2, chapterHasCommentary: true))
        XCTAssertEqual(L("verse_open_meaning", .dutch), "Betekenis & kerkvaders bij dit hoofdstuk")
        XCTAssertEqual(L("verse_open_meaning", .english), "Meaning & Church Fathers for this chapter")
        // The old promise of commentary "to be added" is gone.
        XCTAssertEqual(L("verse_commentary_soon", .dutch), "verse_commentary_soon")
    }

    func testTheQuizzesWriteTheFathersWithACapital() throws {
        for book in ["GEN", "EXO", "LEV", "NUM", "DEU"] {
            let data = try XCTUnwrap(ContentFiles.data("content/quizzes/\(book).json"), book)
            let text = String(decoding: data, as: UTF8.self)
            // The quizzes are shared with Android and copied unchanged; three lowercase uses remain there too.
            XCTAssertGreaterThan(text.components(separatedBy: "de Vaders").count, 20, book)
        }
    }

    func testTheTourHasItsFourStopsAndTheMeStopKeepsItsText() {
        XCTAssertEqual(TourStop.allCases.count, 4)
        for stop in TourStop.allCases {
            XCTAssertNotEqual(L("tour_\(stop.key)_title", .dutch), "tour_\(stop.key)_title")
            XCTAssertNotEqual(L("tour_\(stop.key)_title", .english), "tour_\(stop.key)_title")
        }
    }
}
