import XCTest
@testable import AGAPE

/** FigureCardsTest.kt: every Journey figure has a card with its picture and its texts in English and Dutch. */
final class FigureCardsTests: XCTestCase {
    private let fields = ["subtitle", "who", "what", "source", "virtue", "from"]

    private func s(_ key: String, _ language: AppLanguage) -> String {
        let text = Strings.shared.text(key, language)
        return text == key ? "" : text
    }

    func testEveryFigureHasACard() {
        XCTAssertEqual(Figures.all.map(\.id), FigureCards.all.map(\.figureId))
        for f in Figures.all { XCTAssertNotNil(FigureCards.of(f.id), "no card for \(f.id)") }
    }

    func testEveryCardHasItsPicture() {
        let pictures = [
            "gen.adam": "card_gen_adam", "gen.eve": "card_gen_eve", "tob.tobias": "card_tob_tobias", "gen.tree_of_life": "card_gen_tree_of_life",
            "gen.noah": "card_gen_noah", "gen.abraham": "card_gen_abraham", "gen.joseph": "card_gen_joseph", "exo.moses": "card_exo_moses",
            "1sa.david": "card_sa1_david", "2sa.solomon": "card_sa2_solomon", "1ki.elijah": "card_ki1_elijah", "isa.isaiah": "card_isa_isaiah",
            "mat.peter": "card_mat_peter", "act.paul": "card_act_paul",
        ]
        XCTAssertEqual(Set(Figures.all.map(\.id)), Set(pictures.keys))
        for card in FigureCards.all {
            XCTAssertEqual(card.art, pictures[card.figureId])
            let data = ContentFiles.data("cards/\(card.art).webp")
            XCTAssertNotNil(data, "missing \(card.art)")
            XCTAssertLessThan(data?.count ?? 0, 150_000, "\(card.art) is too big for a card picture")
            XCTAssertNotNil(FigureCards.picture(card), "\(card.art) does not decode")
        }
    }

    func testEveryCardIsWrittenInEnglishAndDutch() {
        for card in FigureCards.all {
            for f in fields {
                let key = "card_\(card.key)_\(f)"
                XCTAssertFalse(s(key, .english).isEmpty, "\(key) missing in English")
                XCTAssertFalse(s(key, .dutch).isEmpty, "\(key) missing in Dutch")
            }
        }
        for key in ["card_open", "card_more_info", "card_flip_back", "card_side_front", "card_side_back", "card_label_source",
                    "card_label_virtue", "card_label_from", "card_who_he", "card_who_she", "card_who_it", "card_what_he",
                    "card_what_she", "card_what_it", "card_role_playable", "card_role_guide", "card_role_symbol", "legal_fonts"] {
            XCTAssertFalse(s(key, .english).isEmpty, "\(key) missing in English")
            XCTAssertFalse(s(key, .dutch).isEmpty, "\(key) missing in Dutch")
        }
    }

    func testReferencesPointToTheSameChaptersInBothLanguages() {
        func digits(_ text: String) -> [String] {
            text.split(whereSeparator: { !$0.isNumber }).map(String.init)
        }
        for card in FigureCards.all {
            let key = "card_\(card.key)_source"
            XCTAssertEqual(digits(s(key, .english)), digits(s(key, .dutch)), key)
        }
        XCTAssertEqual(s("card_tobias_source", .english), "Tobit 5–6; 11")
        XCTAssertEqual(s("card_tree_source", .english), "Genesis 2:9; Revelation 22:2")
        XCTAssertEqual(s("card_tree_source", .dutch), "Genesis 2:9; Openbaring 22:2")
    }

    func testMosesReadsExactlyAsAgreed() {
        XCTAssertEqual(s("card_moses_subtitle", .dutch), "Leider van Gods volk")
        XCTAssertEqual(s("card_moses_who", .dutch), "Mozes groeide op aan het hof van Farao. God riep hem bij de brandende braamstruik om Zijn volk uit Egypte te bevrijden.")
        XCTAssertEqual(s("card_moses_what", .dutch), "Hij leidde het volk door de Rode Zee en ontving de Tien Geboden op de berg Sinaï.")
        XCTAssertEqual(s("card_moses_source", .dutch), "Exodus 3; 14; 20")
        XCTAssertEqual(s("card_moses_virtue", .dutch), "Gehoorzaam")
        XCTAssertEqual(s("card_moses_from", .dutch), "Exodus")
    }

    func testChristAndTheFatherNeverGetACard() {
        for id in ["christ", "mat.jesus", "jesus_christ", "god", "gen.god_the_father", "father"] { XCTAssertNil(FigureCards.of(id), id) }
        for card in FigureCards.all { XCTAssertFalse(Figures.isNeverPlayable(card.figureId), card.figureId) }
    }

    func testEachSourceStartsWithTheBookItIsFoundIn() {
        for card in FigureCards.all {
            for language in [AppLanguage.english, .dutch] {
                let book = s("card_\(card.key)_from", language)
                let source = s("card_\(card.key)_source", language)
                XCTAssertTrue(source.hasPrefix(book), "\(card.key): \"\(source)\" does not start with \"\(book)\"")
            }
        }
    }

    func testCardsTellWhichSideIsShown() {
        XCTAssertEqual(s("card_side_front", .english), "Front"); XCTAssertEqual(s("card_side_back", .english), "Back")
        XCTAssertEqual(s("card_side_front", .dutch), "Voorkant"); XCTAssertEqual(s("card_side_back", .dutch), "Achterkant")
        XCTAssertEqual(s("card_label_from", .dutch), "Te vinden in")
    }

    /** The pop-up keeps the card within three quarters of the screen's height, 360 points wide and off the edges. */
    func testTheCardFitsTheScreen() {
        XCTAssertEqual(FigureCardLayout.dialogWidth(CGSize(width: 390, height: 844)), 358)
        XCTAssertEqual(FigureCardLayout.dialogWidth(CGSize(width: 1024, height: 1366)), 360)
        let landscape = CGSize(width: 844, height: 390)
        XCTAssertEqual(FigureCardLayout.dialogWidth(landscape), 390 * 0.75 * 0.75, accuracy: 0.001)
        XCTAssertLessThanOrEqual(FigureCardLayout.dialogWidth(landscape) / FigureCardLayout.aspect, landscape.height * 0.75 + 0.001)
        XCTAssertEqual(FigureCardLayout.dialogWidth(CGSize(width: 100, height: 100)), 160)
        XCTAssertEqual(FigureCardLayout.flipMs, 400)
        XCTAssertEqual(FigureCardLayout.announceDelayMs(reduceMotion: false), 450)
        XCTAssertEqual(FigureCardLayout.announceDelayMs(reduceMotion: true), 0)
    }

    /** The round portrait on the back never shows past the picture's edge. */
    func testThePortraitStaysInsideThePicture() {
        for card in FigureCards.all {
            let z = card.portraitZoom, tall: CGFloat = 804.0 / 600.0
            let shift = FigureCardLayout.portraitShift(card, tall: tall)
            XCTAssertLessThanOrEqual(abs(shift.width), 0.5 * z - 0.5 + 1e-9, card.key)
            XCTAssertLessThanOrEqual(shift.height, 0.5 * z - 0.5 + 1e-9, card.key)
            XCTAssertGreaterThanOrEqual(shift.height, 0.5 - (tall - 0.5) * z - 1e-9, card.key)
        }
    }
}
