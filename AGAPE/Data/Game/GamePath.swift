import Foundation

/** A book of the reader's canon as the path needs it: its id, testament and chapter count in the shown language. */
struct PathBook: Hashable {
    let id: String
    let testament: Testament
    let deuterocanonical: Bool
    let chapters: Int
}

/**
 * One stop on the path: one chapter of one book, its id ("GEN.1") the chapter-quiz key without "chapter:"; or, after
 * every nine chapters, a milestone ("MS.0.1": world 0, first milestone) with questions on the chapters it `covers`.
 * `step` counts the chapters before this stop in its world and sets how hard the level is (see `Difficulty`).
 */
struct Level: Hashable, Identifiable {
    let id: String
    let book: String
    let chapter: Int
    let world: Int
    let indexInWorld: Int
    let step: Int
    let covers: [String]

    init(id: String, book: String, chapter: Int, world: Int, indexInWorld: Int, step: Int? = nil, covers: [String] = []) {
        self.id = id
        self.book = book
        self.chapter = chapter
        self.world = world
        self.indexInWorld = indexInWorld
        self.step = step ?? indexInWorld
        self.covers = covers
    }

    var milestone: Bool { !covers.isEmpty }
}

/** A world; `gate` names the gate into it ("Gate to the Exodus"), empty for the first world. */
struct World: Hashable, Identifiable {
    let index: Int
    let title: L10n
    let subtitle: L10n
    let levels: [Level]
    var gate = L10n()

    var id: Int { index }
}

/**
 * The Bible Journey: salvation history in eight worlds, one level per chapter. Only books of the reader's canon
 * (and with text in the shown language) appear, so 3 Maccabees or Psalm 151 show only where the Church reads them.
 * A book not named in any world goes with the Old Testament's deuterocanonical books (world 6) or the apostles (8).
 * (GamePath.kt)
 */
enum GamePath {
    private struct Def {
        let title: L10n
        let subtitle: L10n
        let books: [String]
        var gate = L10n()
    }

