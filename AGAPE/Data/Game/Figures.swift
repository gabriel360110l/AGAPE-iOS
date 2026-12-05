import Foundation

/**
 * The people (and the one symbol) of the Bible Journey, each known by a fixed id such as "gen.adam", "gen.eve" or
 * "tob.tobias": the book where the figure first appears (its code in lower case), a dot, and the name in English. An
 * id never changes once it is out: it is what the game saves and what later art is looked up by. Names shown to the
 * reader come from the strings, never from the id. (Figures.kt)
 */
struct JourneyFigure: Hashable {
    let id: String
    let role: FigureRole
    /** The landscape the figure belongs to, if any; a guide walks every landscape. */
    var zone: Zone? = nil
}

enum FigureRole {
    /** A figure the reader can play as. */
    case playable
    /** The reader's travel companion on the path (Tobias). */
    case guide
    /** A saint of a landscape, shown in a medallion beside the path. */
    case portrait
    /** A sign rather than a person, such as the tree of life. */
    case symbol
}

enum Figures {
    static let adam = JourneyFigure(id: "gen.adam", role: .playable, zone: .eden)
    static let eve = JourneyFigure(id: "gen.eve", role: .playable, zone: .eden)
    static let tobias = JourneyFigure(id: "tob.tobias", role: .guide)
    static let treeOfLife = JourneyFigure(id: "gen.tree_of_life", role: .symbol, zone: .eden)
    static let noah = JourneyFigure(id: "gen.noah", role: .portrait, zone: .flood)
    static let abraham = JourneyFigure(id: "gen.abraham", role: .portrait, zone: .babel)
    static let joseph = JourneyFigure(id: "gen.joseph", role: .portrait, zone: .egypt)
    static let moses = JourneyFigure(id: "exo.moses", role: .portrait, zone: .egypt)
    static let david = JourneyFigure(id: "1sa.david", role: .portrait, zone: .land)
    static let solomon = JourneyFigure(id: "2sa.solomon", role: .portrait, zone: .land)
    static let elijah = JourneyFigure(id: "1ki.elijah", role: .portrait, zone: .exile)
    static let isaiah = JourneyFigure(id: "isa.isaiah", role: .portrait, zone: .exile)
    static let peter = JourneyFigure(id: "mat.peter", role: .portrait, zone: .galilee)
    static let paul = JourneyFigure(id: "act.paul", role: .portrait, zone: .church)

    static let all: [JourneyFigure] = [
        adam, eve, tobias, treeOfLife, noah, abraham, joseph, moses, david, solomon, elijah, isaiah, peter, paul,
    ]

    private static let index: [String: JourneyFigure] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /** The figures the reader can play as from the very start: Adam and Eve. */
    static let starters: [JourneyFigure] = [adam, eve]

    /**
     * Ids that may never be a figure to play as, and that no figure may ever carry. Christ is never a game piece: He
     * is the one the whole journey leads to, not a character the reader steers. God the Father is not pictured at all,
     * following the Church's practice of not painting the Father. `playable` drops these ids even if they were ever
     * found in a saved game, and a test keeps them out of `all`. The check ignores the book prefix, so a later figure
     * cannot slip in under another book's spelling ("mat.jesus").
     */
    static let neverPlayable: Set<String> = ["christ", "jesus", "jesus_christ", "god", "god_the_father", "father"]

    /** True when `id`, with or without its book prefix, names Christ or God the Father. */
    static func isNeverPlayable(_ id: String) -> Bool {
        let lower = id.lowercased()
        let name = lower.firstIndex(of: ".").map { String(lower[lower.index(after: $0)...]) } ?? lower
        return neverPlayable.contains(lower) || neverPlayable.contains(name)
    }

    /**
     * The names of the old `Figure` enum (before figures had ids), mapped to their ids, so anything saved with an old
     * name still finds its figure.
     */
    static let legacyNames: [String: String] = [
        "TREE_OF_LIFE": "gen.tree_of_life", "NOAH": "gen.noah", "ABRAHAM": "gen.abraham", "JOSEPH": "gen.joseph",
        "MOSES": "exo.moses", "DAVID": "1sa.david", "SOLOMON": "2sa.solomon", "ELIJAH": "1ki.elijah", "ISAIAH": "isa.isaiah",
        "PETER": "mat.peter", "PAUL": "act.paul",
    ]

    /** The figure saved as `stored`, which may be an id or an old enum name; nil when it is unknown. */
    static func resolve(_ stored: String?) -> JourneyFigure? {
        let key = (stored ?? "").trimmingCharacters(in: .whitespaces)
        if key.isEmpty { return nil }
        return index[key] ?? legacyNames[key].flatMap { index[$0] }
    }

    static func byId(_ id: String) -> JourneyFigure? { index[id] }

    /**
     * The figures the reader can play as: the starters, then those unlocked in `state`, in that order, without
     * doubles, unknown ids or anyone who may never be played.
     */
    static func playable(_ state: GameState) -> [JourneyFigure] {
        var seen = Set<String>()
        return (starters + state.figures.sorted().compactMap { resolve($0) })
            .filter { $0.role == .playable && !isNeverPlayable($0.id) }
            .filter { seen.insert($0.id).inserted }
    }

    /** The medallion figures of a zone, taken in turn along the path; Genesis's Egypt chapters show Joseph, the rest Moses. */
    static func ofZone(_ zone: Zone, _ book: String) -> [JourneyFigure] {
        switch zone {
        case .eden: [treeOfLife]
        case .flood: [noah]
        case .babel: [abraham]
        case .egypt: book == "GEN" ? [joseph] : [moses]
        case .land: [david, solomon]
        case .exile: [elijah, isaiah]
        case .galilee: [peter]
        case .church: [paul]
        }
    }
}
