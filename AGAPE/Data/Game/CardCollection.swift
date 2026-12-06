import Foundation

/** A place in the Bible: a book id, a chapter and a verse (or verses, "4" or "4-6"). (CardCollection.kt) */
struct CardRef: Equatable, Hashable {
    let book: String
    let chapter: Int
    let verse: String
}

/**
 * One card of the collection (CardCollection.kt). The fourteen cards that were in the app first keep their own content
 * (`figureId` set, see `FigureCards`); every other card has its picture, name, short line and story under its own key.
 * `book`, `chapter` and `verse` say where the figure is found in the English Bible (WEB); `nl` is the same place in the
 * Statenvertaling where its numbering differs. Either one earns the card (see `CardUnlocks`). `faceX`, `faceY` and
 * `zoom` place the face in the round portrait on the back, as for the first fourteen cards.
 */
struct CardEntry: Equatable, Identifiable {
    let id: String
    /** Index into the groups: the string card_group_<group + 1>. */
    let group: Int
    let book: String
    let chapter: Int
    let verse: String
    let playable: Bool
    /** The picture's file in Content/cards, without ".webp"; empty for a figure card (see `figureId`). */
    var art: String = ""
    var nl: CardRef? = nil
    var faceX: Double = 0.5
    var faceY: Double = 0.25
    var zoom: Double = 2
    var figureId: String? = nil

    /** The short key of a new card's strings: card_x_<slug>_name, _subtitle and _about. */
    var key: String { "card_" + id.replacingOccurrences(of: ".", with: "_") }
    var nameKey: String { "\(key)_name" }
    var subtitleKey: String { "\(key)_subtitle" }
    var aboutKey: String { "\(key)_about" }
    var groupKey: String { "card_group_\(group + 1)" }
}

/**
 * When a card of the collection is earned (CardUnlocks.kt). There is no luck in it and nothing to buy: a card is
 * earned once the reader has finished the stop (the chapter) where the figure's story is told, or any later stop of
 * the same book. Adam, Eve and Tobias, the figures the journey starts with, are earned from the start.
 */
enum CardUnlocks {
    /** Figures whose card is there from the start: the two starters and the guide. */
    static let fromTheStart: Set<String> = [Figures.adam.id, Figures.eve.id, Figures.tobias.id]

    /**
     * Books that carry the same story under another id in some Bibles: Susanna (Daniel 13), Bel and the Dragon
     * (Daniel 14) and the Greek Esther.
     */
    private static func alsoIn(_ book: String, _ chapter: Int) -> String? {
        if book == "DAN" && chapter == 13 { return "SUS" }
        if book == "DAN" && chapter == 14 { return "BEL" }
        if book == "EST" { return "ESG" }
        return nil
    }

    /** True when the card set at `book` `chapter` is earned, given the best stars per level id ("GEN.4") in `stars`. */
    static func earned(_ id: String, _ book: String, _ chapter: Int, _ stars: [String: Int]) -> Bool {
        if fromTheStart.contains(id) { return true }
        let other = alsoIn(book, chapter)
        return stars.contains { level, s in
            guard s > 0, let dot = level.firstIndex(of: ".") else { return false }
            let b = String(level[..<dot])
            guard let ch = Int(level[level.index(after: dot)...]) else { return false }
            if b == book && ch >= chapter { return true }
            if let other, b == other, other != "ESG" || ch >= chapter { return true }
            return false
        }
    }
}

/** The whole collection, in the Bible's order (CardCollection.kt). Never Christ or the Father. */
enum CardCollection {
    static let all: [CardEntry] = entries.filter { !Figures.isNeverPlayable($0.id) }

    private static let index: [String: CardEntry] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func of(_ id: String) -> CardEntry? { index[id] }

    static func earned(_ card: CardEntry, _ stars: [String: Int]) -> Bool {
        if CardUnlocks.earned(card.id, card.book, card.chapter, stars) { return true }
        guard let nl = card.nl else { return false }
        return CardUnlocks.earned(card.id, nl.book, nl.chapter, stars)
    }

    /** The ids of every earned card. */
    static func earnedIds(_ stars: [String: Int]) -> Set<String> {
        Set(all.filter { earned($0, stars) }.map(\.id))
    }

    /** The reference in the reader's language: the Dutch numbering when it differs, otherwise the English one. */
    static func reference(_ card: CardEntry, dutch: Bool) -> CardRef {
        (dutch ? card.nl : nil) ?? CardRef(book: card.book, chapter: card.chapter, verse: card.verse)
    }

    /** A card that was in the app first: its figure's own card. */
    static func figure(_ id: String, _ group: Int, _ book: String, _ chapter: Int, _ verse: String, _ playable: Bool) -> CardEntry {
        CardEntry(id: id, group: group, book: book, chapter: chapter, verse: verse, playable: playable, figureId: id)
    }

    /** A new card of the collection, with its picture card_x_<slug>. */
    static func card(_ slug: String, _ group: Int, _ book: String, _ chapter: Int, _ verse: String, _ playable: Bool,
                                 _ faceX: Double, _ faceY: Double, _ zoom: Double, nl: CardRef? = nil) -> CardEntry {
        CardEntry(id: "x.\(slug)", group: group, book: book, chapter: chapter, verse: verse, playable: playable,
                  art: "card_x_\(slug)", nl: nl, faceX: faceX, faceY: faceY, zoom: zoom)
    }
}
