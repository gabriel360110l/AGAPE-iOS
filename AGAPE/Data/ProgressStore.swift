import Foundation
import Observation

/** Pure streak rules, the same as the Android app's `Streaks`. Days are counted since 1970-01-01. */
enum Streaks {
    /** Consecutive active days ending today, or ending yesterday if today has no activity yet. */
    static func current(_ activeDays: Set<Int>, today: Int) -> Int {
        let end: Int
        if activeDays.contains(today) { end = today }
        else if activeDays.contains(today - 1) { end = today - 1 }
        else { return 0 }
        var day = end
        while activeDays.contains(day - 1) { day -= 1 }
        return end - day + 1
    }

    static func longest(_ activeDays: Set<Int>) -> Int {
        var best = 0
        for day in activeDays where !activeDays.contains(day - 1) {
            var length = 1
            while activeDays.contains(day + length) { length += 1 }
            best = max(best, length)
        }
        return best
    }

    static func dayNumber(_ date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let comps = calendar.dateComponents([.year, .month, .day], from: start)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let d = utc.date(from: comps) ?? start
        return Int(floor(d.timeIntervalSince1970 / 86_400))
    }
}

/**
 * Reading and prayer progress, stored offline in a JSON file in Application Support. A first version of the Android
 * Room database: chapters read, active days, hours prayed, plans, quizzes, and the verses kept while reading
 * (bookmarks, highlights in four colours and notes) with a log of what was done when. Sync follows.
 */
@Observable
final class ProgressStore {
    struct ChapterRead: Codable, Hashable {
        let book: String
        let chapter: Int
        let at: Date
    }

    struct PlanProgress: Codable, Hashable {
        let planId: String
        let startedAt: Date
        /** Completed day numbers (1-based). */
        var completedDays: Set<Int>
        var active: Bool
    }

    struct QuizResult: Codable, Hashable {
        let key: String
        let score: Int
        let total: Int
        let passed: Bool
        let at: Date
    }

    /** A verse kept while reading; the same shapes as the Android Room entities. */
    struct Bookmark: Codable, Hashable {
        let book: String
        let chapter: Int
        let verse: Int
        let at: Date
    }

    struct Highlight: Codable, Hashable {
        let book: String
        let chapter: Int
        let verse: Int
        /** Index into the theme's four highlight colours: gold, blue, green, rose. */
        let color: Int
        let at: Date
    }

    struct Note: Codable, Hashable {
        let book: String
        let chapter: Int
        let verse: Int
        let text: String
        let at: Date
    }

    enum ActivityType: String, Codable {
        case readChapter = "READ_CHAPTER", prayedHour = "PRAYED_HOUR", prayed = "PRAYED", quizPassed = "QUIZ_PASSED"
        case planDay = "PLAN_DAY", highlight = "HIGHLIGHT", bookmark = "BOOKMARK", note = "NOTE"
    }

    /** One thing done on one day: "JHN.3" read, "JHN.3.16" highlighted. Doing it again that day replaces it. */
    struct Activity: Codable, Hashable {
        let type: ActivityType
        let ref: String
        let day: Int
        let title: String
        let at: Date
    }

