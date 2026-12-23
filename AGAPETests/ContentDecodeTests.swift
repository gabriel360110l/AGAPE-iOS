import XCTest
@testable import AGAPE

/**
 * Every bundled JSON file decodes into its Swift model, strictly (IOS_PORT.md §5.7 and §9): a content PR on Android
 * that renames a field or adds an enum case fails here instead of leaving a screen silently empty.
 * tools/check_content_schema.py runs the same check without Xcode.
 */
final class ContentDecodeTests: XCTestCase {
    private let decoder = JSONDecoder()

    private func decode<T: Decodable>(_ path: String, as type: T.Type, file: StaticString = #filePath, line: UInt = #line) {
        guard let data = ContentFiles.data(path) else { return XCTFail("Missing \(path)", file: file, line: line) }
        do { _ = try decoder.decode(T.self, from: data) } catch { XCTFail("\(path): \(error)", file: file, line: line) }
    }

    func testEveryContentFileDecodes() {
        decode("content/books.json", as: [Book].self)
        for t in ["eo", "oo", "ca"] { decode("content/prayers_\(t).json", as: PrayerBook.self) }
        decode("content/prayers_extra.json", as: [Prayer].self)
        decode("content/plans.json", as: [PlanDefinition].self)
        decode("content/quizzes/index.json", as: QuizFile.self)
        decode("content/councils.json", as: [Council].self)
        decode("content/council_texts.json", as: [String: CouncilTexts].self)
        decode("content/church.json", as: ChurchFile.self)
        decode("content/verse_of_day.json", as: VerseOfDayFile.self)
        decode("content/icons.json", as: [IconEntry].self)
        decode("content/saints_unified.json", as: UnifiedSaints.self)
        decode("backgrounds/backgrounds.json", as: [BackgroundEntry].self)
        decode("content/saints.json", as: SaintsFile.self)
        decode("content/tradition_filters.json", as: TraditionFilters.self)
        decode("content/struggles.json", as: [Struggle].self)
    }

    func testEveryCommentaryAndQuizDecodes() throws {
        let content = ContentRepository()
        for book in content.books {
            if ContentFiles.data("content/commentary/\(book.id).json") != nil {
                decode("content/commentary/\(book.id).json", as: BookCommentary.self)
            }
            if ContentFiles.data("content/quizzes/\(book.id).json") != nil {
                decode("content/quizzes/\(book.id).json", as: [String: [QuizQuestion]].self)
            }
        }
        XCTAssertNotNil(content.quiz("chapter:MAT.1"), "Chapter quizzes are read from quizzes/MAT.json")
    }

    func testLocalCouncilsAreKeptApart() {
        let content = ContentRepository()
        XCTAssertEqual(content.councils(.easternOrthodox).count, 7)
        XCTAssertEqual(content.councils(.orientalOrthodox).count, 3)
        XCTAssertFalse(content.localCouncils.isEmpty)
        XCTAssertFalse(content.everyCouncil.contains { $0.local == true })
    }

    func testSaintsSection() {
        let content = ContentRepository()
        XCTAssertGreaterThan(content.sectionSaints.count, 400)
        XCTAssertNotNil(content.sectionSaint("theotokos"))
        for saint in content.sectionSaints {
            XCTAssertFalse(saint.feasts.isEmpty, saint.id)
            if let father = saint.father { XCTAssertNotNil(content.father(father), "\(saint.id) → \(father)") }
        }
    }

    func testCalendarArticles() {
        let content = ContentRepository()
        for tradition in Tradition.allCases {
            XCTAssertFalse(content.calendarArticles(tradition).isEmpty, "\(tradition)")
        }
    }
}
