import XCTest
@testable import AGAPE

/** The painted banner above each chapter and the gold initial of verse 1 (ChapterScenesTest.kt). */
final class ChapterScenesTests: XCTestCase {
    func testGenesisWalksFromEdenToEgypt() {
        XCTAssertEqual(ChapterScenes.of("GEN", 1), .eden)
        XCTAssertEqual(ChapterScenes.of("GEN", 5), .eden)
        XCTAssertEqual(ChapterScenes.of("GEN", 6), .flood)
        XCTAssertEqual(ChapterScenes.of("GEN", 10), .flood)
        XCTAssertEqual(ChapterScenes.of("GEN", 11), .tents)
        XCTAssertEqual(ChapterScenes.of("GEN", 36), .tents)
        XCTAssertEqual(ChapterScenes.of("GEN", 37), .joseph)
        XCTAssertEqual(ChapterScenes.of("GEN", 50), .joseph)
    }

    func testExodusMovesFromTheBushToSinai() {
        XCTAssertEqual(ChapterScenes.of("EXO", 3), .burningBush)
        XCTAssertEqual(ChapterScenes.of("EXO", 14), .burningBush)
        XCTAssertEqual(ChapterScenes.of("EXO", 19), .sinai)
        XCTAssertEqual(ChapterScenes.of("DEU", 34), .sinai)
    }

    func testTheGospelsReachThePassionAtTheirOwnChapter() {
        XCTAssertEqual(ChapterScenes.of("MAT", 25), .galilee)
        XCTAssertEqual(ChapterScenes.of("MAT", 26), .pascha)
        XCTAssertEqual(ChapterScenes.of("MRK", 13), .galilee)
        XCTAssertEqual(ChapterScenes.of("MRK", 16), .pascha)
        XCTAssertEqual(ChapterScenes.of("LUK", 24), .pascha)
        XCTAssertEqual(ChapterScenes.of("JHN", 17), .galilee)
        XCTAssertEqual(ChapterScenes.of("JHN", 21), .pascha)
    }

    func testTheRestOfScripture() {
        XCTAssertEqual(ChapterScenes.of("PSA", 23), .psalms)
        XCTAssertEqual(ChapterScenes.of("SIR", 1), .wisdom)
        XCTAssertEqual(ChapterScenes.of("EZK", 37), .prophets)
        XCTAssertEqual(ChapterScenes.of("TOB", 1), .land)
        XCTAssertEqual(ChapterScenes.of("ACT", 27), .acts)
        XCTAssertEqual(ChapterScenes.of("ROM", 8), .epistles)
        XCTAssertEqual(ChapterScenes.of("JUD", 1), .epistles)
        XCTAssertEqual(ChapterScenes.of("REV", 21), .revelation)
    }

    func testThereAreFifteenScenes() {
        XCTAssertEqual(ChapterScene.allCases.count, 15)
    }

    /** Every book of every canon gets a deliberate scene: only the letters fall through to the default. */
    func testEveryBookIsPlaced() {
        let letters: Set<String> = ["ROM", "1CO", "2CO", "GAL", "EPH", "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB",
                                    "JAS", "1PE", "2PE", "1JN", "2JN", "3JN", "JUD"]
        for book in ContentRepository().books where ChapterScenes.of(book.id, 1) == .epistles {
            XCTAssertTrue(letters.contains(book.id), "\(book.id) falls through to the letters")
        }
    }

    /** Every book has its own painting on its card, and every chapter scene its banner (BookArtTest.kt). */
    func testEveryBookAndBannerHasBundledArt() {
        for book in ContentRepository().books {
            XCTAssertTrue(BibleArt.exists(BibleArt.path(book: book.id)), "\(book.id) has no painting")
        }
        for scene in ChapterScene.allCases {
            XCTAssertTrue(BibleArt.exists(BibleArt.path(scene: scene)), "\(scene.artName) has no banner")
        }
    }

    func testTheDropCapTakesTheFirstLetterWithAnOpeningQuote() {
        XCTAssertEqual(DropCapSplit.initial("In the beginning, God created the heavens and the earth."), "I")
        XCTAssertEqual(DropCapSplit.initial("“Blessed is the man"), "“B")
        XCTAssertEqual(DropCapSplit.initial("  De aarde nu was woest"), "D")
        XCTAssertEqual(DropCapSplit.initial(""), "")
        XCTAssertEqual(DropCapSplit.initial("12 words"), "")
        XCTAssertEqual(DropCapSplit.rest("In the beginning"), "n the beginning")
    }
}
