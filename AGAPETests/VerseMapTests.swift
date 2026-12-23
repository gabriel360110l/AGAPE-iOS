import XCTest
@testable import AGAPE

/**
 * VerseMapTest.kt: WEB numbering (cross-references, Fathers' quotes) moved to the Statenvertaling's. Each pair below was
 * read in both Bibles in bible.db (e.g. WEB Isaiah 9:2 "The people who walked in darkness" is SV Isaiah 9:1 "Het volk,
 * dat in duisternis wandelt").
 */
final class VerseMapTests: XCTestCase {
    private func r(_ book: String, _ chapter: Int, _ verse: Int) -> VerseRef { VerseRef(book: book, chapter: chapter, verse: verse) }

    private func ref(_ book: String, _ chapter: Int, _ verse: Int) -> CrossRef { CrossRef(book: book, chapter: chapter, verse: verse, verseEnd: verse) }

    private func row(_ from: VerseRef, _ to: CrossRef, _ votes: Int) -> CrossRefRow { CrossRefRow(from: from, to: to, votes: votes) }

    private func both(_ en: VerseRef, _ nl: VerseRef, line: UInt = #line) {
        XCTAssertEqual(VerseMap.toLanguage(en, .dutch), nl, line: line)
        XCTAssertEqual(VerseMap.toWeb(nl, .dutch), en, line: line)
    }

    func testEnglishIsLeftAlone() {
        for it in [r("PSA", 51, 1), r("ISA", 9, 2), r("DAN", 3, 30)] {
            XCTAssertEqual(VerseMap.toLanguage(it, .english), it)
            XCTAssertEqual(VerseMap.toWeb(it, .english), it)
        }
    }

    func testMostVersesKeepTheirNumber() {
        both(r("JHN", 3, 16), r("JHN", 3, 16))
        both(r("GEN", 1, 1), r("GEN", 1, 1))
        both(r("PSA", 23, 1), r("PSA", 23, 1))
    }

    func testPsalmTitlesCountAsVersesInDutch() {
        both(r("PSA", 22, 1), r("PSA", 22, 2))
        both(r("PSA", 51, 10), r("PSA", 51, 12))
        XCTAssertEqual(VerseMap.toWeb(r("PSA", 51, 1), .dutch), r("PSA", 51, 1)) // the title itself
        XCTAssertEqual(VerseMap.toWeb(r("PSA", 51, 2), .dutch), r("PSA", 51, 1))
    }

    func testHebrewChapterBreaks() {
        both(r("ISA", 9, 1), r("ISA", 8, 23))
        both(r("ISA", 9, 6), r("ISA", 9, 5))
        both(r("MIC", 5, 2), r("MIC", 5, 1))
        both(r("MIC", 5, 1), r("MIC", 4, 14))
        both(r("HOS", 2, 1), r("HOS", 1, 12))
        both(r("HOS", 11, 12), r("HOS", 12, 1))
        both(r("HOS", 14, 9), r("HOS", 14, 10))
        both(r("DAN", 5, 31), r("DAN", 6, 1))
        both(r("ECC", 5, 1), r("ECC", 4, 17))
        both(r("EXO", 6, 1), r("EXO", 5, 24))
        both(r("1SA", 24, 1), r("1SA", 24, 2))
        both(r("JOB", 41, 1), r("JOB", 40, 20))
        both(r("JOB", 38, 39), r("JOB", 39, 1))
    }

    func testSplitAndJoinedVerses() {
        both(r("JHN", 1, 51), r("JHN", 1, 52))
        XCTAssertEqual(VerseMap.toWeb(r("JHN", 1, 39), .dutch), r("JHN", 1, 38))
        both(r("ROM", 14, 24), r("ROM", 16, 25))
        XCTAssertEqual(VerseMap.toWeb(r("REV", 12, 18), .dutch), r("REV", 13, 1))
        both(r("2CO", 13, 14), r("2CO", 13, 13))
    }

    func testGreekDanielIsItsOwnBookInDutch() {
        both(r("DAN", 3, 24), r("S3Y", 1, 1))
        both(r("DAN", 3, 91), r("DAN", 3, 24))
        both(r("DAN", 13, 5), r("SUS", 1, 5))
        both(r("DAN", 14, 3), r("BEL", 1, 2))
    }

    func testAChaptersReferencesFollowTheDutchChapter() {
        // WEB Isaiah 9:1 and 9:2 as sources: in Dutch 9:1 belongs to chapter 8, 9:2 is 9:1.
        let rows = [
            row(r("ISA", 9, 2), ref("MAT", 4, 16), 50),
            row(r("ISA", 9, 6), ref("PSA", 2, 7), 40),
            row(r("ISA", 9, 1), ref("MAT", 4, 15), 90),
            row(r("ISA", 9, 6), ref("LUK", 2, 11), 30),
            row(r("ISA", 9, 7), ref("LUK", 2, 11), 30),
        ]
        XCTAssertEqual(VerseMap.chapterRefs(rows, "ISA", 9, .dutch, limit: 10), [ref("LUK", 2, 11), ref("MAT", 4, 16), ref("PSA", 2, 7)])
        XCTAssertEqual(VerseMap.chapterRefs(rows, "ISA", 8, .dutch, limit: 10), [ref("MAT", 4, 15)])
        XCTAssertEqual(VerseMap.chapterRefs(rows, "ISA", 9, .english, limit: 2), [ref("MAT", 4, 15), ref("LUK", 2, 11)])
    }

    func testTargetsInsideTheChapterAreLeftOut() {
        let rows = [row(r("PSA", 22, 1), ref("PSA", 22, 18), 99), row(r("PSA", 22, 1), ref("MAT", 27, 46), 80)]
        XCTAssertEqual(VerseMap.chapterRefs(rows, "PSA", 22, .dutch, limit: 10), [ref("MAT", 27, 46)])
    }

    /** The bundled Bible itself: a Dutch verse finds what belongs to it, and every reference leads to a verse that is there. */
    func testADutchChapterFindsItsReferencesInTheBundledBible() async {
        let bible = BibleRepository()
        // "Een Kind is ons geboren" is Isaiah 9:5 in the Statenvertaling and 9:6 in the WEB.
        let refs = await bible.crossRefs(r("ISA", 9, 5), .dutch)
        let english = await bible.crossRefs(r("ISA", 9, 6), .english)
        XCTAssertFalse(refs.isEmpty)
        XCTAssertEqual(refs, english.map { VerseMap.toLanguage($0, .dutch) })
        for (book, chapter) in [("ISA", 9), ("PSA", 51), ("JHN", 1), ("MIC", 5)] {
            let found = await bible.chapterCrossRefs(book, chapter, .dutch)
            XCTAssertFalse(found.isEmpty, "\(book) \(chapter)")
            for f in found {
                let text = await bible.passageText(Passage(f.book, f.chapter, f.verse, endVerse: f.verseEnd), .dutch)
                XCTAssertFalse(text.isEmpty, "\(book) \(chapter): \(f)")
            }
        }
    }
}
