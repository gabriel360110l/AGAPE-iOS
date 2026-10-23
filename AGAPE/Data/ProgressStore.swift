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
 * Room database: chapters read, active days and hours prayed. Bookmarks, highlights, notes and sync follow.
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

    private struct Snapshot: Codable {
        var chaptersRead: [ChapterRead] = []
        var activeDays: Set<Int> = []
        var hoursPrayed: Int = 0
        /** `hour:<id>` and `prayer:<id>`, as the Android favourites table. */
        var favorites: Set<String> = []
        var plans: [PlanProgress] = []
        /** The best result per quiz key. */
        var quizzes: [String: QuizResult] = [:]

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            chaptersRead = try c.decodeIfPresent([ChapterRead].self, forKey: .chaptersRead) ?? []
            activeDays = try c.decodeIfPresent(Set<Int>.self, forKey: .activeDays) ?? []
            hoursPrayed = try c.decodeIfPresent(Int.self, forKey: .hoursPrayed) ?? 0
            favorites = try c.decodeIfPresent(Set<String>.self, forKey: .favorites) ?? []
            plans = try c.decodeIfPresent([PlanProgress].self, forKey: .plans) ?? []
            quizzes = try c.decodeIfPresent([String: QuizResult].self, forKey: .quizzes) ?? [:]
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

    func markChapterRead(_ book: String, _ chapter: Int) {
        guard !isRead(book, chapter) else { return }
        snapshot.chaptersRead.append(ChapterRead(book: book, chapter: chapter, at: Date()))
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        save()
    }

    func markHourPrayed() {
        snapshot.hoursPrayed += 1
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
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

    func completePlanDay(_ id: String, _ day: Int, totalDays: Int) {
        guard let i = snapshot.plans.firstIndex(where: { $0.planId == id }) else { return }
        snapshot.plans[i].completedDays.insert(day)
        snapshot.plans[i].active = snapshot.plans[i].completedDays.count < totalDays
        snapshot.activeDays.insert(Streaks.dayNumber(Date()))
        save()
    }

    func quizPassed(_ key: String) -> Bool { snapshot.quizzes[key]?.passed == true }

    func saveQuizResult(_ key: String, score: Int, total: Int, passed: Bool) {
        // A later, lower score never takes away a pass.
        if let old = snapshot.quizzes[key], old.passed, !passed { return }
        snapshot.quizzes[key] = QuizResult(key: key, score: score, total: total, passed: passed, at: Date())
        if passed { snapshot.activeDays.insert(Streaks.dayNumber(Date())) }
        save()
    }

    private func save() {
        guard let file, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: file, options: .atomic)
    }
}
