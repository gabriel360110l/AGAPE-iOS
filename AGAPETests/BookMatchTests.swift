import XCTest
@testable import AGAPE

/** Finding a book by what people type (BookMatchTest.kt), and "Matteus 5" straight to the passage. */
final class BookMatchTests: XCTestCase {
    private func book(_ id: String, _ order: Int, _ en: String, _ nl: String, _ testament: Testament = .NT) -> Book {
        Book(id: id, order: order, testament: testament, deuterocanonical: false, traditions: Tradition.allCases,
             name: L10n(en: en, nl: nl), intro: nil, chapters: ["en": 1, "nl": 1])
    }

    private var canon: [Book] {
        [
            book("GEN", 1, "Genesis", "Genesis", .OT),
            book("1CO", 60, "1 Corinthians", "1 Korintiërs"),
            book("MAT", 55, "Matthew", "Matteüs"),
            book("MRK", 56, "Mark", "Marcus"),
            book("LUK", 57, "Luke", "Lucas"),
            book("JHN", 58, "John", "Johannes"),
            book("1JN", 80, "1 John", "1 Johannes"),
        ]
    }

    private func named(_ id: String) -> Book { canon.first { $0.id == id }! }

    func testIgnoresAccentsAndKnowsCommonSpellings() {
        XCTAssertTrue(named("MAT").nameStarts("Matteus", .dutch))
        XCTAssertTrue(named("MAT").nameStarts("Mattheüs", .dutch))
        XCTAssertTrue(named("MRK").nameStarts("Markus", .dutch))
        XCTAssertTrue(named("1CO").nameStarts("1 korintiers", .dutch))
        XCTAssertFalse(named("MAT").nameStarts("Marcus", .dutch))
        XCTAssertFalse(named("MAT").nameStarts("", .dutch))
    }

    func testGospelWordsListTheFourGospelsInOrder() {
        XCTAssertTrue(BookMatch.isGospelQuery("Evangeliën"))
        XCTAssertTrue(BookMatch.isGospelQuery("gospels"))
        XCTAssertTrue(BookMatch.isGospelQuery("vier evangelien"))
        XCTAssertFalse(BookMatch.isGospelQuery("eva"))
        XCTAssertEqual(BookMatch.books("evangelie", in: canon, .dutch).map(\.id), ["MAT", "MRK", "LUK", "JHN"])
    }

    func testGospelsComeFirstAmongMatches() {
        XCTAssertEqual(BookMatch.books("johannes", in: canon, .dutch).map(\.id), ["JHN", "1JN"])
    }

    /** With the real books of a Church, as people type them: without accents, short, or as other Bibles spell them. */
    func testAReferenceGoesStraightToThePassage() {
        let books = ContentRepository().canon(.easternOrthodox, .dutch)
        func place(_ query: String) -> String? { BookMatch.passage(query, in: books, .dutch)?.description }
        XCTAssertEqual(place("Matteus 5"), "MAT 5")
        XCTAssertEqual(place("mattheüs 5:3"), "MAT 5:3")
        XCTAssertEqual(place("Lukas 15"), "LUK 15")
        XCTAssertEqual(place("1 korintiers 13.4"), "1CO 13:4")
        XCTAssertEqual(place("1kor 13"), "1CO 13")
        XCTAssertEqual(place("efeziers 2"), "EPH 2")
        XCTAssertEqual(place("hebreeen 11"), "HEB 11")
        XCTAssertEqual(place("apocalyps 21"), "REV 21")
        XCTAssertEqual(place("John 3:16"), "JHN 3:16")
        XCTAssertEqual(place("Psalm 151"), "PSA 151")
        XCTAssertNil(place("Johannes 22"), "John has twenty-one chapters")
        XCTAssertNil(place("Johannes"))
        XCTAssertNil(place("ark 3"))
        XCTAssertNil(BookMatch.passage("Psalm 151", in: ContentRepository().canon(.catholic, .dutch), .dutch))
    }

    /** The choice above the books of the Bible tab, and what a query finds there. */
    func testTheBooksOfASection() {
        let books = ContentRepository().canon(.catholic, .dutch)
        XCTAssertEqual(BookSection.filter(books, query: " ", section: .gospels, lang: .dutch).map(\.id), ["MAT", "MRK", "LUK", "JHN"])
        XCTAssertEqual(BookSection.filter(books, query: "", section: .ot, lang: .dutch).first?.id, "GEN")
        XCTAssertEqual(BookSection.filter(books, query: "", section: .nt, lang: .dutch).last?.id, "REV")
        XCTAssertEqual(BookSection.filter(books, query: "Markus", section: .ot, lang: .dutch).map(\.id), ["MRK"])
        XCTAssertEqual(BookSection.filter(books, query: "evangeliën", section: .ot, lang: .dutch).map(\.id), ["MAT", "MRK", "LUK", "JHN"])
    }
}
