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
    /** Why the readings of a parallel plan belong together: set on the first day of each pairing. */
    var note: L10n? = nil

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
        case .SEQUENCE:
            return spreadChapters(sequence(g.sequence ?? [], canon), g.days ?? 1)
        case .PAIRED:
            return paired(g.pairs ?? [], canon, g.days ?? 1)
        }
    }

    /** A chapter of a book, as plan generation counts it. */
    typealias Chapter = (book: String, chapter: Int)

    /** A book on its own ("JOB") stands for the whole book; otherwise whole chapters ("PSA 51", "1SA 1-17"). */
    private static let bookOnly = try! NSRegularExpression(pattern: #"^[1-4A-Z][A-Z0-9]{2}$"#)

    /** The chapters `entry` names that this canon holds, in order. */
    static func chaptersOf(_ entry: String, _ byId: [String: CanonBook]) -> [Chapter] {
        let text = entry.trimmingCharacters(in: .whitespaces)
        if bookOnly.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
            guard let book = byId[text], book.chapters > 0 else { return [] }
            return (1...book.chapters).map { (book.id, $0) }
        }
        guard let p = Passage.parse(text), p.startVerse == nil, let book = byId[p.book] else { return [] }
        let last = min(p.endChapter, book.chapters)
        guard p.chapter <= last else { return [] }
        return (p.chapter...last).map { (book.id, $0) }
    }

    private static func key(_ c: Chapter) -> String { "\(c.book) \(c.chapter)" }

    /**
     * The chapters of `canon` in the order `entries` gives, each exactly once. A chapter the list does not name (a book
     * only one Church counts, or a translation with more chapters) is not lost: it is read right after the chapter of its
     * book that comes before it, and a book the list leaves out entirely is read at the end. As sequence() on Android.
     */
    static func sequence(_ entries: [String], _ canon: [CanonBook]) -> [Chapter] {
        let byId = Dictionary(canon.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var out: [Chapter] = []
        var seen = Set<String>()
        for e in entries {
            for c in chaptersOf(e, byId) where seen.insert(key(c)).inserted { out.append(c) }
        }
        for book in canon where book.chapters > 0 {
            for ch in 1...book.chapters {
                let c: Chapter = (book.id, ch)
                guard seen.insert(key(c)).inserted else { continue }
                if let before = out.lastIndex(where: { $0.book == book.id && $0.chapter < ch }) {
                    out.insert(c, at: before + 1)
                } else if let after = out.firstIndex(where: { $0.book == book.id && $0.chapter > ch }) {
                    out.insert(c, at: after)
                } else {
                    out.append(c)
                }
            }
        }
        return out
    }

    /**
     * A parallel plan: each pairing gets days in proportion to its chapters, and within them its Old Testament part and its
     * New Testament part are each spread evenly, so both run side by side and end together. Canon books no pairing names
     * join the last pairing of their testament, so the whole canon is still read once. As paired() on Android.
     */
    static func paired(_ pairs: [PlanPair], _ canon: [CanonBook], _ dayCount: Int) -> [PlanDay] {
        let byId = Dictionary(canon.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = Set<String>()
        func take(_ entries: [String]) -> [Chapter] {
            entries.flatMap { chaptersOf($0, byId) }.filter { seen.insert(key($0)).inserted }
        }
        var blocks: [(ot: [Chapter], nt: [Chapter], note: L10n?)] = pairs.map { (ot: take($0.first), nt: take($0.second), note: $0.note) }
        let rest = canon.flatMap { b in (0..<max(b.chapters, 0)).map { (book: b.id, chapter: $0 + 1) } }.filter { !seen.contains(key($0)) }
        if !rest.isEmpty {
            if blocks.isEmpty { blocks.append((ot: [], nt: [], note: nil)) }
            let testament = Dictionary(canon.map { ($0.id, $0.testament) }, uniquingKeysWith: { a, _ in a })
            for c in rest {
                let isNT = testament[c.book] == .NT
                let own = testament[c.book]
                let index = blocks.lastIndex { block in (isNT ? block.nt : block.ot).contains { testament[$0.book] == own } } ?? blocks.count - 1
                if isNT { blocks[index].nt.append(c) } else { blocks[index].ot.append(c) }
            }
        }
        let kept = blocks.filter { $0.ot.count + $0.nt.count > 0 }
        let total = kept.reduce(0) { $0 + $1.ot.count + $1.nt.count }
        guard total > 0 else { return [] }
        let days = min(max(dayCount, kept.count), max(kept.count, total))
        var out: [PlanDay] = []
        var done = 0
        var from = 0
        for (i, block) in kept.enumerated() {
            done += block.ot.count + block.nt.count
            // Each pairing has at least one day and leaves at least one for every pairing after it.
            let to = i == kept.count - 1 ? days : min(max(done * days / total, from + 1), days - (kept.count - 1 - i))
            let length = to - from
            for d in 0..<length {
                let readings = merge(share(block.ot, d, length)) + merge(share(block.nt, d, length))
                out.append(PlanDay(number: from + d + 1, readings: readings, note: d == 0 ? block.note : nil))
            }
            from = to
        }
        return out
    }

    /**
     * Part `index` of `count` of `items`, cut as evenly as possible. Rounded up, so the first part is never empty: a short
     * New Testament book beside a long Old Testament one still starts on the pairing's first day.
     */
    static func share<T>(_ items: [T], _ index: Int, _ count: Int) -> [T] {
        func cut(_ i: Int) -> Int { (i * items.count + count - 1) / count }
        return Array(items[cut(index)..<cut(index + 1)])
    }

    /**
     * The "Why this combination?" line for `day`: the note of the pairing the day belongs to, so it shows where a pairing
     * begins and on the days it runs. Nil outside parallel plans.
     */
    static func pairingNote(_ days: [PlanDay], _ day: Int) -> L10n? {
        days.last { $0.number <= day && $0.note != nil }?.note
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
        spreadChapters(books.flatMap { b in (0..<max(b.chapters, 0)).map { (book: b.id, chapter: $0 + 1) } }, dayCount)
    }

    /** Splits `chapters`, in the order given, over `dayCount` days as evenly as possible. */
    static func spreadChapters(_ chapters: [Chapter], _ dayCount: Int) -> [PlanDay] {
        guard !chapters.isEmpty else { return [] }
        let days = min(max(dayCount, 1), chapters.count)
        return (0..<days).map { d in
            let from = d * chapters.count / days
            let to = (d + 1) * chapters.count / days
            return PlanDay(number: d + 1, readings: merge(Array(chapters[from..<to])))
        }
    }

    private static func merge(_ chapters: [Chapter]) -> [Passage] {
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
        case .BOOKS, .TESTAMENT, .CANON, .ORDERED, .SEQUENCE, .PAIRED: true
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
    static func bookStarts(_ days: [PlanDay]) -> [Int: [String]] {
        var seen = Set<String>()
        var out: [Int: [String]] = [:]
        for day in days.sorted(by: { $0.number < $1.number }) {
            var fresh: [String] = []
            for book in day.readings.map(\.book) where seen.insert(book).inserted { fresh.append(book) }
            if !fresh.isEmpty { out[day.number] = fresh }
        }
        return out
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
    /**
     * The concrete days of `plan` for this tradition's canon, in the translation of `language`. Kept once worked out: a
     * plan of a whole year takes a moment, and Home and the plan pages ask for it each time they are drawn.
     */
    func planDays(_ plan: PlanDefinition, _ tradition: Tradition, _ language: AppLanguage) -> [PlanDay] {
        keep("plan|\(plan.id)|\(tradition.rawValue)|\(language.tag)") {
            PlanEngine.days(plan,
                            canon: canon(tradition, language).map { CanonBook(id: $0.id, testament: $0.testament, chapters: $0.chapterCount(language)) },
                            councils: councils(tradition))
        }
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
        "councils": "backgrounds/art_byzantine_cathedral_nave.jpg",
        "psalms-30": "backgrounds/art_sanctuary.jpg",
        "proverbs-31": "backgrounds/art_dome.jpg",
        "nativity-fast": "backgrounds/art_candles.jpg",
        "nativity-theophany": "backgrounds/photo_chora_church_constantinople_6.jpg",
        "great-lent": "backgrounds/photo_st_marys_cathedral_nave_edinburgh.jpg",
        "holy-week": "backgrounds/art_byzantine_cathedral_nave.jpg",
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
