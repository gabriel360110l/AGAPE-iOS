import XCTest
@testable import AGAPE

/** CardCollectionTest.kt: the 172 cards, their texts and pictures, and when a card is earned. */
final class CardCollectionTests: XCTestCase {
    private let new = CardCollection.all.filter { $0.figureId == nil }

    private func s(_ key: String, _ language: AppLanguage) -> String {
        let text = Strings.shared.text(key, language)
        return text == key ? "" : text
    }

    func testAllCardsAreThereInCanonicalOrder() {
        XCTAssertEqual(CardCollection.all.count, 172)
        XCTAssertEqual(new.count, 158)
        XCTAssertEqual(Set(Figures.all.map(\.id)), Set(CardCollection.all.compactMap(\.figureId)))
        XCTAssertEqual(Set(CardCollection.all.map(\.id)).count, CardCollection.all.count)
        let groups = CardCollection.all.map(\.group)
        XCTAssertEqual(groups.sorted(), groups)
        var distinct: [Int] = []
        for g in groups where distinct.last != g { distinct.append(g) }
        XCTAssertEqual(Array(0..<CardCollection.groupCount), distinct)
        XCTAssertEqual(CardCollection.all.first?.id, "gen.adam")
        XCTAssertEqual(CardCollection.all.last?.id, "x.michael")
    }

    func testEveryNewCardHasItsTextsInEnglishAndDutch() {
        for g in 1...CardCollection.groupCount {
            XCTAssertFalse(s("card_group_\(g)", .english).isEmpty)
            XCTAssertFalse(s("card_group_\(g)", .dutch).isEmpty)
        }
        for card in new {
            for key in [card.nameKey, card.subtitleKey, card.aboutKey] {
                let en = s(key, .english), nl = s(key, .dutch)
                XCTAssertFalse(en.isEmpty, "\(key) missing in English")
                XCTAssertFalse(nl.isEmpty, "\(key) missing in Dutch")
                // Plain Dutch: no em dashes, and none of our own notes such as "(let op: schurk)" on a card.
                for text in [en, nl] { XCTAssertFalse(text.contains("—") || text.contains("let op"), text) }
            }
        }
        for key in ["cards_title", "cards_hint", "cards_locked", "cards_count#one", "cards_count#other", "card_story",
                    "card_role_collect", "journey_begin", "journey_go_on"] {
            XCTAssertFalse(s(key, .english).isEmpty, key)
            XCTAssertFalse(s(key, .dutch).isEmpty, key)
        }
    }

    func testEveryNewCardHasASmallPicture() {
        var total = 0
        for card in new {
            XCTAssertEqual(card.art, card.key)
            let data = ContentFiles.data("cards/\(card.art).webp")
            XCTAssertNotNil(data, "missing \(card.art)")
            XCTAssertLessThan(data?.count ?? 0, 80_000, "\(card.art) is too big")
            total += data?.count ?? 0
        }
        XCTAssertLessThan(total, 7_000_000, "the pictures together are \(total) bytes")
        XCTAssertNotNil(FigureCards.picture(art: "card_x_abel"), "card_x_abel does not decode")
    }

    func testDutchReferencesFollowTheStatenvertaling() {
        func nl(_ id: String) -> CardRef? { CardCollection.of(id)?.nl }
        XCTAssertEqual(nl("x.susanna"), CardRef(book: "SUS", chapter: 1, verse: "42"))
        XCTAssertEqual(nl("x.habakkuk"), CardRef(book: "BEL", chapter: 1, verse: "33"))
        XCTAssertEqual(nl("x.daniel"), CardRef(book: "DAN", chapter: 6, verse: "24"))
        XCTAssertEqual(nl("x.andrew"), CardRef(book: "JHN", chapter: 1, verse: "42"))
        XCTAssertEqual(CardCollection.of("x.shadrach_meshach_and_abednego")?.verse, "93")
        let daniel = CardCollection.of("x.daniel")!
        XCTAssertEqual(CardCollection.reference(daniel, dutch: true), CardRef(book: "DAN", chapter: 6, verse: "24"))
        XCTAssertEqual(CardCollection.reference(daniel, dutch: false), CardRef(book: "DAN", chapter: 6, verse: "23"))
        for card in new {
            XCTAssertTrue((1...3.5).contains(card.zoom) && (0...1).contains(card.faceX) && (0...1).contains(card.faceY), card.id)
        }
    }

    func testChristAndTheFatherAreNeverACard() {
        for card in CardCollection.all { XCTAssertFalse(Figures.isNeverPlayable(card.id), card.id) }
        for n in ["jesus", "christ", "god", "father"] {
            XCTAssertFalse(CardCollection.all.contains { $0.id.split(separator: ".").last.map(String.init) == n })
        }
    }

    func testACardIsEarnedWhenItsStopIsFinished() {
        let abel = CardCollection.of("x.abel")!
        XCTAssertEqual(abel.book, "GEN")
        XCTAssertEqual(abel.chapter, 4)
        XCTAssertFalse(CardCollection.earned(abel, [:]))
        XCTAssertFalse(CardCollection.earned(abel, ["GEN.3": 3]))
        XCTAssertFalse(CardCollection.earned(abel, ["GEN.4": 0]))
        XCTAssertTrue(CardCollection.earned(abel, ["GEN.4": 1]))
        XCTAssertTrue(CardCollection.earned(abel, ["GEN.12": 2]))
        XCTAssertFalse(CardCollection.earned(abel, ["EXO.20": 3]))
        // Adam, Eve and Tobias are there from the start.
        for id in CardUnlocks.fromTheStart { XCTAssertTrue(CardCollection.earned(CardCollection.of(id)!, [:]), id) }
        XCTAssertEqual(CardUnlocks.fromTheStart, ["gen.adam", "gen.eve", "tob.tobias"])
        // Susanna is Daniel 13, or a book of her own in some Bibles.
        let susanna = CardCollection.of("x.susanna")!
        XCTAssertTrue(CardCollection.earned(susanna, ["DAN.13": 1]))
        XCTAssertTrue(CardCollection.earned(susanna, ["SUS.1": 1]))
        XCTAssertFalse(CardCollection.earned(susanna, ["DAN.12": 3]))
        // Habakkuk's visit is Daniel 14, or Bel and the Dragon in the Statenvertaling.
        let habakkuk = CardCollection.of("x.habakkuk")!
        XCTAssertTrue(CardCollection.earned(habakkuk, ["DAN.14": 1]))
        XCTAssertTrue(CardCollection.earned(habakkuk, ["BEL.1": 1]))
        XCTAssertFalse(CardCollection.earned(habakkuk, ["DAN.13": 3]))
        // Milestones and other ids without a chapter earn nothing.
        XCTAssertFalse(CardCollection.earned(abel, ["milestone.1": 3]))
        XCTAssertFalse(CardCollection.earned(abel, ["MS.0.1": 3]))
    }

    func testEarnedIdsCountsOnlyWhatIsEarned() {
        XCTAssertEqual(CardCollection.earnedIds([:]), CardUnlocks.fromTheStart)
        XCTAssertTrue(CardCollection.earnedIds(["GEN.4": 1]).isSuperset(of: ["x.abel", "x.cain", "x.seth"]))
    }
}
