import Foundation

/** A value made once, by whichever thread asks for it first; the others wait for it. */
final class Once<Value> {
    private let lock = NSRecursiveLock()
    private var made: Value?
    private let make: () -> Value

    init(_ make: @escaping () -> Value) { self.make = make }

    var value: Value {
        lock.lock(); defer { lock.unlock() }
        if let made { return made }
        let value = make()
        made = value
        return value
    }
}

/**
 * Bundled, offline content from `Content/content`. Every file is parsed once, by whichever thread needs it first, and
 * kept in memory, so the app can read it in the background before a page asks for it (`readTheRest`).
 */
final class ContentRepository {
    private let decoder = JSONDecoder()
    private let lock = NSLock()

    private var kept: [String: Any] = [:]

    /** What `make` works out, done once per `key` and kept (the days of a reading plan). */
    func keep<Value>(_ key: String, _ make: () -> Value) -> Value {
        lock.lock()
        let found = kept[key] as? Value
        lock.unlock()
        if let found { return found }
        let value = make()
        lock.lock(); defer { lock.unlock() }
        kept[key] = value
        return value
    }

    private static func load<T: Decodable>(_ name: String, as type: T.Type = T.self) -> T? {
        guard let data = ContentFiles.data("content/\(name)") else {
            assertionFailure("Missing content file \(name)")
            return nil
        }
        do { return try JSONDecoder().decode(T.self, from: data) } catch {
            assertionFailure("Could not read \(name): \(error)")
            return nil
        }
    }

    /**
     * Everything the pages other than Home read, off the main thread shortly after the start: the Church pages, the
     * councils and their texts, the saints, the prayers and the verse notes. No page then parses a file when it opens
     * (ContentRepository.warmUp on Android).
     */
    func readTheRest() async {
        await Task.detached(priority: .utility) { [self] in
            _ = (books.count, church.fathers.count, allCouncils.count, councilTextFile.value.count, sectionSaints.count)
            _ = (saintsUnified.commemorations.count, verseOfDayFile.value != nil, prayers.count, verseNoteTable.value.count)
            _ = (struggles.count, plans.count, quizPassMark, icons.count)
        }.value
    }

