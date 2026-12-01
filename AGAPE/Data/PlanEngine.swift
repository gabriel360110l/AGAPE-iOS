import Foundation

/** A book of the user's canon, as far as plan generation needs it. */
struct CanonBook: Hashable {
    let id: String
    let testament: Testament
    let chapters: Int
}

struct PlanDay: Hashable, Identifiable {
    let number: Int
    var title: L10n? = nil
    let readings: [Passage]
    /** Set on council-plan days. */
    var councilId: String? = nil

    var id: Int { number }
}

/** Turns plan definitions into concrete days for one tradition's canon. Pure, as on Android (PlanEngine.kt). */
enum PlanEngine {
    static func days(_ plan: PlanDefinition, canon: [CanonBook], councils: [Council]) -> [PlanDay] {
        let g = plan.generator
        let books = g.books ?? []
        switch g.type {
        case .FIXED:
            return (g.fixedDays ?? []).enumerated().map { i, d in
                PlanDay(number: i + 1, title: d.title, readings: d.readings.compactMap { Passage.parse($0) }.filter { inCanon($0, canon) })
            }
        case .COUNCILS:
            return councils.enumerated().map { i, c in
                PlanDay(number: i + 1, title: c.name, readings: c.passages.compactMap { Passage.parse($0) }, councilId: c.id)
            }
        case .BOOKS:
            return spread(books.compactMap { id in canon.first { $0.id == id } }, g.days ?? 1)
        case .TESTAMENT:
            return spread(canon.filter { $0.testament == g.testament }, g.days ?? 1)
        case .CANON:
            return spread(canon, g.days ?? 1)
        case .ORDERED:
            let byId = Dictionary(canon.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let ordered = books.compactMap { byId[$0] }
            // Books of the canon the ordering list does not mention still belong in a whole-Bible plan.
            let listed = Set(books)
            return spread(ordered + canon.filter { !listed.contains($0.id) }, g.days ?? 1)
        case .TRACKS:
            return tracks(g, canon)
        }
    }

    /**
     * Whether `canon` holds `passage`: a fixed day may name a book only some Churches count (Psalm 151 is read by the
     * Eastern and Oriental Orthodox, not by Catholics), and such a reading is left out where the canon lacks it.
     * An empty canon (as in tests that do not care) keeps everything.
     */
    static func inCanon(_ passage: Passage, _ canon: [CanonBook]) -> Bool {
        if canon.isEmpty { return true }
        guard let book = canon.first(where: { $0.id == passage.book }) else { return false }
        return passage.endChapter <= book.chapters
    }

    /** Splits the chapters of `books` over `dayCount` days as evenly as possible, merging adjacent chapters. */
    static func spread(_ books: [CanonBook], _ dayCount: Int) -> [PlanDay] {
        let chapters = books.flatMap { b in (0..<max(b.chapters, 0)).map { (b.id, $0 + 1) } }
        guard !chapters.isEmpty else { return [] }
        let days = min(max(dayCount, 1), chapters.count)
        return (0..<days).map { d in
            let from = d * chapters.count / days
            let to = (d + 1) * chapters.count / days
            return PlanDay(number: d + 1, readings: merge(Array(chapters[from..<to])))
        }
    }

    private static func merge(_ chapters: [(String, Int)]) -> [Passage] {
        var out: [Passage] = []
        for (book, chapter) in chapters {
            if let last = out.last, last.book == book, last.endChapter == chapter - 1 {
                out[out.count - 1].endChapter = chapter
            } else {
                out.append(Passage(book, chapter))
            }
        }
        return out
    }

    /**
     * A whole-Bible plan of parallel tracks: each track's chapters are spread over the same days,
     * always starting on day 1 and finishing on the last day, then joined so a day reads story, prayer and
     * New Testament side by side.
     */
    static func tracks(_ generator: PlanGenerator, _ canon: [CanonBook]) -> [PlanDay] {
        let dayCount = generator.days ?? 0
        guard dayCount > 0 else { return [] }
        let assigned = resolveTracks(generator, canon).map { books in
            assignToDays(books.flatMap { b in (1...max(b.chapters, 0)).map { (b.id, $0) } }, dayCount)
        }
        return (0..<dayCount).map { d in
            PlanDay(number: d + 1, readings: assigned.flatMap { merge($0[d]) })
        }
    }

    /**
     * The books of each track, in reading order. Listed books the canon lacks (Psalm 151 for Catholics, a
     * book the translation does not have) are skipped; leftover canon books of a track's remainder are
     * appended in the Church's order so every chapter is read once.
     */
    static func resolveTracks(_ generator: PlanGenerator, _ canon: [CanonBook]) -> [[CanonBook]] {
        let listed = Set((generator.tracks ?? []).flatMap { $0.books ?? [] })
        return (generator.tracks ?? []).map { track in
            let byId = Dictionary(canon.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let explicit = (track.books ?? []).compactMap { byId[$0] }.filter { $0.chapters > 0 }
            let have = Set(explicit.map(\.id))
            let remainder: [CanonBook]
            switch track.remainder {
            case "OT":
                remainder = canon.filter { $0.testament == .OT && !listed.contains($0.id) && !have.contains($0.id) && $0.chapters > 0 }
            case "NT":
                remainder = canon.filter { $0.testament == .NT && !listed.contains($0.id) && !have.contains($0.id) && $0.chapters > 0 }
            default:
                remainder = []
            }
            return explicit + remainder
        }
    }

    /**
     * Places `chapters` across `dayCount` days as evenly as possible, with the first chapter on day 1 and
     * the last on the last day, so a shorter track (the New Testament over a year) is not bunched at one end.
     */
    static func assignToDays(_ chapters: [(String, Int)], _ dayCount: Int) -> [[(String, Int)]] {
        var slots = Array(repeating: [(String, Int)](), count: max(dayCount, 0))
        let count = chapters.count
        guard count > 0, dayCount > 0 else { return slots }
        if count == 1 {
            slots[0].append(chapters[0])
            return slots
        }
        for i in 0..<count {
            // floor(i * (dayCount - 1) / (count - 1) + 1/2), in integers, so Kotlin and Swift agree.
            let day = (i * (dayCount - 1) * 2 + (count - 1)) / (2 * (count - 1))
            slots[day].append(chapters[i])
        }
        return slots
    }

    /** The quiz that guards a plan day, if any content exists for it. */
    static func quizKey(_ plan: PlanDefinition, _ day: PlanDay, hasQuiz: (String) -> Bool) -> String? {
        var candidates = ["plan:\(plan.id):\(day.number)"]
        if let id = day.councilId { candidates.append("council:\(id)") }
        if day.readings.count == 1, let p = day.readings.first, p.isWholeChapter { candidates.append("chapter:\(p.book).\(p.chapter)") }
        return candidates.first(where: hasQuiz)
    }

    /** In a locked plan a day opens only once every earlier day is complete. */
    static func isUnlocked(_ plan: PlanDefinition, _ dayNumber: Int, completed: Set<Int>) -> Bool {
        !plan.locked || (1..<max(dayNumber, 1)).allSatisfy { completed.contains($0) }
    }

    /** First day that is not complete yet, or nil when the plan is finished. */
    static func nextDay(_ totalDays: Int, completed: Set<Int>) -> Int? {
        totalDays < 1 ? nil : (1...totalDays).first { !completed.contains($0) }
    }

    /** Plans whose days are cut from the canon by chapter count, so their days have no titles of their own. */
    static func isGenerated(_ plan: PlanDefinition) -> Bool {
        switch plan.generator.type {
        case .BOOKS, .TESTAMENT, .CANON, .ORDERED, .TRACKS: true
        case .FIXED, .COUNCILS: false
        }
    }

    /**
     * Parts that some translations print as books of their own (the Greek additions to Esther, the additions to Daniel),
     * though every canon counts them as part of Esther and Daniel.
     */
    static let additions: Set<String> = ["ESG", "S3Y", "SUS", "BEL"]

    /** How many books of the canon `days` read, counting the additions to Esther and Daniel with their book. */
    static func bookCount(_ days: [PlanDay]) -> Int {
        Set(days.flatMap(\.readings).map(\.book).filter { !additions.contains($0) }).count
    }

    /**
     * Where a book begins in a generated plan: day number to the books that first appear on that day, in reading order.
     * The day overview shows these as headings, so a long plan reads as Genesis, Exodus ... rather than bare days.
     */
    static func bookStarts(_ days: [PlanDay], spine: Set<String>? = nil) -> [Int: [String]] {
        var seen = Set<String>()
        var out: [Int: [String]] = [:]
        for day in days.sorted(by: { $0.number < $1.number }) {
            var fresh: [String] = []
            for book in day.readings.map(\.book) {
                if let spine, !spine.contains(book) { continue }
                if seen.insert(book).inserted { fresh.append(book) }
            }
            if !fresh.isEmpty { out[day.number] = fresh }
        }
        return out
    }

    /**
     * The first track of a tracks plan — the story and the prophets — used as the spine for week names and
     * book headings, so the year reads as Genesis, Exodus … rather than a tangle of three books starting at once.
     */
    static func spineBooks(_ plan: PlanDefinition, _ canon: [CanonBook]) -> Set<String>? {
        guard plan.generator.type == .TRACKS else { return nil }
        guard let first = resolveTracks(plan.generator, canon).first else { return nil }
        return Set(first.map(\.id))
    }

    /** The first reading of a section of days, to name the section after the place where it begins. */
    static func firstReading(_ days: [PlanDay], _ range: ClosedRange<Int>) -> Passage? {
        days.first { range.contains($0.number) }?.readings.first
    }

    /** Days per section of the day overview. */
    static let week = 7

    /** The plan's days in sections of `week`, so a year-long plan is not one endless list. */
    static func weeks(_ totalDays: Int) -> [ClosedRange<Int>] {
        guard totalDays > 0 else { return [] }
        return stride(from: 1, through: totalDays, by: week).map { $0...min($0 + week - 1, totalDays) }
    }

    /** Index in `weeks` of the section holding `day`. */
    static func weekOf(_ day: Int) -> Int { (max(day, 1) - 1) / week }

    /**
     * How far the reader is from one day per calendar day since starting: positive is ahead, negative behind.
     * The day of starting counts as day 1, so on that day one completed day is exactly on schedule.
     * Not having read today yet is not falling behind; once the plan's last day has passed, nothing is excused.
     */
    static func pace(startedOn: Date, today: Date, completed: Int, totalDays: Int, calendar: Calendar = .current) -> Int {
        let total = max(totalDays, 1)
        let between = calendar.dateComponents([.day], from: calendar.startOfDay(for: startedOn), to: calendar.startOfDay(for: today)).day ?? 0
        let calendarDay = max(between + 1, 1)
        let expected = min(calendarDay, total)
        let owed = calendarDay <= total ? expected - 1 : expected
        return completed >= expected ? completed - expected : completed - owed
    }
}

extension ContentRepository {
    /** The concrete days of `plan` for this tradition's canon, in the translation of `language`. */
    func planDays(_ plan: PlanDefinition, _ tradition: Tradition, _ language: AppLanguage) -> [PlanDay] {
        PlanEngine.days(plan,
                        canon: canon(tradition, language).map { CanonBook(id: $0.id, testament: $0.testament, chapters: $0.chapterCount(language)) },
                        councils: councils(tradition))
    }

    /** The story-track books of a tracks plan, for week names and book headings; nil for other kinds of plan. */
    func spineBooks(_ plan: PlanDefinition, _ tradition: Tradition, _ language: AppLanguage) -> Set<String>? {
        PlanEngine.spineBooks(plan, canon(tradition, language).map { CanonBook(id: $0.id, testament: $0.testament, chapters: $0.chapterCount(language)) })
    }

    /** The quiz guarding a day. Every chapter has one: written questions where they exist, otherwise generated. */
    func quizKey(_ plan: PlanDefinition, _ day: PlanDay) -> String? {
        PlanEngine.quizKey(plan, day) { $0.hasPrefix("chapter:") || quiz($0) != nil }
    }
}

extension ContentRepository {
    /** Each plan's cover, chosen to fit what it reads (Backgrounds.PLAN_COVERS on Android). */
    static let planCovers: [String: String] = [
        "mark": "backgrounds/art_candles.jpg",
        "gospels-acts": "backgrounds/photo_chora_church_constantinople_6.jpg",
        "nt-90": "backgrounds/photo_byzantine_mosaics_years_817_824_santa_pr.jpg",
        "redemptive": "backgrounds/art_sanctuary.jpg",
        "bible-1y": "backgrounds/photo_russian_orthodox_iconostasis_deventer.jpg",
        "bible-2y": "backgrounds/photo_st_marys_cathedral_nave_edinburgh.jpg",
        "chronological": "backgrounds/art_dome.jpg",
        "councils": "backgrounds/photo_gaspare_fossati_louis_haghe_vue_g_n_rale.jpg",
        "psalms-30": "backgrounds/art_sanctuary.jpg",
        "proverbs-31": "backgrounds/art_dome.jpg",
        "nativity-fast": "backgrounds/art_candles.jpg",
        "nativity-theophany": "backgrounds/photo_chora_church_constantinople_6.jpg",
        "great-lent": "backgrounds/photo_st_marys_cathedral_nave_edinburgh.jpg",
        "holy-week": "backgrounds/photo_gaspare_fossati_louis_haghe_vue_g_n_rale.jpg",
        "pascha-50": "backgrounds/photo_russian_orthodox_iconostasis_deventer.jpg",
        "apostles-pentecost": "backgrounds/photo_byzantine_mosaics_years_817_824_santa_pr.jpg",
        "dormition-14": "backgrounds/photo_chora_church_constantinople_6.jpg",
    ]

    /** A reading plan's cover: its own picture, else one chosen by its id. Only public domain and CC0 pictures. */
    func planCover(_ planId: String) -> BackgroundEntry? {
        let free = backgrounds.filter { $0.licence == "CC0" || $0.licence.caseInsensitiveCompare("Public domain") == .orderedSame }
        guard !free.isEmpty else { return nil }
        if let own = free.first(where: { $0.file == Self.planCovers[planId] }) { return own }
        // Java's String.hashCode, so a plan without its own picture gets the same one as on Android.
        var hash: Int32 = 0
        for unit in planId.utf16 { hash = hash &* 31 &+ Int32(unit) }
        return free[floorMod(Int(hash), free.count)]
    }
}