    private static let defs: [Def] = [
        Def(title: L10n(en: "Creation & the patriarchs", nl: "Schepping & aartsvaders"), subtitle: L10n(en: "Genesis", nl: "Genesis"),
            books: ["GEN"]),
        Def(title: L10n(en: "Exodus & the desert", nl: "Uittocht & woestijn"),
            subtitle: L10n(en: "Exodus to Deuteronomy", nl: "Exodus tot Deuteronomium"),
            books: ["EXO", "LEV", "NUM", "DEU"],
            gate: L10n(en: "Gate to the Exodus", nl: "Poort naar de Uittocht")),
        Def(title: L10n(en: "The land & the judges", nl: "Het land & de richters"),
            subtitle: L10n(en: "Joshua, Judges, Ruth", nl: "Jozua, Richteren, Ruth"),
            books: ["JOS", "JDG", "RUT"],
            gate: L10n(en: "Gate to the promised land", nl: "Poort naar het beloofde land")),
        Def(title: L10n(en: "Kings & psalms", nl: "Koningen & psalmen"),
            subtitle: L10n(en: "From Samuel to Solomon's wisdom", nl: "Van Samuël tot Salomo's wijsheid"),
            books: ["1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "PSA", "PS2", "JOB", "PRO", "ECC", "SNG"],
            gate: L10n(en: "Gate to the kings", nl: "Poort naar de koningen")),
        Def(title: L10n(en: "Prophets & exile", nl: "Profeten & ballingschap"),
            subtitle: L10n(en: "Isaiah to Zephaniah, Tobit, Judith, Esther", nl: "Jesaja tot Sefanja, Tobit, Judit, Ester"),
            books: ["ISA", "JER", "LAM", "BAR", "EZK", "DAN", "S3Y", "SUS", "BEL", "HOS", "JOL", "AMO", "OBA", "JON", "MIC", "NAM",
                    "HAB", "ZEP", "TOB", "JDT", "EST", "ESG"],
            gate: L10n(en: "Gate to the prophets", nl: "Poort naar de profeten")),
        Def(title: L10n(en: "Return & the Maccabees", nl: "Terugkeer & Makkabeeën"),
            subtitle: L10n(en: "Ezra, Nehemiah, the Maccabees, Wisdom", nl: "Ezra, Nehemia, de Makkabeeën, Wijsheid"),
            books: ["EZR", "NEH", "1ES", "HAG", "ZEC", "MAL", "1MA", "2MA", "3MA", "4MA", "WIS", "SIR", "MAN"],
            gate: L10n(en: "Gate to the return", nl: "Poort naar de terugkeer")),
        Def(title: L10n(en: "The life of Jesus", nl: "Het leven van Jezus"),
            subtitle: L10n(en: "The four Gospels", nl: "De vier evangeliën"),
            books: ["MAT", "MRK", "LUK", "JHN"],
            gate: L10n(en: "Gate to the life of Jesus", nl: "Poort naar het leven van Jezus")),
        Def(title: L10n(en: "The early Church", nl: "De vroege Kerk"),
            subtitle: L10n(en: "Acts, the letters, Revelation", nl: "Handelingen, de brieven, Openbaring"),
            books: ["ACT", "ROM", "1CO", "2CO", "GAL", "EPH", "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
                    "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV"],
            gate: L10n(en: "Gate to the early Church", nl: "Poort naar de vroege Kerk")),
    ]

    static var worldCount: Int { defs.count }

    /** Every book id named in a world, for tests. */
    static var namedBooks: Set<String> { Set(defs.flatMap(\.books)) }

    static func worlds(_ canon: [PathBook]) -> [World] {
        var byId: [String: PathBook] = [:]
        for b in canon where b.chapters > 0 && byId[b.id] == nil { byId[b.id] = b }
        let named = namedBooks
        let extraOt = canon.filter { !named.contains($0.id) && $0.testament == .OT }.map(\.id)
        let extraNt = canon.filter { !named.contains($0.id) && $0.testament != .OT }.map(\.id)
        return defs.enumerated().map { w, def in
            let extra: [String] = w == 5 ? extraOt : w == defs.count - 1 ? extraNt : []
            var levels: [Level] = []
            var since: [String] = []
            var step = 0
            for b in (def.books + extra).compactMap({ byId[$0] }) {
                for ch in 1...b.chapters {
                    levels.append(Level(id: "\(b.id).\(ch)", book: b.id, chapter: ch, world: w, indexInWorld: levels.count, step: step))
                    step += 1
                    since.append("\(b.id).\(ch)")
                    // Every tenth stop is a milestone on the nine chapters before it.
                    if since.count == Milestones.every - 1 {
                        levels.append(Level(id: Milestones.id(w, levels.count / Milestones.every + 1), book: "", chapter: 0, world: w,
                                            indexInWorld: levels.count, step: step, covers: since))
                        since.removeAll()
                    }
                }
            }
            return World(index: w, title: def.title, subtitle: def.subtitle, levels: levels, gate: def.gate)
        }
    }

    /**
     * A world is open when it is the first, when the world before it is open and finished (its gate is open), or when
     * the reader already has stars in it (progress from before the gates stays valid).
     */
    static func worldOpen(_ worlds: [World], _ index: Int, _ stars: [String: Int]) -> Bool {
        if index <= 0 { return true }
        guard index < worlds.count else { return false }
        if worlds[index].levels.contains(where: { (stars[$0.id] ?? 0) > 0 }) { return true }
        return current(worlds[index - 1], stars) == nil && worldOpen(worlds, index - 1, stars)
    }

    /**
     * The journey is walked in order: at the start only Genesis 1 is open. A stop opens once the one before it has a
     * star, and the first stop of a world once that world's gate is open. Finished stops stay open for replay.
     */
    static func unlocked(_ worlds: [World], _ level: Level, _ stars: [String: Int]) -> Bool {
        if (stars[level.id] ?? 0) > 0 { return true }
        guard worlds.indices.contains(level.world) else { return false }
        let world = worlds[level.world]
        if !worldOpen(worlds, level.world, stars) { return false }
        return level.indexInWorld == 0 || (stars[world.levels[level.indexInWorld - 1].id] ?? 0) > 0
    }

    /**
     * The worlds shown as tabs: only those the reader has opened (and the one on screen), so a locked world is never
     * offered; the next appears when its World Gate opens (JourneyScreen.kt).
     */
    static func openWorlds(_ worlds: [World], _ stars: [String: Int], shown: Int) -> [Int] {
        worlds.indices.filter { worldOpen(worlds, $0, stars) || $0 == shown }
    }

    /** The stop with this id, or nil when it is not on the reader's path. */
    static func find(_ worlds: [World], _ levelId: String) -> Level? {
        for w in worlds { if let l = w.levels.first(where: { $0.id == levelId }) { return l } }
        return nil
    }

    /** Whether the level `levelId` may be played now; a chapter that is not on the path is not held back. */
    static func isOpen(_ worlds: [World], _ levelId: String, _ stars: [String: Int]) -> Bool {
        guard let level = find(worlds, levelId) else { return true }
        return unlocked(worlds, level, stars)
    }

    /** The reader's own stop: the level to play in the world shown first. */
    static func currentStop(_ worlds: [World], _ stars: [String: Int]) -> Level? {
        let i = startWorld(worlds, stars)
        return worlds.indices.contains(i) ? current(worlds[i], stars) : nil
    }

    /** Stops kept in view behind the level to play, and how many more each "show earlier stops" reveals. */
    static let keepBehind = 10
    static let page = 30

    /**
     * The first stop shown of a world, so a long world that is mostly walked stays short: the `keepBehind` stops
     * before the level to play (or before the end of a finished world), and `page` more for each time the reader
     * asks to see earlier stops (`pages`).
     */
    static func firstShown(_ world: World, _ stars: [String: Int], _ pages: Int) -> Int {
        let anchor = current(world, stars)?.indexInWorld ?? (world.levels.count - 1)
        return max(anchor - keepBehind - pages * page, 0)
    }

    /** The level to play next in `world`: the first without stars, or nil when the world is finished. */
    static func current(_ world: World, _ stars: [String: Int]) -> Level? {
        world.levels.first { (stars[$0.id] ?? 0) == 0 }
    }

    /** How many stops past the current one are shown, fading into the mist. */
    static let ahead = 8

    /**
     * The stops shown on the path: those already reached, the level to play, and the next `ahead` stops, which fade
     * into mist. The rest stays hidden, so the reader never faces a count like "level 4 of 1,354".
     */
    static func visible(_ world: World, _ stars: [String: Int], ahead: Int = GamePath.ahead) -> [Level] {
        guard let at = current(world, stars)?.indexInWorld else { return world.levels }
        return Array(world.levels.prefix(at + 1 + ahead))
    }

    /** The world to show first: the one with the most recently reachable unfinished level, else the first. */
    static func startWorld(_ worlds: [World], _ stars: [String: Int]) -> Int {
        let open = worlds.filter { worldOpen(worlds, $0.index, stars) && current($0, stars) != nil }
        let touched = open.filter { w in w.levels.contains { (stars[$0.id] ?? 0) > 0 } }
        return (touched.last ?? open.first ?? worlds.last)?.index ?? 0
    }
}

/** Every tenth stop of a world is a milestone: a longer, mixed quiz on the nine chapters before it, with a reward. */
enum Milestones {
    static let every = 10
    /** Mixed questions in a milestone (one from each chapter, plus three on the stretch as a whole). */
    static let questions = 12
    /** Talents on top of the usual ones, the first time a milestone is passed. */
    static let bonusTalents = 50

