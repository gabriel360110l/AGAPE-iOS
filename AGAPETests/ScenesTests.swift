import XCTest
@testable import AGAPE

/** The pictured stories of the Journey (ScenesTest.kt), read from the bundled Content/content/scenes.json. */
final class ScenesTests: XCTestCase {
    private let book = Scenes.loadBundled()
    private let content = ContentRepository()

    func testTheBundledFileReads() {
        XCTAssertFalse(book.scenes.isEmpty, "scenes.json is missing or does not read")
    }

    func testGenesisIsToldInAboutTwentyScenesThatCoverEveryChapterOnce() {
        let gen = book.scenes.filter { $0.book == "GEN" }
        XCTAssertTrue((18...26).contains(gen.count), "about twenty scenes for Genesis, got \(gen.count)")
        let chapters = gen.flatMap { Array($0.from...$0.to) }
        XCTAssertEqual(chapters.sorted(), Array(1...50))
        XCTAssertEqual(chapters.count, Set(chapters).count)
    }

    func testIdsAreUniqueAndNamespacedByTheirBook() {
        let ids = book.scenes.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
        for s in book.scenes { XCTAssertTrue(s.id.hasPrefix(s.book.lowercased() + "."), s.id) }
    }

    func testChaptersAndVersesLieInsideTheBookInBothLanguages() {
        for s in book.scenes {
            let b = content.book(s.book)
            XCTAssertNotNil(b, "\(s.id): book \(s.book)")
            for lang in AppLanguage.allCases {
                let count = b?.chapters[lang.tag] ?? 0
                XCTAssertTrue(s.from >= 1 && s.from <= s.to && s.to <= count, "\(s.id) \(lang.tag)")
            }
            XCTAssertEqual(s.verse.book, s.book, s.id)
            XCTAssertTrue((s.from...s.to).contains(s.verse.chapter), "\(s.id): its verse lies in its own chapters")
            XCTAssertGreaterThanOrEqual(s.verse.verse, 1, s.id)
        }
    }

    func testEverySceneStandsInTheLandscapeOfItsChapters() {
        for s in book.scenes { XCTAssertEqual(s.zone, Zones.of(s.book, s.from, 0), s.id) }
    }

    func testScenesAreDrawnOnlyFromTheJourneysOwnPropsAndFigures() {
        for s in book.scenes {
            XCTAssertFalse(s.props.isEmpty, "\(s.id) has something to draw")
            for p in s.props { XCTAssertNotNil(Prop.named(p), "\(s.id): prop \(p)") }
            for id in s.figures {
                let f = Figures.byId(id)
                XCTAssertNotNil(f, "\(s.id): figure \(id)")
                XCTAssertFalse(Figures.isNeverPlayable(id), "\(s.id): \(id)")
                XCTAssertNotEqual(f?.role, .guide, "\(s.id): \(id)")
            }
            XCTAssertLessThanOrEqual(s.figures.count, 2, "\(s.id): at most two figures")
        }
    }

    func testEveryPropHasItsAndroidName() {
        XCTAssertEqual(Prop.named("BLOSSOM_TREE"), .blossomTree)
        XCTAssertEqual(Prop.named("CITY_WALLS"), .cityWalls)
        XCTAssertEqual(Prop.named("STARS"), .stars)
        XCTAssertEqual(Prop.named("GOLDEN_GATE"), .goldenGate)
        XCTAssertNil(Prop.named("UNICORN"))
    }

    func testTitlesAndAltTextAreWrittenInBothLanguagesWithoutDashes() {
        for s in book.scenes {
            for text in [s.title.en, s.title.nl, s.alt.en, s.alt.nl] {
                XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, s.id)
                XCTAssertFalse(text.contains("—") || text.contains("–") || text.contains(" - "), "\(s.id): no dashes in \"\(text)\"")
            }
            XCTAssertTrue(s.alt.en.hasSuffix(".") && s.alt.nl.hasSuffix("."), "\(s.id): alt text is a sentence")
            XCTAssertNotEqual(s.alt.nl, s.alt.en, "\(s.id): Dutch differs from English")
        }
    }

    func testASceneIsSepiaThenColouredThenGold() throws {
        let ark = try XCTUnwrap(book.scenes.first { $0.id == "gen.ark" })
        XCTAssertEqual(ark.levelIds, ["GEN.6", "GEN.7"])
        XCTAssertEqual(Scenes.tone(ark, [:]), .sepia)
        XCTAssertEqual(Scenes.tone(ark, ["GEN.5": 3, "GEN.8": 3]), .sepia)
        XCTAssertEqual(Scenes.tone(ark, ["GEN.6": 1]), .colour)
        XCTAssertEqual(Scenes.tone(ark, ["GEN.6": 3, "GEN.7": 2]), .colour)
        XCTAssertEqual(Scenes.tone(ark, ["GEN.6": 3, "GEN.7": 3]), .gold)
    }

    func testASceneIsShownOnceAtItsFirstStopAndFoundForEachOfItsChapters() {
        XCTAssertEqual(Scenes.startingAt(book, "GEN", 6)?.id, "gen.ark")
        XCTAssertNil(Scenes.startingAt(book, "GEN", 7))
        XCTAssertEqual(Scenes.of(book, "GEN", 7)?.id, "gen.ark")
        XCTAssertNil(Scenes.of(book, "XYZ", 1))
    }

    func testABrokenOrOlderFileStillReads() throws {
        let json = #"{"scenes":[{"id":"gen.x","book":"GEN","from":1,"to":1,"zone":"EDEN","verse":{"book":"GEN","chapter":1,"verse":1},"title":{"en":"A"},"alt":{"en":"B."},"extra":1}]}"#
        let s = try Scenes.parse(Data(json.utf8))
        XCTAssertEqual(s.version, 1)
        XCTAssertEqual(s.scenes.count, 1)
        XCTAssertTrue(s.scenes[0].figures.isEmpty)
    }
}
