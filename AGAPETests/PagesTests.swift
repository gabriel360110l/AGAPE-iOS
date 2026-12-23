import XCTest
@testable import AGAPE

/** The app's pages themselves, opened in a window: a chapter stands at its verse, no page stays empty, the clock is legible. */
@MainActor
final class PagesTests: XCTestCase {
    // MARK: The reader

    func testAChapterOpensAgainAtTheVerseItWasLeftAt() async throws {
        // Far down in the longest chapter of the Bible.
        let stage = try Stage()
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.reader(book: "PSA", chapter: 119, at: 120))
        let place = await stage.wait({ stage.reading }, until: { $0 != nil })
        XCTAssertEqual(place, ReaderPlace(openedBook: "PSA", openedChapter: 119, book: "PSA", chapter: 119, verse: 120))
    }

    func testAVerseAskedForIsBroughtToTheMiddle() async throws {
        let stage = try Stage()
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.reader(book: "JHN", chapter: 3, verse: 16))
        let place = await stage.wait({ stage.reading }, until: { $0 != nil })
        let top = try XCTUnwrap(place).verse
        XCTAssertTrue((8...15).contains(top), "John 3:16 was asked for, and verse \(top) stands at the top")
    }

    func testAFollowedReferenceComesBackToTheSameVerse() async throws {
        let stage = try Stage(language: .english)
        defer { stage.close() }
        let nav = stage.model.nav
        nav.tab = .bible
        nav.open(.reader(book: "GEN", chapter: 1, at: 14))
        let left = await stage.wait({ stage.reading }, until: { $0 != nil })
        XCTAssertEqual(left?.verse, 14)
        nav.open(.reader(book: "JHN", chapter: 1, verse: 3))
        _ = await stage.wait({ stage.reading }, until: { $0?.book == "JHN" })
        nav.bible.removeLast()
        let back = await stage.wait({ stage.reading }, until: { $0?.book == "GEN" })
        XCTAssertEqual(back, left)
    }

    func testAnotherLanguageKeepsTheVerse() async throws {
        let stage = try Stage(language: .english)
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.reader(book: "MAT", chapter: 5, at: 20))
        _ = await stage.wait({ stage.reading }, until: { $0 != nil })
        stage.model.settings.language = .dutch
        try await Task.sleep(for: .seconds(1.5))
        XCTAssertEqual(stage.reading?.verse, 20)
    }

    func testAnotherPartOfTheMeaningStartsAtItsTop() async throws {
        let stage = try Stage()
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.meaning(book: "GEN", chapter: 1, part: .full))
        await stage.rest()
        await stage.scroll(to: 0.6)
        XCTAssertGreaterThan(stage.scrolled, 200)
        try stage.choose(part: 2)
        let after = await stage.wait({ stage.scrolled }, until: { abs($0) < 1 })
        XCTAssertEqual(after, 0, accuracy: 1)
    }

    // MARK: Titles

    func testTheBarTakesATitleOverOnceItHasScrolledAway() async throws {
        let stage = try Stage()
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.council("nicaea-1"))
        await stage.rest()
        stage.picture("title-on-the-page")
        XCTAssertLessThan(stage.edges(in: Stage.barTitle), 5, "it stands large on the page")
        await stage.scroll(to: 0.2)
        await stage.rest()
        stage.picture("title-in-the-bar")
        XCTAssertGreaterThan(stage.edges(in: Stage.barTitle), 10, "it has scrolled away")
    }

    // MARK: The clock

    func testTheClockIsOnlyLightOverThePhotographOnHome() async throws {
        let stage = try Stage()
        defer { stage.close() }
        let nav = stage.model.nav
        nav.tab = .home
        let home = await stage.wait({ stage.clock }, until: { $0 == .lightContent })
        XCTAssertEqual(home, .lightContent, "at the top of Home")
        await stage.scroll(to: 1)
        let past = await stage.wait({ stage.clock }, until: { $0 != .lightContent })
        XCTAssertNotEqual(past, .lightContent, "past the photograph")
        await stage.scroll(to: 0)
        let back = await stage.wait({ stage.clock }, until: { $0 == .lightContent })
        XCTAssertEqual(back, .lightContent, "back at the top")
        nav.open(.councils)
        let page = await stage.wait({ stage.clock }, until: { $0 != .lightContent })
        XCTAssertNotEqual(page, .lightContent, "on a page over Home")
        nav.popToRoot()
        nav.tab = .prayer
        let prayer = await stage.wait({ stage.clock }, until: { $0 != .lightContent })
        XCTAssertNotEqual(prayer, .lightContent, "on another tab")
    }

    // MARK: Every page

    func testEveryPageOpensForTheEasternOrthodox() async throws { try await openAll(.easternOrthodox) }
    func testEveryPageOpensForTheOrientalOrthodox() async throws { try await openAll(.orientalOrthodox, dark: true) }
    func testEveryPageOpensForCatholics() async throws { try await openAll(.catholic, language: .english, glass: false) }

    private func openAll(_ tradition: Tradition, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true) async throws {
        let stage = try Stage(tradition, language: language, dark: dark, glass: glass)
        defer { stage.close() }
        let nav = stage.model.nav
        for tab in [AppTab.home, .bible, .prayer, .calendar] {
            nav.tab = tab
            let seen = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
            XCTAssertGreaterThan(seen, Stage.something, "\(tradition): the \(tab) tab stays empty")
        }
        for (i, page) in try pages(tradition, stage.model.content).enumerated() {
            nav.open(page)
            // The page slides in over the one before.
            try await Task.sleep(for: .milliseconds(600))
            _ = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
            await stage.rest()
            // Not only on its way in: it is still there once it stands still.
            let seen = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
            XCTAssertGreaterThan(seen, Stage.something, "\(tradition): \(page) stays empty")
            let name = String(describing: page).prefix { $0 != "(" }
            stage.picture("page-\(tradition)-\(i + 10)-\(name)")
            nav.popToRoot()
            // The next page waits until this one has slid away.
            await stage.rest()
        }
    }

    private func pages(_ tradition: Tradition, _ content: ContentRepository) throws -> [Route] {
        let book = try XCTUnwrap(content.prayerBook(tradition))
        let council = try XCTUnwrap(content.councils(tradition).first)
        let father = try XCTUnwrap(content.fathers(tradition).first)
        let saint = try XCTUnwrap(content.sectionSaints(tradition).first)
        let prayer = try XCTUnwrap(content.listedPrayers(tradition).first)
        let struggle = try XCTUnwrap(content.struggles.last)
        let plan = try XCTUnwrap(content.plans.first)
        let article = try XCTUnwrap(content.calendarArticles(tradition).first)
        return [
            .reader(book: "GEN", chapter: 1), .meaning(book: "GEN", chapter: 1), .meaning(book: "GEN", chapter: 1, part: .full),
            .meaning(book: "GEN", chapter: 1, part: .more), .quiz(key: "chapter:GEN.1", title: "Genesis 1"),
            .hour(try XCTUnwrap(book.hours.first).id), .hour(RosaryView.id), .chotki, .prayerText(prayer.id), .fasting, .prayerDay,
            .intentions, .struggles, .struggle(struggle.id), .article(article.id), .councils, .council(council.id), .fathers,
            .father(father.id), .leaders, .saints, .saint(saint.id), .plans, .plan(plan.id), .planDay(plan: plan.id, day: 1),
            .verseDay(date: CivilDate().description, pick: false), .verseArchive,
        ]
    }
}
