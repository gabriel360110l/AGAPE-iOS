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
            .reader(book: "GEN", chapter: 3, verse: 0, at: 12), .meaning(book: "GEN", chapter: 3, part: .full), .hour("vespers"), .prayerText("p"), .article("a"), .councils, .council("nicaea-1"),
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
        XCTAssertEqual(place.reopened([]).pages, [.reader(book: "GEN", chapter: 1)])
        XCTAssertEqual(place.reopened([]).tab, .bible)
    }

    func testAVersePictureComesBackWithoutAskingForAPhoto() {
        let place = LastPlace(tab: .home, pages: [.verseArchive, .verseDay(date: "2026-12-01", pick: true)])
        XCTAssertEqual(place.reopened([]).pages, [.verseArchive, .verseDay(date: "2026-12-01", pick: false)])
    }

    func testTheChapterOnTopOpensWhereItWasLeftWithoutLightingAVerse() {
        let place = LastPlace(tab: .bible, pages: [.reader(book: "JHN", chapter: 3, verse: 16), .council("nicaea-1")])
        // The reader turned from John 3 to John 4 on the same page.
        let reading = ReaderPlace(openedBook: "JHN", openedChapter: 3, book: "JHN", chapter: 4, verse: 9)
        XCTAssertEqual(place.reopened([reading]).pages, [.reader(book: "JHN", chapter: 4, verse: 0, at: 9), .council("nicaea-1")])
        // Where another page stood is not applied to this one.
        let other = ReaderPlace(openedBook: "GEN", openedChapter: 1, book: "GEN", chapter: 2, verse: 4)
        XCTAssertEqual(place.reopened([other]), place)
        XCTAssertEqual(place.reopened([]), place)
    }

    func testEveryChapterOfAFollowedReferenceOpensWhereItWasLeft() {
        // Genesis 1, read on to Genesis 3; its meaning; and a cross-reference opened from there.
        let store = LastPlaceStore(defaults: fresh())
        store.save(LastPlace(tab: .bible, pages: [
            .reader(book: "GEN", chapter: 1, verse: 12), .meaning(book: "GEN", chapter: 3), .reader(book: "ROM", chapter: 5, verse: 12),
        ]))
        store.save(ReaderPlace(openedBook: "GEN", openedChapter: 1, book: "GEN", chapter: 2, verse: 4))
        store.save(ReaderPlace(openedBook: "GEN", openedChapter: 1, book: "GEN", chapter: 3, verse: 7))
        store.save(ReaderPlace(openedBook: "ROM", openedChapter: 5, book: "ROM", chapter: 5, verse: 10))
        XCTAssertEqual(store.restore()?.pages, [
            .reader(book: "GEN", chapter: 3, at: 7), .meaning(book: "GEN", chapter: 3), .reader(book: "ROM", chapter: 5, at: 10),
        ])
    }

    func testOnlyTheLastPlacesInTheBibleAreKept() {
        let d = fresh()
        let store = LastPlaceStore(defaults: d)
        for chapter in 1...12 { store.save(ReaderPlace(openedBook: "PSA", openedChapter: chapter, book: "PSA", chapter: chapter, verse: 3)) }
        store.save(LastPlace(tab: .bible, pages: [.reader(book: "PSA", chapter: 4), .reader(book: "PSA", chapter: 12)]))
        XCTAssertEqual(LastPlaceStore(defaults: d).restore()?.pages, [.reader(book: "PSA", chapter: 4), .reader(book: "PSA", chapter: 12, at: 3)])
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

    func testALinkToPrayerOpensTheTabItselfOrItsHour() {
        let nav = Navigation(LastPlace(tab: .prayer, pages: [.struggles]))
        nav.handle(URL(string: "agape://prayer")!)
        XCTAssertEqual(nav.place, LastPlace(tab: .prayer, pages: []))
        nav.handle(URL(string: "agape://prayer/vespers")!)
        XCTAssertEqual(nav.place, LastPlace(tab: .prayer, pages: [.hour("vespers")]))
    }

    func testAnOldLinkToPsalm151OpensItsNewPlace() {
        let nav = Navigation()
        nav.handle(URL(string: "agape://bible/PS2/1?verse=4")!)
        XCTAssertEqual(nav.place, LastPlace(tab: .bible, pages: [.reader(book: "PSA", chapter: 151, verse: 4)]))
        nav.handle(URL(string: "agape://bible/JHN/3?verse=16")!)
        XCTAssertEqual(nav.place, LastPlace(tab: .bible, pages: [.reader(book: "JHN", chapter: 3, verse: 16)]))
    }
}