    static func id(_ world: Int, _ n: Int) -> String { "MS.\(world).\(n)" }
    static func isMilestone(_ levelId: String) -> Bool { levelId.hasPrefix("MS.") }
}

/**
 * The journey grows harder along each world: the first chapters ask choice and true-or-false questions, then come a
 * missing word and verse parts to put in order, and from the sixteenth chapter on harder missing words, events to put
 * in order, pairs to match and links with the rest of Scripture. Every world starts gently again, as a reader may
 * begin with the Gospels.
 */
enum Difficulty {
    static let mediumFrom = 5
    static let hardFrom = 15

    static func tier(_ step: Int) -> Int {
        if step < mediumFrom { return 1 }
        if step < hardFrom { return 2 }
        return 3
    }

    /** The kinds of question a level of `tier` asks, in the order they come. */
    static func kinds(_ tier: Int) -> [QuestionKind] {
        switch tier {
        case 1: [.choice, .choice, .trueFalse, .choice, .fillIn, .trueFalse, .choice]
        case 2: [.choice, .choice, .trueFalse, .fillIn, .choice, .order, .choice]
        default: [.choice, .trueFalse, .fillIn, .choice, .order, .pairs, .link]
        }
    }
}

/**
 * The landscapes of the journey, one per Bible place, each with its own fixed colours (see JourneyArt): they follow
 * the chapters, not the worlds, so Genesis walks from Eden through the flood to Abraham's tents and Egypt.
 */
enum Zone: Int, CaseIterable, Hashable {
    case eden, flood, babel, egypt, land, exile, galilee, church
}

enum Zones {
    /** The zone of a chapter: Genesis 1–5 Eden, 6–10 the flood, 11–36 Babel and Abraham, 37–50 Joseph in Egypt. */
    static func of(_ book: String, _ chapter: Int, _ world: Int) -> Zone {
        if book == "GEN" {
            if chapter <= 5 { return .eden }
            if chapter <= 10 { return .flood }
            if chapter <= 36 { return .babel }
            return .egypt
        }
        switch world {
        case 0: return .eden
        case 1: return .egypt
        case 2, 3: return .land
        case 4, 5: return .exile
        case 6: return .galilee
        default: return .church
        }
    }

    /** A milestone stands in the landscape of the last chapter it covers. */
    static func of(_ level: Level) -> Zone {
        if let id = level.covers.last {
            let parts = id.split(separator: ".")
            let chapter = parts.count > 1 ? Int(parts[1]) ?? 1 : 1
            return of(String(parts.first ?? ""), chapter, level.world)
        }
        return of(level.book, level.chapter, level.world)
    }
}
