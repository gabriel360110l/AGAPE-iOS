import Foundation

/** A verse a scene rests on, such as Genesis 1:31. */
struct SceneVerse: Codable, Hashable {
    let book: String
    let chapter: Int
    let verse: Int
}

/**
 * One story of the Bible Journey as a small picture: the chapters `from` to `to` of `book` ("the ark", Genesis 6 and
 * 7), drawn from the landscape of its `zone`, its landmarks (`props`, names of the journey's drawn props as Android
 * writes them, such as "BLOSSOM_TREE") and its people (`figures`, fixed figure ids such as "gen.noah"). `verse` is the
 * verse the scene shows, `alt` says in words what the picture shows, for screen readers. (Scenes.kt)
 */
struct JourneyScene: Decodable, Hashable {
    let id: String
    let book: String
    let from: Int
    let to: Int
    let zone: Zone
    let props: [String]
    let figures: [String]
    let verse: SceneVerse
    let title: L10n
    let alt: L10n

    private enum CodingKeys: String, CodingKey { case id, book, from, to, zone, props, figures, verse, title, alt }

    init(id: String, book: String, from: Int, to: Int, zone: Zone, props: [String] = [], figures: [String] = [],
         verse: SceneVerse, title: L10n, alt: L10n) {
        self.id = id; self.book = book; self.from = from; self.to = to; self.zone = zone
        self.props = props; self.figures = figures; self.verse = verse; self.title = title; self.alt = alt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        book = try c.decode(String.self, forKey: .book)
        from = try c.decode(Int.self, forKey: .from)
        to = try c.decode(Int.self, forKey: .to)
        let zoneName = try c.decode(String.self, forKey: .zone)
        guard let z = Zone.named(zoneName) else {
            throw DecodingError.dataCorruptedError(forKey: .zone, in: c, debugDescription: "Unknown zone \(zoneName)")
        }
        zone = z
        props = try c.decodeIfPresent([String].self, forKey: .props) ?? []
        figures = try c.decodeIfPresent([String].self, forKey: .figures) ?? []
        verse = try c.decode(SceneVerse.self, forKey: .verse)
        title = try c.decode(L10n.self, forKey: .title)
        alt = try c.decode(L10n.self, forKey: .alt)
    }

    func covers(_ book: String, _ chapter: Int) -> Bool { book == self.book && (from...to).contains(chapter) }

    /** The level ids of the chapters this scene tells, such as "GEN.6" and "GEN.7". */
    var levelIds: [String] { (from...max(from, to)).map { "\(book).\($0)" } }
}

/** The scenes file (Content/content/scenes.json, copied from Android's assets). */
struct SceneBook: Decodable, Hashable {
    var version = 1
    var scenes: [JourneyScene] = []

    private enum CodingKeys: String, CodingKey { case version, scenes }

    init(version: Int = 1, scenes: [JourneyScene] = []) {
        self.version = version
        self.scenes = scenes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        scenes = try c.decodeIfPresent([JourneyScene].self, forKey: .scenes) ?? []
    }
}

/**
 * How a scene looks on the path. A story not yet played is a sepia drawing; it takes on colour once one of its
 * chapters has stars, and turns gold when every chapter of it has three stars.
 */
enum SceneTone {
    case sepia, colour, gold
}

enum Scenes {
    /** Where the file lies in the app bundle (the Content folder keeps Android's layout). */
    static let resource = "content/scenes.json"

    static func parse(_ data: Data) throws -> SceneBook { try JSONDecoder().decode(SceneBook.self, from: data) }

    /** The bundled scenes; an empty book when the file is missing or broken, so the path simply has no pictures. */
    static func loadBundled() -> SceneBook {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("Content").appendingPathComponent(resource),
              let data = try? Data(contentsOf: url) else { return SceneBook() }
        return (try? parse(data)) ?? SceneBook()
    }

    /** The scene that tells chapter `chapter` of `bookId`, if there is one. */
    static func of(_ book: SceneBook, _ bookId: String, _ chapter: Int) -> JourneyScene? {
        book.scenes.first { $0.covers(bookId, chapter) }
    }

    /** The scene that begins at this chapter, so it is shown once on the path, at its first stop. */
    static func startingAt(_ book: SceneBook, _ bookId: String, _ chapter: Int) -> JourneyScene? {
        book.scenes.first { $0.book == bookId && $0.from == chapter }
    }

    /** The scene's colour from the reader's `stars` on its chapters (see `SceneTone`). */
    static func tone(_ scene: JourneyScene, _ stars: [String: Int]) -> SceneTone {
        let got = scene.levelIds.map { stars[$0] ?? 0 }
        if !got.isEmpty && got.allSatisfy({ $0 >= 3 }) { return .gold }
        if got.contains(where: { $0 > 0 }) { return .colour }
        return .sepia
    }
}

extension Zone {
    /** The zone by its Android name ("EDEN", "FLOOD"), as the content files write it. */
    static func named(_ name: String) -> Zone? {
        switch name.uppercased() {
        case "EDEN": .eden
        case "FLOOD": .flood
        case "BABEL": .babel
        case "EGYPT": .egypt
        case "LAND": .land
        case "EXILE": .exile
        case "GALILEE": .galilee
        case "CHURCH": .church
        default: nil
        }
    }
}
