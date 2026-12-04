import Foundation
import Observation

/**
 * The Bible Journey's state. It is one small JSON document of its own (`game.json` in Application Support, next to
 * `progress.json`), so it lives apart from the reading progress and its account sync, and stays on the device (no
 * account needed), as on Android (GameRepository.kt).
 */
@Observable
final class GameStore {
    private(set) var state: GameState
    @ObservationIgnored private let file: URL?
    /** The path per Church and language, built once: it does not change while the app runs. */
    @ObservationIgnored private var worldCache: [String: [World]] = [:]
    @ObservationIgnored private let cacheLock = NSLock()

    /** `file` nil keeps everything in memory (tests). */
    init(file: URL? = GameStore.defaultFile) {
        self.file = file
        state = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(GameState.self, from: $0) } ?? GameState()
    }

    static var defaultFile: URL? {
        let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return dir?.appendingPathComponent("game.json")
    }

    private func change(_ f: (GameState) -> GameState) {
        state = f(state)
        guard let file, let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: file, options: .atomic)
    }

    // MARK: Time

    static func millis(_ date: Date = Date()) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
    func today(_ date: Date = Date()) -> Int { Streaks.dayNumber(date) }

    // MARK: The path

    /** The reader's path: the books of the Church's canon that have text in the shown language. */
    func worlds(_ content: ContentRepository, _ tradition: Tradition, _ language: AppLanguage) -> [World] {
        let key = "\(tradition.rawValue)|\(language.tag)"
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let cached = worldCache[key] { return cached }
        let built = GamePath.worlds(content.canon(tradition, language).map {
            PathBook(id: $0.id, testament: $0.testament, deuterocanonical: $0.deuterocanonical, chapters: $0.chapterCount(language))
        })
        worldCache[key] = built
        return built
    }

    /** The stop after this one in its world, for "Next level". */
    func next(_ levelId: String, worlds: [World]) -> Level? {
        for w in worlds {
            if let i = w.levels.firstIndex(where: { $0.id == levelId }) { return w.levels.indices.contains(i + 1) ? w.levels[i + 1] : nil }
        }
        return nil
    }

    // MARK: Hearts

    func heartsNow(_ date: Date = Date()) -> Int { Hearts.now(state, Self.millis(date)) }
    func loseHeart() { change { Hearts.lose($0, Self.millis()) } }
    func gainHeart() { change { Hearts.gain($0, Self.millis()) } }
    func refillHearts() { change { Hearts.refill($0, Self.millis()) } }

    // MARK: Levels and the review

    func finishLevel(_ levelId: String, mistakes: Int, wrongIds: [String]) {
        let day = today(), now = Self.millis()
        change { s in
            var list = s.mistakes
            for id in wrongIds { list = Review.wrong(list, id, day) }
            var out = s.finishLevel(levelId, mistakes: mistakes, today: day, now: now)
            out.mistakes = list
            return out
        }
    }

    /** Wrong answers of a level that was left before the end still come back in the review. */
    func keepMistakes(_ wrongIds: [String]) {
        let day = today()
        change { s in
            var out = s
            for id in wrongIds { out.mistakes = Review.wrong(out.mistakes, id, day) }
            return out
        }
    }

    func reviewAnswer(_ questionId: String, right: Bool) {
        let day = today()
        change { s in
            var out = s
            out.mistakes = right ? Review.right(s.mistakes, questionId, day) : Review.wrong(s.mistakes, questionId, day)
            return out
        }
    }

    /** A finished review counts for the day's oil like a level. */
    func finishReview() {
        let day = today()
        change { s in
            var out = s
            out.playedDays.insert(day)
            return out
        }
    }

    /** Questions that can no longer be built leave the review box. */
    func dropMistakes(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        change { s in
            var out = s
            out.mistakes.removeAll { ids.contains($0.questionId) }
            return out
        }
    }
}

extension ProgressStore {
    /**
     * A finished Bible Journey level recorded as its chapter quiz (`chapter:GEN.1`), keeping a better result already
     * saved, so the quiz stats and the reading plans follow the Journey (UserRepository.syncChapterQuiz).
     */
    func syncChapterQuiz(_ result: ChapterQuizSync.Result, title: String) {
        let old = quizResult(result.key)
        guard ChapterQuizSync.replaces(result, oldScore: old?.score, oldTotal: old?.total, oldPassed: old?.passed) else { return }
        saveQuizResult(result.key, score: result.score, total: result.total, passed: result.passed, title: title)
    }

    /** The days on which a chapter was read, for the lamp and the daily goal. */
    var readDays: Set<Int> {
        Set(activity.filter { $0.type == .readChapter }.map(\.day))
    }
}
