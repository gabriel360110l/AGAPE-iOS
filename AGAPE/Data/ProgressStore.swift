import Foundation
import Observation

/**
 * Reading and prayer progress, stored offline in a JSON file in Application Support. A first version of the Android
 * Room database: chapters read, active days, hours prayed, plans, quizzes, and the verses kept while reading
 * (bookmarks, highlights in four colours and notes) with a log of what was done when. SyncService keeps a copy
 * in the account.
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
    /** Called after every saved change; sync uses it to push a few seconds later. */
    @ObservationIgnored var onChange: (() -> Void)?

    /** Whether progress.json has been read; until then the store looks empty and the first frame does not wait. */
    @ObservationIgnored private(set) var isLoaded = false
    @ObservationIgnored private var loading: Task<Void, Never>?

    /** `file` nil keeps everything in memory (tests). */
    init(file: URL? = ProgressStore.defaultFile) {
        self.file = file
    }

    static var defaultFile: URL? {
        let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return dir?.appendingPathComponent("progress.json")
    }

    private static func read(_ file: URL?) -> Snapshot? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    /** Reads progress.json off the main thread (once); everything that shows progress updates when it is in. */
    @MainActor
    func load() async {
        if isLoaded { return }
        if loading == nil {
            let file = self.file
            loading = Task { @MainActor [weak self] in
                let read = await Task.detached(priority: .userInitiated) { ProgressStore.read(file) }.value
                self?.finishLoad(read)
            }
        }
        await loading?.value
    }

    /** A change made before the background read is in: read the file now, so the change lands on top of it. */
    private func ensureLoaded() {
        guard !isLoaded else { return }
        finishLoad(Self.read(file))
    }

    private func finishLoad(_ read: Snapshot?) {
        guard !isLoaded else { return }
        isLoaded = true
        if let read {
            snapshot = read
            // Psalm 151 is now Psalms 151: what was kept under the old book moves over, once.
            if Self.movePsalm151(&snapshot) { save() }
        }
    }

    /** Moves everything under the old Psalm 151 book (PS2) to Psalms 151. Returns whether anything changed. */
    private static func movePsalm151(_ s: inout Snapshot) -> Bool {
        let old = Psalm151.oldBook
        let touched = s.chaptersRead.contains { $0.book == old } || s.bookmarks.contains { $0.book == old }
            || s.highlights.contains { $0.book == old } || s.notes.contains { $0.book == old }
            || s.activity.contains { Psalm151.ref($0.ref) != $0.ref } || s.quizzes.keys.contains { Psalm151.ref($0) != $0 }
        guard touched else { return false }
        func moved<T>(_ items: [T], book: (T) -> String, chapter: (T) -> Int, verse: (T) -> Int,
                      make: (T, String, Int) -> T) -> [T] {
            var seen = Set<String>()
            var out: [T] = []
            for item in items {
                let b = Psalm151.book(book(item)), c = Psalm151.chapter(book(item), chapter(item))
                // A verse kept both under the old and the new name stays once.
                guard seen.insert("\(b).\(c).\(verse(item))").inserted else { continue }
                out.append(make(item, b, c))
            }
            return out
        }
        s.chaptersRead = moved(s.chaptersRead, book: \.book, chapter: \.chapter, verse: { _ in 0 }) { r, b, c in ChapterRead(book: b, chapter: c, at: r.at) }
        s.bookmarks = moved(s.bookmarks, book: \.book, chapter: \.chapter, verse: \.verse) { r, b, c in Bookmark(book: b, chapter: c, verse: r.verse, at: r.at) }
        s.highlights = moved(s.highlights, book: \.book, chapter: \.chapter, verse: \.verse) { r, b, c in
            Highlight(book: b, chapter: c, verse: r.verse, color: r.color, at: r.at)
        }
        s.notes = moved(s.notes, book: \.book, chapter: \.chapter, verse: \.verse) { r, b, c in
            Note(book: b, chapter: c, verse: r.verse, text: r.text, at: r.at)
        }
        s.activity = s.activity.map { a in Activity(type: a.type, ref: Psalm151.ref(a.ref), day: a.day, title: a.title, at: a.at) }
        var quizzes: [String: QuizResult] = [:]
        for (key, q) in s.quizzes {
            let k = Psalm151.ref(key)
            if let have = quizzes[k], have.passed { continue }
            quizzes[k] = QuizResult(key: k, score: q.score, total: q.total, passed: q.passed, at: q.at)
        }
        s.quizzes = quizzes
        return true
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

    /** The chapters read, per book. */
    var readByBook: [String: Set<Int>] {
        snapshot.chaptersRead.reduce(into: [:]) { $0[$1.book, default: []].insert($1.chapter) }
    }

    func isRead(_ book: String, _ chapter: Int) -> Bool {
        snapshot.chaptersRead.contains { $0.book == book && $0.chapter == chapter }
    }

    func markChapterRead(_ book: String, _ chapter: Int, title: String = "") {
        ensureLoaded()
        guard !isRead(book, chapter) else { return }
        snapshot.chaptersRead.append(ChapterRead(book: book, chapter: chapter, at: Date()))
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        log(.readChapter, "\(book).\(chapter)", title.isEmpty ? "\(book) \(chapter)" : title)
        save()
    }

    /** Takes back "read" for a chapter (Mark as unread, as on Android). */
    func unmarkChapterRead(_ book: String, _ chapter: Int) {
        ensureLoaded()
        snapshot.chaptersRead.removeAll { $0.book == book && $0.chapter == chapter }
        save()
    }

    /** `ref` is `hour:<id>` or `prayer:<id>` (the favourite id); a prayer from the list counts as prayed, not as an hour. */
    func markHourPrayed(ref: String = "", title: String = "") {
        ensureLoaded()
        snapshot.hoursPrayed += 1
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        if !title.isEmpty { log(ref.hasPrefix("prayer:") ? .prayed : .prayedHour, ref, title) }
        save()
    }

    func isFavorite(_ id: String) -> Bool { snapshot.favorites.contains(id) }

    func setFavorite(_ id: String, _ on: Bool) {
        ensureLoaded()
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
        ensureLoaded()
        for i in snapshot.plans.indices { snapshot.plans[i].active = false }
        snapshot.plans.removeAll { $0.planId == id }
        snapshot.plans.append(PlanProgress(planId: id, startedAt: Date(), completedDays: [], active: true))
        save()
    }

    /** Picks a paused plan up again where it was left: it becomes the active one, its days kept. */
    func resumePlan(_ id: String) {
        ensureLoaded()
        guard snapshot.plans.contains(where: { $0.planId == id }) else { return }
        for i in snapshot.plans.indices { snapshot.plans[i].active = snapshot.plans[i].planId == id }
        save()
    }

    func stopPlan(_ id: String) {
        ensureLoaded()
        snapshot.plans.removeAll { $0.planId == id }
        save()
    }

    func completePlanDay(_ id: String, _ day: Int, totalDays: Int, title: String = "") {
        ensureLoaded()
        guard let i = snapshot.plans.firstIndex(where: { $0.planId == id }) else { return }
        snapshot.plans[i].completedDays.insert(day)
        let open = snapshot.plans[i].completedDays.count < totalDays
        // Reading on in a paused plan picks it up again; only one plan is the active one.
        if open { for j in snapshot.plans.indices where j != i { snapshot.plans[j].active = false } }
        snapshot.plans[i].active = open
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        if !title.isEmpty { log(.planDay, "plan:\(id):\(day)", title) }
        save()
    }

    func quizPassed(_ key: String) -> Bool { snapshot.quizzes[key]?.passed == true }

    /** The best result saved for a quiz key, if any. */
    func quizResult(_ key: String) -> QuizResult? { snapshot.quizzes[key] }

    func saveQuizResult(_ key: String, score: Int, total: Int, passed: Bool, title: String = "") {
        ensureLoaded()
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
        ensureLoaded()
        snapshot.bookmarks.removeAll { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
        if on {
            snapshot.bookmarks.append(Bookmark(book: ref.book, chapter: ref.chapter, verse: ref.verse, at: Date()))
            log(.bookmark, ref.key, title)
        }
        save()
    }

    /** A colour index, or nil to clear the highlight. */
    func setHighlight(_ ref: VerseRef, _ color: Int?, title: String) {
        ensureLoaded()
        snapshot.highlights.removeAll { $0.book == ref.book && $0.chapter == ref.chapter && $0.verse == ref.verse }
        if let color {
            snapshot.highlights.append(Highlight(book: ref.book, chapter: ref.chapter, verse: ref.verse, color: color, at: Date()))
            log(.highlight, ref.key, title)
        }
        save()
    }

    /** A reflection on a plan day is kept as a note on book `plan:<id>`, chapter = the day (as on Android). */
    static let planNotePrefix = "plan:"

    func planNote(_ planId: String, _ day: Int) -> String {
        note(VerseRef(book: Self.planNotePrefix + planId, chapter: day, verse: 0))
    }

    /** The days of a plan that have a reflection, with its text. */
    func planNotes(_ planId: String) -> [Int: String] {
        let book = Self.planNotePrefix + planId
        var out: [Int: String] = [:]
        for n in snapshot.notes where n.book == book { out[n.chapter] = n.text }
        return out
    }

    func savePlanNote(_ planId: String, _ day: Int, _ text: String, title: String) {
        saveNote(VerseRef(book: Self.planNotePrefix + planId, chapter: day, verse: 0), text, title: title)
    }

    /** A blank note deletes the note. */
    func saveNote(_ ref: VerseRef, _ text: String, title: String) {
        ensureLoaded()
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
        onChange?()
    }

    /** Removes all progress from this device (sign-out); the account keeps its copy. */
    func clear() {
        isLoaded = true
        snapshot = Snapshot()
        // Written directly, without onChange: an empty snapshot must never be pushed over the account's copy.
        if let file, let data = try? JSONEncoder().encode(snapshot) { try? data.write(to: file, options: .atomic) }
    }

    // MARK: Sync

    /**
     * The account's copy in Supabase (`user_snapshots.data`), in exactly the shape the Android app writes
     * (UserSnapshot in UserRepository.kt): times in milliseconds since 1970, so one account works on both phones.
     */
    struct Remote: Codable {
        struct Bookmark: Codable { let book: String; let chapter: Int; let verse: Int; let createdAt: Int64 }
        struct Highlight: Codable { let book: String; let chapter: Int; let verse: Int; let color: Int; let createdAt: Int64 }
        struct Note: Codable { let book: String; let chapter: Int; let verse: Int; let text: String; let updatedAt: Int64 }
        struct ChapterRead: Codable { let book: String; let chapter: Int; let readAt: Int64 }
        struct Activity: Codable { let type: String; let ref: String; let epochDay: Int; let title: String; let at: Int64 }
        struct Plan: Codable { let planId: String; let startedAt: Int64; let completedDays: [Int]; let active: Bool }
        struct Quiz: Codable { let key: String; let score: Int; let total: Int; let passed: Bool; let at: Int64 }
        struct Favorite: Codable { let id: String; let addedAt: Int64 }

        var bookmarks: [Bookmark] = []
        var highlights: [Highlight] = []
        var notes: [Note] = []
        var chaptersRead: [ChapterRead] = []
        var activity: [Activity] = []
        var plans: [Plan] = []
        var quizResults: [Quiz] = []
        var favorites: [Favorite] = []

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // What cannot be read stops the sync: sent back without it, it would be gone from the account.
            bookmarks = try c.decodeIfPresent([Bookmark].self, forKey: .bookmarks) ?? []
            highlights = try c.decodeIfPresent([Highlight].self, forKey: .highlights) ?? []
            notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
            chaptersRead = try c.decodeIfPresent([ChapterRead].self, forKey: .chaptersRead) ?? []
            activity = try c.decodeIfPresent([Activity].self, forKey: .activity) ?? []
            plans = try c.decodeIfPresent([Plan].self, forKey: .plans) ?? []
            quizResults = try c.decodeIfPresent([Quiz].self, forKey: .quizResults) ?? []
            favorites = try c.decodeIfPresent([Favorite].self, forKey: .favorites) ?? []
        }
    }

    private static func ms(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
    private static func date(_ ms: Int64) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

    func exportRemote() -> Remote {
        var r = Remote()
        r.bookmarks = snapshot.bookmarks.map { .init(book: $0.book, chapter: $0.chapter, verse: $0.verse, createdAt: Self.ms($0.at)) }
        r.highlights = snapshot.highlights.map {
            .init(book: $0.book, chapter: $0.chapter, verse: $0.verse, color: $0.color, createdAt: Self.ms($0.at))
        }
        r.notes = snapshot.notes.map { .init(book: $0.book, chapter: $0.chapter, verse: $0.verse, text: $0.text, updatedAt: Self.ms($0.at)) }
        r.chaptersRead = snapshot.chaptersRead.map { .init(book: $0.book, chapter: $0.chapter, readAt: Self.ms($0.at)) }
        r.activity = snapshot.activity.map { .init(type: $0.type.rawValue, ref: $0.ref, epochDay: $0.day, title: $0.title, at: Self.ms($0.at)) }
        r.plans = snapshot.plans.map {
            .init(planId: $0.planId, startedAt: Self.ms($0.startedAt), completedDays: $0.completedDays.sorted(), active: $0.active)
        }
        r.quizResults = snapshot.quizzes.values.map {
            .init(key: $0.key, score: $0.score, total: $0.total, passed: $0.passed, at: Self.ms($0.at))
        }
        // Favourites carry no date on iOS yet; the time of the push stands in for it.
        let now = Self.ms(Date())
        r.favorites = snapshot.favorites.sorted().map { .init(id: $0, addedAt: now) }
        return r
    }

    /** Merges the account's copy in, the same rules as Android's UserRepository.merge: nothing local is lost. */
    func merge(_ remote: Remote) {
        ensureLoaded()
        // A copy saved before Psalm 151 became Psalms 151 still names the old book.
        let remote = Psalm151.migrate(remote)
        func same(_ b: String, _ c: Int, _ v: Int) -> (String, Int, Int) -> Bool { { $0 == b && $1 == c && $2 == v } }
        for b in remote.bookmarks where !snapshot.bookmarks.contains(where: { same(b.book, b.chapter, b.verse)($0.book, $0.chapter, $0.verse) }) {
            snapshot.bookmarks.append(Bookmark(book: b.book, chapter: b.chapter, verse: b.verse, at: Self.date(b.createdAt)))
        }
        for h in remote.highlights {
            // The later change wins.
            if let i = snapshot.highlights.firstIndex(where: { same(h.book, h.chapter, h.verse)($0.book, $0.chapter, $0.verse) }) {
                if snapshot.highlights[i].at < Self.date(h.createdAt) {
                    snapshot.highlights[i] = Highlight(book: h.book, chapter: h.chapter, verse: h.verse, color: h.color, at: Self.date(h.createdAt))
                }
            } else {
                snapshot.highlights.append(Highlight(book: h.book, chapter: h.chapter, verse: h.verse, color: h.color, at: Self.date(h.createdAt)))
            }
        }
        for n in remote.notes {
            let note = Note(book: n.book, chapter: n.chapter, verse: n.verse, text: n.text, at: Self.date(n.updatedAt))
            if let i = snapshot.notes.firstIndex(where: { same(n.book, n.chapter, n.verse)($0.book, $0.chapter, $0.verse) }) {
                if snapshot.notes[i].at < note.at { snapshot.notes[i] = note }
            } else {
                snapshot.notes.append(note)
            }
        }
        for c in remote.chaptersRead where !isRead(c.book, c.chapter) {
            snapshot.chaptersRead.append(ChapterRead(book: c.book, chapter: c.chapter, at: Self.date(c.readAt)))
        }
        for a in remote.activity {
            guard let type = ActivityType(rawValue: a.type),
                  !snapshot.activity.contains(where: { $0.type == type && $0.ref == a.ref && $0.day == a.epochDay }) else { continue }
            snapshot.activity.append(Activity(type: type, ref: a.ref, day: a.epochDay, title: a.title, at: Self.date(a.at)))
        }
        snapshot.activeDays.formUnion(snapshot.activity.map(\.day))
        snapshot.activeDays.formUnion(snapshot.chaptersRead.map { Streaks.dayNumber($0.at) })
        // Android counts the hours prayed from the log; never fewer than this device already counted.
        snapshot.hoursPrayed = max(snapshot.hoursPrayed, snapshot.activity.filter { $0.type == .prayedHour }.count)
        for p in remote.plans {
            if let i = snapshot.plans.firstIndex(where: { $0.planId == p.planId }) {
                snapshot.plans[i].completedDays.formUnion(p.completedDays)
                snapshot.plans[i].active = snapshot.plans[i].active && p.active
            } else {
                snapshot.plans.append(PlanProgress(planId: p.planId, startedAt: Self.date(p.startedAt), completedDays: Set(p.completedDays), active: p.active))
            }
        }
        // Only one plan may be active; keep the most recently started.
        let active = snapshot.plans.filter(\.active).max { $0.startedAt < $1.startedAt }?.planId
        for i in snapshot.plans.indices { snapshot.plans[i].active = snapshot.plans[i].planId == active }
        for q in remote.quizResults where snapshot.quizzes[q.key]?.passed != true {
            snapshot.quizzes[q.key] = QuizResult(key: q.key, score: q.score, total: q.total, passed: q.passed, at: Self.date(q.at))
        }
        snapshot.favorites.formUnion(remote.favorites.map(\.id))
        save()
    }
}

extension Psalm151 {
    /** The account's copy with everything under the old book moved to Psalms 151. */
    static func migrate(_ r: ProgressStore.Remote) -> ProgressStore.Remote {
        var out = r
        out.bookmarks = r.bookmarks.map { .init(book: book($0.book), chapter: chapter($0.book, $0.chapter), verse: $0.verse, createdAt: $0.createdAt) }
        out.highlights = r.highlights.map {
            .init(book: book($0.book), chapter: chapter($0.book, $0.chapter), verse: $0.verse, color: $0.color, createdAt: $0.createdAt)
        }
        out.notes = r.notes.map { .init(book: book($0.book), chapter: chapter($0.book, $0.chapter), verse: $0.verse, text: $0.text, updatedAt: $0.updatedAt) }
        out.chaptersRead = r.chaptersRead.map { .init(book: book($0.book), chapter: chapter($0.book, $0.chapter), readAt: $0.readAt) }
        out.activity = r.activity.map { .init(type: $0.type, ref: ref($0.ref), epochDay: $0.epochDay, title: $0.title, at: $0.at) }
        out.quizResults = r.quizResults.map { .init(key: ref($0.key), score: $0.score, total: $0.total, passed: $0.passed, at: $0.at) }
        return out
    }
}
