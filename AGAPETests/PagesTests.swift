import SwiftUI
import XCTest
@testable import AGAPE

/**
 * The app's pages themselves, opened in a window: a chapter stands at its verse, no page stays empty, the clock is legible
 * and nothing runs on behind the bars.
 */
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

    /** In other letters every verse stands elsewhere; the one being read stays at the top of the page. */
    func testOtherLettersKeepTheVerse() async throws {
        let stage = try Stage()
        defer { stage.close() }
        stage.model.nav.tab = .bible
        stage.model.nav.open(.reader(book: "PSA", chapter: 119, at: 60))
        _ = await stage.wait({ stage.reading }, until: { $0 != nil })
        let usual = stage.scrolled
        for size in [1.15, 1.6] {
            stage.model.settings.fontScale = size
            try await Task.sleep(for: .seconds(2))
            XCTAssertEqual(stage.reading?.verse, 60, "at \(size)")
        }
        XCTAssertGreaterThan(stage.scrolled, usual * 1.5, "the verses before it take more room")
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

    // MARK: What runs on behind the bars

    func testNothingShowsBehindTheButtonsAtTheFootOfAPage() async throws {
        // A page black from top to bottom, with a bar of 100 points (80, and 10 above and below it).
        let stage = try Stage { _ in
            ScrollView { Color.black.frame(height: 3000) }.footBar { Color.clear.frame(height: 80) }
        }
        defer { stage.close() }
        await stage.rest()
        stage.picture("veil-foot")
        let bar = stage.edge.bottom + 100
        XCTAssertGreaterThan(stage.light(fromFoot: bar - 4), 0.88, "the top of the bar")
        XCTAssertGreaterThan(stage.light(fromFoot: bar / 2), 0.88, "the middle of the bar")
        XCTAssertLessThan(stage.light(fromFoot: bar + 40), 0.1, "the page above it")
    }

    func testNothingShowsBehindTheTitleInTheBar() async throws {
        for plain in [false, true] {
            let stage = try Stage { _ in
                NavigationStack {
                    // A title of its own: without one the system gives a bar no height.
                    let page = ScrollView { Color.black.frame(height: 3000) }.defaultScrollAnchor(.center)
                        .navigationTitle("AGAPE").navigationBarTitleDisplayMode(.inline)
                    if plain { page.plainGround().softTopEdge() } else { page.glowGround().softTopEdge() }
                }
            }
            defer { stage.close() }
            await stage.rest()
            stage.picture("veil-top-\(plain ? "plain" : "glow")")
            XCTAssertGreaterThan(stage.light(fromTop: stage.edge.top / 2), 0.85, "behind the clock")
            XCTAssertGreaterThan(stage.light(fromTop: stage.edge.top + 22), 0.85, "behind the title")
            XCTAssertLessThan(stage.light(fromTop: stage.edge.top + 110), 0.1, "the page below its bar")
        }
    }

    /** iOS 26 turns its glass bar dark for what scrolls beneath it, also where the page's own light veil lies over that. */
    func testTheTabBarStaysLightOverADarkPage() async throws {
        let stage = try Stage { _ in FiveTabs { ScrollView { Color(white: 0.13).frame(height: 3000) }.endsAboveTabBar().tabBarVeil() } }
        defer { stage.close() }
        await stage.rest()
        stage.picture("veil-tabs")
        XCTAssertGreaterThan(stage.light(in: Stage.tabs), 0.8, "as the page comes in")
        await stage.scroll(to: 0.1)
        await stage.rest()
        XCTAssertGreaterThan(stage.light(in: Stage.tabs), 0.8, "while it scrolls")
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
    func testEveryPageOpensForTheOrientalOrthodox() async throws { try await openAll(.orientalOrthodox, dark: true, used: true) }
    func testEveryPageOpensForCatholics() async throws { try await openAll(.catholic, language: .english, glass: false, used: true) }

    /** On a phone set to very large letters, where the app takes its own largest. */
    func testEveryPageOpensInTheLargestLetters() async throws {
        try await openAll(.easternOrthodox, letters: .accessibilityExtraLarge, used: true)
    }

    private func openAll(_ tradition: Tradition, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true,
                         letters: UIContentSizeCategory? = nil, used: Bool = false) async throws {
        let stage = try Stage(tradition, language: language, dark: dark, glass: glass, letters: letters, used: used)
        defer { stage.close() }
        let nav = stage.model.nav
        let name = letters == nil ? "page-\(tradition)" : "big"
        for (i, tab) in [AppTab.home, .bible, .prayer, .calendar].enumerated() {
            nav.tab = tab
            let seen = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
            XCTAssertGreaterThan(seen, Stage.something, "\(tradition): the \(tab) tab stays empty")
            await stage.rest()
            stage.picture("\(name)-0\(i + 1)-\(tab)")
            if !dark { XCTAssertGreaterThan(stage.light(in: Stage.tabs), 0.8, "a murky tab bar on the \(tab) tab") }
            // Larger letters make longer pages.
            for (part, share) in [("b", 0.35), ("c", 0.7), ("d", 1)] where letters != nil {
                await stage.scroll(to: share)
                await stage.rest()
                stage.picture("\(name)-0\(i + 1)-\(tab)-\(part)")
                if !dark { XCTAssertGreaterThan(stage.light(in: Stage.tabs), 0.8, "a murky tab bar further down the \(tab) tab") }
            }
        }
        for (i, page) in try pages(tradition, stage.model.content).enumerated() {
            try await open(page, on: stage, picture: "\(name)-\(i + 10)-\(shortName(page))")
        }
    }

    /** On the smallest phone, the tabs and the pages that have the least room to spare there. */
    func testTheFullestPagesOnASmallPhone() async throws {
        let stage = try Stage(.catholic, size: Stage.smallPhone)
        defer { stage.close() }
        for tab in [AppTab.home, .bible, .prayer, .calendar] {
            stage.model.nav.tab = tab
            await stage.rest()
            stage.picture("small-\(tab)")
        }
        for page in [Route.reader(book: "GEN", chapter: 1), .quiz(key: "chapter:GEN.1", title: "Genesis 1"), .hour(RosaryView.id), .chotki,
                     .plan("bible-1y"), .verseDay(date: CivilDate().description, pick: false)] {
            try await open(page, on: stage, picture: "small-\(shortName(page))")
        }
    }

    /** Opens that page, waits until it stands there whole, and goes back. */
    private func open(_ page: Route, on stage: Stage, picture: String) async throws {
        stage.model.nav.open(page)
        // The page slides in over the one before.
        try await Task.sleep(for: .milliseconds(600))
        _ = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
        await stage.rest()
        // Not only on its way in: it is still there once it stands still.
        let seen = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
        XCTAssertGreaterThan(seen, Stage.something, "\(picture) stays empty")
        stage.picture(picture)
        if case .council = page {
            XCTAssertGreaterThan(stage.edges(in: Stage.foot), 60, "\(picture): its text stops where the tab bar was")
        }
        stage.model.nav.popToRoot()
        // The next page waits until this one has slid away.
        await stage.rest()
    }

    private func shortName(_ page: Route) -> Substring { String(describing: page).prefix { $0 != "(" } }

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