    private let bookFile = Once { () -> (all: [Book], byId: [String: Book]) in
        let all = (ContentRepository.load("books.json", as: [Book].self) ?? []).sorted { $0.order < $1.order }
        return (all, Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }))
    }
    var books: [Book] { bookFile.value.all }

    func book(_ id: String) -> Book? { bookFile.value.byId[id] }

    func bookName(_ id: String, _ language: AppLanguage) -> String { book(id)?.name[language] ?? id }

    /** "John 3:16-21", "Genesis 1–3", "Isaiah 52:13–53:12". */
    func passageLabel(_ p: Passage, _ language: AppLanguage) -> String {
        let name = bookName(p.book, language)
        if p.startVerse == nil && p.endChapter == p.chapter { return "\(name) \(p.chapter)" }
        guard let start = p.startVerse else { return "\(name) \(p.chapter)–\(p.endChapter)" }
        if p.endChapter != p.chapter { return "\(name) \(p.chapter):\(start)–\(p.endChapter):\(p.endVerse ?? 0)" }
        if let end = p.endVerse, end != start { return "\(name) \(p.chapter):\(start)–\(end)" }
        return "\(name) \(p.chapter):\(start)"
    }

    /** Books of the tradition's canon that exist in the translation used for the language. */
    func canon(_ tradition: Tradition, _ language: AppLanguage) -> [Book] {
        books.filter { $0.traditions.contains(tradition) && $0.chapterCount(language) > 0 }.map { $0.forTradition(tradition) }
    }

    private var commentaries: [String: [Int: ChapterCommentary]] = [:]

    /** Written commentary for a chapter, or nil where only the provisional guide in the Bible database exists yet. */
    func commentary(_ book: String, _ chapter: Int) -> ChapterCommentary? {
        lock.lock(); defer { lock.unlock() }
        if commentaries[book] == nil {
            let file = ContentFiles.data("content/commentary/\(book).json").flatMap { try? decoder.decode(BookCommentary.self, from: $0) }
            commentaries[book] = Dictionary((file?.chapters ?? []).map { ($0.chapter, $0) }, uniquingKeysWith: { a, _ in a })
        }
        return commentaries[book]?[chapter]
    }

    private let filterFile = Once { ContentRepository.load("tradition_filters.json", as: TraditionFilters.self) ?? TraditionFilters() }

    /** What each Church sees of the shared commentary and Fathers (see TraditionView). */
    var traditionFilters: TraditionFilters { filterFile.value }

    /**
     * The chapter's commentary as `tradition` sees it: sentences resting on councils or writers that Church does not
     * receive are left out (never rewritten). Nil when the chapter has no commentary.
     */
    func commentary(_ book: String, _ chapter: Int, _ tradition: Tradition) -> ChapterCommentary? {
        guard let c = commentary(book, chapter) else { return nil }
        return TraditionView.apply(traditionFilters, "\(book).\(chapter)", c, tradition)
    }

    /** Per-verse notes: "all" for every Church, then the tradition's own (`verse_notes.json`, keys "BOOK.CHAPTER.VERSE"). */
    private let verseNoteTable = Once { () -> [String: Any] in
        guard let data = ContentFiles.data("content/verse_notes.json"),
              let table = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return table
    }

    func verseNotes(_ key: String, _ tradition: Tradition, _ language: AppLanguage) -> [String] {
        guard let entry = verseNoteTable.value[key] as? [String: Any] else { return [] }
        return ["all", tradition.rawValue].compactMap { k in
            guard let text = (entry[k] as? [String: Any])?[language.tag] as? String, !text.isEmpty else { return nil }
            return text
        }
    }

    // MARK: Prayer

    /**
     * The prayer books read so far, one per Church. Only the chosen Church's book is read (each is several hundred
     * kB), off the main thread at start; a book read once stays, so switching back is instant.
     */
    private var prayerBooks: [Tradition: PrayerBook] = [:]
    private let prayerLock = NSLock()
    private let prayerFile = Once { ContentRepository.load("prayers_extra.json", as: [Prayer].self) ?? [] }
    private var prayers: [Prayer] { prayerFile.value }

    static func prayerBookFile(_ tradition: Tradition) -> String {
        switch tradition {
        case .easternOrthodox: "prayers_eo.json"
        case .orientalOrthodox: "prayers_oo.json"
        case .catholic: "prayers_ca.json"
        }
    }

    /** The Church's prayer book; read now if it was not read yet (preloadPrayerBook avoids that on the main thread). */
    func prayerBook(_ tradition: Tradition) -> PrayerBook? {
        if let book = loadedPrayerBook(tradition) { return book }
        guard let book = Self.load(Self.prayerBookFile(tradition), as: PrayerBook.self) else { return nil }
        prayerLock.lock(); defer { prayerLock.unlock() }
        if let other = prayerBooks[tradition] { return other }
        prayerBooks[tradition] = book
        return book
    }

    /** The Church's prayer book only when it is already in memory; never reads a file. */
    func loadedPrayerBook(_ tradition: Tradition) -> PrayerBook? {
        prayerLock.lock(); defer { prayerLock.unlock() }
        return prayerBooks[tradition]
    }

    /** Reads the Church's prayer book in the background, so nothing on the main thread waits for it. */
    func preloadPrayerBook(_ tradition: Tradition) async {
        guard loadedPrayerBook(tradition) == nil else { return }
        await Task.detached(priority: .userInitiated) { [self] in _ = prayerBook(tradition) }.value
    }

    /** The prayer books in memory, for tests. */
    var loadedPrayerBookTraditions: Set<Tradition> {
        prayerLock.lock(); defer { prayerLock.unlock() }
        return Set(prayerBooks.keys)
    }

    /** An hour or an extra service of the tradition's prayer book. */
    func prayerEntry(_ tradition: Tradition, _ id: String) -> PrayerHour? {
        guard let book = prayerBook(tradition) else { return nil }
        return book.hours.first { $0.id == id } ?? book.extras?.first { $0.id == id }
    }

    /** Only the Agpeya has short hours so far. */
    private let agpeyaShort = Once { ContentRepository.load("short_hours/oo_short.json", as: ShortHoursFile.self) }

    /** The short version of an hour, where the tradition has one. */
    func shortHour(_ tradition: Tradition, _ hourId: String) -> ShortHourRule? {
        tradition == .orientalOrthodox ? agpeyaShort.value?.hours[hourId] : nil
    }

    func prayer(_ id: String) -> Prayer? { prayers.first { $0.id == id } }

    func listedPrayers(_ tradition: Tradition) -> [Prayer] {
        prayers.filter { ($0.listed ?? true) && $0.traditions.contains(tradition) }
    }

    // MARK: Plans, quizzes and councils

    private let planFile = Once { ContentRepository.load("plans.json", as: [PlanDefinition].self) ?? [] }
    var plans: [PlanDefinition] { planFile.value }
    /** The pass mark and the quizzes that belong to no single book (plans); chapter quizzes are per book. */
    private let quizIndex = Once { ContentRepository.load("quizzes/index.json", as: QuizFile.self) ?? QuizFile(passMark: 0.7, quizzes: [:]) }
    private var bookQuizzes: [String: [String: [QuizQuestion]]] = [:]
    private let councilFile = Once { ContentRepository.load("councils.json", as: [Council].self) ?? [] }
    private var allCouncils: [Council] { councilFile.value }

    func plan(_ id: String) -> PlanDefinition? { plans.first { $0.id == id } }

    var quizPassMark: Double { quizIndex.value.passMark }

    /** Written questions for a key (`chapter:MAT.1`, `plan:<id>:<day>`, `council:<id>`), when they exist. */
    func quiz(_ key: String) -> [QuizQuestion]? {
        if key.hasPrefix("chapter:") {
            // quizzes/BOOK.json, read once per book (ContentRepository.kt).
            let book = String(key.dropFirst("chapter:".count).prefix { $0 != "." })
            lock.lock(); defer { lock.unlock() }
            if bookQuizzes[book] == nil {
                bookQuizzes[book] = ContentFiles.data("content/quizzes/\(book).json")
                    .flatMap { try? decoder.decode([String: [QuizQuestion]].self, from: $0) } ?? [:]
            }
            return bookQuizzes[book]?[key]
        }
        if let written = quizIndex.value.quizzes[key] { return written }
        guard key.hasPrefix("council:") else { return nil }
        let id = String(key.dropFirst("council:".count))
        return council(id)?.quiz.flatMap { $0.isEmpty ? nil : $0 }
    }

    /** Each tradition follows the councils it receives: 3 (Oriental Orthodox), 7 (Eastern Orthodox), 21 (Catholic). */
    func councils(_ tradition: Tradition) -> [Council] { ecumenical.filter { $0.recognizedBy.contains(tradition) } }

    /** The councils counted as ecumenical (or general, for Catholics), in their traditional numbering. */
    private var ecumenical: [Council] { allCouncils.filter { !($0.local ?? false) }.sorted { $0.number < $1.number } }

    /** Local councils and synods, received by one or more Churches but not ecumenical; in date order. */
    var localCouncils: [Council] {
        allCouncils.filter { $0.local ?? false }
            .sorted { (Int($0.year.prefix { $0.isNumber }) ?? 0) < (Int($1.year.prefix { $0.isNumber }) ?? 0) }
    }

    func council(_ id: String) -> Council? { allCouncils.first { $0.id == id } }

    /** All 21 councils in order, for the timeline; the ones a Church does not receive are shown there for context. */
    var everyCouncil: [Council] { ecumenical }

    /** Every council, ecumenical and local, for search. */
    var allCouncilsAndSynods: [Council] { allCouncils }

    private let councilTextFile = Once { ContentRepository.load("council_texts.json", as: [String: CouncilTexts].self) ?? [:] }
    func councilTexts(_ id: String) -> CouncilTexts { councilTextFile.value[id] ?? CouncilTexts() }

    // MARK: The Church: articles, Fathers, leaders

    private let churchFile = Once {
        ContentRepository.load("church.json", as: ChurchFile.self) ?? ChurchFile(articles: [], fathers: [], leaders: [])
    }
    private var church: ChurchFile { churchFile.value }

    func articles(_ tradition: Tradition, _ section: ChurchSection) -> [ChurchArticle] {
        church.articles.filter { $0.section == section && $0.traditions.contains(tradition) }
    }
    func article(_ id: String) -> ChurchArticle? { church.articles.first { $0.id == id } }
    /** The articles under the Calendar for this tradition (how to pray, fasting, the church year…), in their set order. */
    func calendarArticles(_ tradition: Tradition) -> [ChurchArticle] {
        church.articles.filter { $0.calendar != nil && $0.traditions.contains(tradition) }.sorted { ($0.calendar ?? 0) < ($1.calendar ?? 0) }
    }
    func fathers(_ tradition: Tradition) -> [ChurchFather] { church.fathers.filter { $0.traditions.contains(tradition) } }
    func father(_ id: String) -> ChurchFather? { church.fathers.first { $0.id == id } }
    func leaders(_ tradition: Tradition) -> [ChurchLeader] { (church.leaders ?? []).filter { $0.tradition == tradition } }

    /**
     * The Father whose life a council's key figure names ("Gregory of Nyssa", "Athanasius (then a deacon)", "Pope Leo I"),
     * or nil when that person has no page.
     */
    func father(named figure: String) -> ChurchFather? {
        let name = (figure.components(separatedBy: " (").first ?? figure).trimmingCharacters(in: .whitespaces)
        if let id = Self.fatherAliases[name] { return father(id) }
        return church.fathers.first { name == $0.name.en || name == $0.name.nl || name == $0.dbName }
    }

    /** The key figures of a council who have a Father page, each once, in their order. */
    func fathers(of council: Council) -> [ChurchFather] {
        var seen = Set<String>()
        return (council.keyFigures ?? []).compactMap { father(named: $0) }.filter { seen.insert($0.id).inserted }
    }

    private static let fatherAliases = ["Athanasius": "athanasius", "Pope Leo I": "leo"]

    // MARK: What are you struggling with? (struggles.json)

    private let struggleFile = Once { ContentRepository.load("struggles.json", as: [Struggle].self) ?? [] }

    /** The seven capital sins, then the other struggles, in the order they are listed. */
    var struggles: [Struggle] { struggleFile.value }
    func struggle(_ id: String) -> Struggle? { struggles.first { $0.id == id } }

    // MARK: The Saints section (saints.json)

    private let saintsFile = Once { ContentRepository.load("saints.json", as: SaintsFile.self) ?? SaintsFile(saints: []) }

    /** All saints of the Saints section, in the generated order (by group). */
    var sectionSaints: [SectionSaint] { saintsFile.value.saints }
    func sectionSaints(_ tradition: Tradition) -> [SectionSaint] { sectionSaints.filter { $0.traditions.contains(tradition) } }
    func sectionSaint(_ id: String) -> SectionSaint? { sectionSaints.first { $0.id == id } }

    // MARK: Verse of the day

    private let verseOfDayFile = Once { ContentRepository.load("verse_of_day.json", as: VerseOfDayFile.self) }

    /** A stable verse for the day, mixing shared and tradition-specific verses. */
    func verseOfDay(_ tradition: Tradition, _ date: Date) -> String? {
        guard let file = verseOfDayFile.value else { return nil }
        let own: [String] = switch tradition {
        case .easternOrthodox: file.easternOrthodox
        case .orientalOrthodox: file.orientalOrthodox
        case .catholic: file.catholic
        }
        let pool = file.common + own
        guard !pool.isEmpty else { return nil }
        return pool[floorMod(Streaks.dayNumber(date), pool.count)]
    }

    // MARK: Icons and saints

    /** Each icon with the names it stands for. */
    private let iconPatterns = Once { () -> [(IconEntry, [NSRegularExpression])] in
        (ContentRepository.load("icons.json", as: [IconEntry].self) ?? []).map { icon in
            (icon, icon.match.compactMap { try? NSRegularExpression(pattern: $0, options: .caseInsensitive) })
        }
    }
    var icons: [IconEntry] { iconPatterns.value.map { $0.0 } }

    /**
     * The icon for a day's commemorations, given their English names in order: the first name with an icon of its own
     * wins; the general icons of Christ and the Mother of God are tried only after that.
     */
    func iconFor(_ names: [String], _ tradition: Tradition) -> IconEntry? {
        let iconPatterns = self.iconPatterns.value
        func match(fallback: Bool) -> IconEntry? {
            for name in names {
                let range = NSRange(name.startIndex..., in: name)
                if let hit = iconPatterns.first(where: { icon, patterns in
                    (icon.fallback ?? false) == fallback && IconChoice.allowed(icon.key, tradition) && patterns.contains { $0.firstMatch(in: name, range: range) != nil }
                }) { return hit.0 }
            }
            return nil
        }
        return match(fallback: false) ?? match(fallback: true)
    }

    /** All commemorations of the three traditions in one schema, for Home, the calendar and the saint screens. */
    var saintsUnified: UnifiedSaints { unifiedFile.value }
    private let unifiedFile = Once {
        ContentRepository.load("saints_unified.json", as: UnifiedSaints.self) ?? UnifiedSaints(icons: [], commemorations: [], datedReadings: nil)
    }

    // MARK: Backgrounds

    private let backgroundFile = Once {
        ContentFiles.data("backgrounds/backgrounds.json").flatMap { try? JSONDecoder().decode([BackgroundEntry].self, from: $0) } ?? []
    }
    var backgrounds: [BackgroundEntry] { backgroundFile.value }

    /** The pictures for Home and for verse pictures; all of them if none is marked (an old manifest). */
    var homeBackgrounds: [BackgroundEntry] {
        let home = backgrounds.filter { $0.home ?? true }
        return home.isEmpty ? backgrounds : home
    }

    /** One background per day, the same all day, cycling through the Home pictures (Backgrounds.forDate). */
    func background(for date: Date, tradition: Tradition) -> BackgroundEntry? {
        let pool = homeBackgrounds
        return pool.isEmpty ? nil : pool[floorMod(Streaks.dayNumber(date), pool.count)]
    }
}

func floorMod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
