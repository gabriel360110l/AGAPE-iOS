import XCTest
@testable import AGAPE

/** AboutPagesTest.kt: every page of "About AGAPE" complete in both languages, and the long notes gone from the prayer books. */
final class AboutTests: XCTestCase {
    func testReadsAPageIntoCards() {
        let page = "# Title\n\nleft out\n\n## First\n\nOne line.\n- A point\n\n## Second\n\n**Bold** words.\n"
        XCTAssertEqual(AboutPart.read(page), [
            AboutPart(title: "First", body: ["One line.", "- A point"]),
            AboutPart(title: "Second", body: ["**Bold** words."]),
        ])
    }

    func testEveryPageHasTheSameCardsInBothLanguages() {
        for page in AboutPage.allCases {
            let en = page.parts(.english), nl = page.parts(.dutch)
            XCTAssertFalse(en.isEmpty, page.id)
            XCTAssertEqual(en.map(\.body.count), nl.map(\.body.count), page.id)
            for part in en + nl {
                XCTAssertFalse(part.body.isEmpty, "\(page.id) \(part.title)")
                for line in part.body {
                    XCTAssertFalse(BoldMarks.split(line).contains { $0.words.contains("*") }, "\(page.id): \(line)")
                }
            }
            for language in AppLanguage.allCases {
                XCTAssertNotEqual(L(page.titleKey, language), page.titleKey)
                XCTAssertNotEqual(L(page.hintKey, language), page.hintKey)
            }
        }
    }

    func testThePrayerBooksOpenWithAShortWord() throws {
        for tradition in Tradition.allCases {
            let intro = try XCTUnwrap(ContentRepository().prayerBook(tradition)).intro
            for words in [intro.en, intro.nl] {
                XCTAssertFalse(words.isEmpty, tradition.rawValue)
                XCTAssertLessThan(words.count, 200, tradition.rawValue)
                XCTAssertNil(words.range(of: "Statenvertaling|World English|api\\.|provisional|voorlopig", options: .regularExpression), words)
            }
        }
    }

    /** CC BY and CC BY-SA ask for the maker's name, the licence and a link; the pictures page is where they stand. */
    func testPicturesThatNeedACreditHaveOne() {
        let content = ContentRepository()
        XCTAssertFalse(content.backgrounds.isEmpty)
        for photo in content.backgrounds where photo.licence.hasPrefix("CC BY") {
            let artist = photo.artist ?? ""
            XCTAssertFalse(artist.isEmpty, photo.file)
            XCTAssertEqual(Credit(title: "", text: "", url: photo.source).link?.scheme, "https", photo.file)
            XCTAssertEqual(Credit.text(photo.artist, photo.licence), "\(artist) · \(photo.licence)")
        }
        for icon in content.icons { XCTAssertNotNil(Credit(title: "", text: "", url: icon.source).link, icon.key) }
        XCTAssertEqual(Credit.text("Unknown", "Public domain"), "Public domain")
        XCTAssertEqual(Credit.text(nil, "CC0"), "CC0")
        XCTAssertNil(Credit(title: "Painted for AGAPE", text: "CC0", url: "").link)
    }

    func testAFeastNoteSaysMoreThanItsSource() {
        func note(_ en: String, _ nl: String) -> String? {
            SaintFeast(tradition: .catholic, calendar: "gregorian", month: 1, day: 1, name: nil,
                       date: L10n(en: "1 January", nl: "1 januari"), note: L10n(en: en, nl: nl)).shownNote(.dutch)
        }
        XCTAssertNil(note("Roman Martyrology.", "Romeins martyrologium."))
        XCTAssertEqual(note("General Roman Calendar (optional memorial).", "Algemene Romeinse Kalender (vrije gedachtenis)."), "Vrije gedachtenis")
        XCTAssertEqual(note("In most years 9 May.", "In de meeste jaren 9 mei."), "In de meeste jaren 9 mei.")
    }
}