    private struct Snapshot: Codable {
        var chaptersRead: [ChapterRead] = []
        var activeDays: Set<Int> = []
        var hoursPrayed: Int = 0
        /** `hour:<id>` and `prayer:<id>`, as the Android favourites table. */
        var favorites: Set<String> = []
        var plans: [PlanProgress] = []
        /** The best result per quiz key. */
        var quizzes: [String: QuizResult] = [:]
        var bookmarks: [Bookmark] = []
        var highlights: [Highlight] = []
        var notes: [Note] = []
        var activity: [Activity] = []

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            chaptersRead = try c.decodeIfPresent([ChapterRead].self, forKey: .chaptersRead) ?? []
            activeDays = try c.decodeIfPresent(Set<Int>.self, forKey: .activeDays) ?? []
            hoursPrayed = try c.decodeIfPresent(Int.self, forKey: .hoursPrayed) ?? 0
            favorites = try c.decodeIfPresent(Set<String>.self, forKey: .favorites) ?? []
            plans = try c.decodeIfPresent([PlanProgress].self, forKey: .plans) ?? []
            quizzes = try c.decodeIfPresent([String: QuizResult].self, forKey: .quizzes) ?? [:]
            bookmarks = try c.decodeIfPresent([Bookmark].self, forKey: .bookmarks) ?? []
            highlights = try c.decodeIfPresent([Highlight].self, forKey: .highlights) ?? []
            notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
            activity = try c.decodeIfPresent([Activity].self, forKey: .activity) ?? []
        }
    }

    private var snapshot = Snapshot()
    private let file: URL?

    init() {
        let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        file = dir?.appendingPathComponent("progress.json")
        if let file, let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Snapshot.self, from: data) {
            snapshot = s
        }
    }

    var chaptersRead: Int { snapshot.chaptersRead.count }
    var hoursPrayed: Int { snapshot.hoursPrayed }
    /** Days (as `Streaks.dayNumber`) on which something was read or prayed. */
    var activeDays: Set<Int> { snapshot.activeDays }

    /** The chapters read on one day, in the order they were read. */
    func chaptersRead(onDay day: Int) -> [ChapterRead] {
        snapshot.chaptersRead.filter { Streaks.dayNumber($0.at) == day }
    }
    var currentStreak: Int { Streaks.current(snapshot.activeDays, today: Streaks.dayNumber(Date())) }
    var longestStreak: Int { Streaks.longest(snapshot.activeDays) }

    func isRead(_ book: String, _ chapter: Int) -> Bool {
        snapshot.chaptersRead.contains { $0.book == book && $0.chapter == chapter }
    }

    func markChapterRead(_ book: String, _ chapter: Int, title: String = "") {
        guard !isRead(book, chapter) else { return }
        snapshot.chaptersRead.append(ChapterRead(book: book, chapter: chapter, at: Date()))
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        log(.readChapter, "\(book).\(chapter)", title.isEmpty ? "\(book) \(chapter)" : title)
        save()
    }

    /** `ref` is `hour:<id>` or `prayer:<id>` (the favourite id); a prayer from the list counts as prayed, not as an hour. */
    func markHourPrayed(ref: String = "", title: String = "") {
        snapshot.hoursPrayed += 1
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        if !title.isEmpty { log(ref.hasPrefix("prayer:") ? .prayed : .prayedHour, ref, title) }
        save()
    }

    func isFavorite(_ id: String) -> Bool { snapshot.favorites.contains(id) }

    func setFavorite(_ id: String, _ on: Bool) {
        if on { snapshot.favorites.insert(id) } else { snapshot.favorites.remove(id) }
        save()
    }

    // MARK: Plans and quizzes

    var activePlan: PlanProgress? { snapshot.plans.first { $0.active } }
    var quizzesPassed: Int { snapshot.quizzes.values.filter(\.passed).count }
    var plans: [PlanProgress] { snapshot.plans }
    var favorites: [String] { snapshot.favorites.sorted() }
    /** Finished plans: no longer active, with at least one day done. */
    var plansCompleted: Int { snapshot.plans.filter { !$0.active && !$0.completedDays.isEmpty }.count }
    var councilPlanCompleted: Bool { snapshot.plans.contains { $0.planId == "councils" && !$0.active && !$0.completedDays.isEmpty } }
    /** Bookmarks, highlights and notes together. */
    var savedCount: Int { snapshot.bookmarks.count + snapshot.highlights.count + snapshot.notes.count }

    func plan(_ id: String) -> PlanProgress? { snapshot.plans.first { $0.planId == id } }

    /** Starting a plan makes it the active one; another plan in progress keeps its days but steps aside. */
    func startPlan(_ id: String) {
        for i in snapshot.plans.indices { snapshot.plans[i].active = false }
        snapshot.plans.removeAll { $0.planId == id }
        snapshot.plans.append(PlanProgress(planId: id, startedAt: Date(), completedDays: [], active: true))
        save()
    }

    func stopPlan(_ id: String) {
        snapshot.plans.removeAll { $0.planId == id }
        save()
    }

    func completePlanDay(_ id: String, _ day: Int, totalDays: Int, title: String = "") {
        guard let i = snapshot.plans.firstIndex(where: { $0.planId == id }) else { return }
        snapshot.plans[i].completedDays.insert(day)
        snapshot.plans[i].active = snapshot.plans[i].completedDays.count < totalDays
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        if !title.isEmpty { log(.planDay, "plan:\(id):\(day)", title) }
        save()
    }

    func quizPassed(_ key: String) -> Bool { snapshot.quizzes[key]?.passed == true }

    func saveQuizResult(_ key: String, score: Int, total: Int, passed: Bool, title: String = "") {
        // A later, lower score never takes away a pass.
        if let old = snapshot.quizzes[key], old.passed, !passed { return }
        snapshot.quizzes[key] = QuizResult(key: key, score: score, total: total, passed: passed, at: Date())
        if passed {
            snapshot.activeDays.insert(Streaks.dayNumber(Date()))
            log(.quizPassed, key, title.isEmpty ? key : title)
        }
        save()
    }

    // MARK: Verses kept while reading

    var bookmarks: [Bookmark] { snapshot.bookmarks.sorted { $0.at > $1.at } }
    var highlights: [Highlight] { snapshot.highlights.sorted { $0.at > $1.at } }
    var notes: [Note] { snapshot.notes.sorted { $0.at > $1.at } }
    /** Newest first. */
    var activity: [Activity] { snapshot.activity.sorted { $0.at > $1.at } }

    func highlightsIn(_ book: String, _ chapter: Int) -> [Int: Int] {
        var out: [Int: Int] = [:]
        for h in snapshot.highlights where h.book == book && h.chapter == chapter { out[h.verse] = h.color }
        return out
    }

    func highlight(_ ref: VerseRef) -> Int? {
        snapshot.highlights.first { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }?.color
    }

    func isBookmarked(_ ref: VerseRef) -> Bool {
        snapshot.bookmarks.contains { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
    }

    func note(_ ref: VerseRef) -> String {
        snapshot.notes.first { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }?.text ?? ""
    }

    /** `title` is the verse's label, kept with the activity so the log reads without the Bible database. */
    func setBookmark(_ ref: VerseRef, _ on: Bool, title: String) {
        snapshot.bookmarks.removeAll { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
        if on {
            snapshot.bookmarks.append(Bookmark(book: ref.book, chapter: ref.chapter, verse: ref.verse, at: Date()))
            log(.bookmark, ref.key, title)
        }
        save()
    }

    /** A colour index, or nil to clear the highlight. */
    func setHighlight(_ ref: VerseRef, _ color: Int?, title: String) {
        snapshot.highlights.removeAll { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
        if let color {
            snapshot.highlights.append(Highlight(book: ref.book, chapter: ref.chapter, verse: ref.verse, color: color, at: Date()))
            log(.highlight, ref.key, title)
        }
        save()
    }

    /** A blank note deletes the note. */
    func saveNote(_ ref: VerseRef, _ text: String, title: String) {
        snapshot.notes.removeAll { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            snapshot.notes.append(Note(book: ref.book, chapter: ref.chapter, verse: ref.verse, text: clean, at: Date()))
            log(.note, ref.key, title)
        }
        save()
    }

    private func log(_ type: ActivityType, _ ref: String, _ title: String) {
        let day = Streaks.dayNumber(Date())
        snapshot.activity.removeAll { $0.type == type && $0.ref == ref && $0.day == day }
        snapshot.activity.append(Activity(type: type, ref: ref, day: day, title: title, at: Date()))
    }

    private func save() {
        guard let file, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: file, options: .atomic)
    }
}
