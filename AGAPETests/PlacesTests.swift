import XCTest
@testable import AGAPE

/** PlacesTest.kt: the app opens again where it was closed. */
final class PlacesTests: XCTestCase {
    private func fresh() -> UserDefaults {
        let name = "places-test-\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    func testThePagesSurviveTheTripToDiskAndBack() throws {
        let pages: [Route] = [
            .reader(book: "GEN", chapter: 3, verse: 0, at: 12), .hour("vespers"), .prayerText("p"), .article("a"), .councils, .council("nicaea-1"),
            .fathers, .father("leo"), .leaders, .saints, .saint("theotokos"), .chotki, .fasting, .prayerDay, .intentions, .struggles,
            .struggle("pride"), .plans, .plan("mark"), .planDay(plan: "mark", day: 3), .quiz(key: "chapter:MAT.1", title: "Matthew 1"),
            .verseDay(date: "2026-12-21", pick: true), .verseArchive,
        ]
        for tab in [AppTab.home, .bible, .calendar, .prayer, .search] {
            let place = LastPlace(tab: tab, pages: pages)
            XCTAssertEqual(try JSONDecoder().decode(LastPlace.self, from: JSONEncoder().encode(place)), place)
        }
    }

    func testAQuizIsNotReopenedNorAnythingAboveIt() {
        let place = LastPlace(tab: .bible, pages: [.reader(book: "GEN", chapter: 1), .quiz(key: "chapter:GEN.1", title: "Genesis 1"), .plans])
        XCTAssertEqual(place.reopened(nil).pages, [.reader(book: "GEN", chapter: 1)])
        XCTAssertEqual(place.reopened(nil).tab, .bible)
    }

    func testAVersePictureComesBackWithoutAskingForAPhoto() {
        let place = LastPlace(tab: .home, pages: [.verseArchive, .verseDay(date: "2026-12-01", pick: true)])
        XCTAssertEqual(place.reopened(nil).pages, [.verseArchive, .verseDay(date: "2026-12-01", pick: false)])
    }

    func testTheChapterOnTopOpensWhereItWasLeftWithoutLightingAVerse() {
        let place = LastPlace(tab: .bible, pages: [.reader(book: "JHN", chapter: 3, verse: 16), .council("nicaea-1")])
        // The reader turned from John 3 to John 4 on the same page.
        let reading = ReaderPlace(openedBook: "JHN", openedChapter: 3, book: "JHN", chapter: 4, verse: 9)
        XCTAssertEqual(place.reopened(reading).pages, [.reader(book: "JHN", chapter: 4, verse: 0, at: 9), .council("nicaea-1")])
        // Where another page stood is not applied to this one.
        let other = ReaderPlace(openedBook: "GEN", openedChapter: 1, book: "GEN", chapter: 2, verse: 4)
        XCTAssertEqual(place.reopened(other), place)
        XCTAssertEqual(place.reopened(nil), place)
    }

    func testOnlyTheTopmostChapterTakesThePlace() {
        let place = LastPlace(tab: .search, pages: [.reader(book: "ROM", chapter: 8), .reader(book: "ROM", chapter: 8, verse: 28)])
        let reading = ReaderPlace(openedBook: "ROM", openedChapter: 8, book: "ROM", chapter: 8, verse: 5)
        XCTAssertEqual(place.reopened(reading).pages, [.reader(book: "ROM", chapter: 8), .reader(book: "ROM", chapter: 8, verse: 0, at: 5)])
    }

    func testWhatCannotBeReadIsForgotten() {
        let d = fresh()
        XCTAssertNil(LastPlaceStore(defaults: d).restore())
        d.set("not data", forKey: "last_place")
        XCTAssertNil(LastPlaceStore(defaults: d).restore())
        // A page of the game that moved to its own app, or of a later version.
        d.set(Data(#"{"tab":"home","pages":[{"journey":{}}]}"#.utf8), forKey: "last_place")
        XCTAssertNil(LastPlaceStore(defaults: d).restore())
    }

    func testTheNextLaunchStartsThere() throws {
        let d = fresh()
        let store = LastPlaceStore(defaults: d)
        let nav = Navigation()
        nav.tab = .prayer
        nav.open(.struggles)
        nav.open(.reader(book: "PSA", chapter: 51))
        store.save(nav.place)
        store.save(ReaderPlace(openedBook: "PSA", openedChapter: 51, book: "PSA", chapter: 51, verse: 10))

        let next = Navigation(try XCTUnwrap(LastPlaceStore(defaults: d).restore()))
        XCTAssertEqual(next.tab, .prayer)
        XCTAssertEqual(next.prayer, [.struggles, .reader(book: "PSA", chapter: 51, verse: 0, at: 10)])
        XCTAssertTrue(next.home.isEmpty)
        next.popToRoot()
        XCTAssertEqual(next.place, LastPlace(tab: .prayer, pages: []))
    }

    func testALinkToHomeClosesWhatWasReopenedThere() {
        let nav = Navigation(LastPlace(tab: .home, pages: [.plans]))
        nav.handle(URL(string: "agape://home")!)
        XCTAssertEqual(nav.place, LastPlace(tab: .home, pages: []))
    }
}
