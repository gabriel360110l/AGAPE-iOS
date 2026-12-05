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
    @ObservationIgnored private let clock: ClockSource

    /** `file` nil keeps everything in memory (tests); `clock` is the phone's unless a test gives its own. */
    init(file: URL? = GameStore.defaultFile, clock: ClockSource = DeviceClock()) {
        self.file = file
        self.clock = clock
        state = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(GameState.self, from: $0) } ?? GameState()
        loadScenes()
    }

    // MARK: Scenes and the opening

    /**
     * The pictured stories of the path (see `Scenes`). Read once in the background as soon as the game is made, never
     * on the main thread; until then, and when the file is broken, there are simply no pictures.
     */
    private(set) var scenes = SceneBook()

    private func loadScenes() {
        Task.detached(priority: .utility) { [weak self] in
            let book = Scenes.loadBundled()
            await MainActor.run { self?.scenes = book }
        }
    }

    @ObservationIgnored private let openingKey = "journey_opening_day"

    /** The day the cloud opening was last shown (see `JourneyOpening`); kept apart from the game state. */
    func openingShownDay() -> Int? { UserDefaults.standard.object(forKey: openingKey) as? Int }

    func markOpeningShown(_ day: Int? = nil) { UserDefaults.standard.set(day ?? today(), forKey: openingKey) }

    static var defaultFile: URL? {
        let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return dir?.appendingPathComponent("game.json")
    }

    /**
     * One change to the state, saved as a single document (written whole, atomically), so hearts and talents can never
     * be saved apart. Every change also saves the trusted clock reading it was made at, and a heart timer never starts
     * after that "now": a saved time ahead of the trusted clock would freeze the hearts.
     */
    private func change(_ f: (GameState) -> GameState) {
        var now = state
        now.clock = TrustedClock.read(state.clock, clock)
        var next = f(now)
        if let trusted = next.clock?.trusted { next.heartsSince = min(next.heartsSince, trusted) }
        state = next
        guard let file, let data = try? JSONEncoder().encode(next) else { return }
        try? data.write(to: file, options: .atomic)
    }

    // MARK: Time

    static func millis(_ date: Date = Date()) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
    /** The calendar day, for the lamp, the daily goal and the review (these follow the reading days, on the phone's date). */
    func today(_ date: Date = Date()) -> Int { Streaks.dayNumber(date) }
    /** The game's clock-proof "now" (see `TrustedClock`); the hearts and their countdown run on it. */
    func trustedNow() -> Int64 { TrustedClock.read(state.clock, clock).trusted }
    /** The heart shop's day (UTC days of trusted time): a later date or another time zone does not reset it. */
    func trustedDay() -> Int { TrustedClock.day(trustedNow()) }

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

    func heartsNow() -> Int { Hearts.now(state, trustedNow()) }
    func loseHeart() { change { Hearts.lose($0, $0.clock?.trusted ?? 0) } }

    /** Buys one heart with talents; hearts, talents and the day's count change in one saved step. */
    @discardableResult
    func buyHeart() -> Bool {
        var bought = false
        change { s in
            let now = s.clock?.trusted ?? 0
            let next = HeartShop.buy(s, now, TrustedClock.day(now))
            bought = next != s
            return next
        }
        return bought
    }

    // MARK: Levels and the review

    func finishLevel(_ levelId: String, mistakes: Int, wrongIds: [String]) {
        let day = today()
        change { s in
            var list = s.mistakes
            for id in wrongIds { list = Review.wrong(list, id, day) }
            var out = s.finishLevel(levelId, mistakes: mistakes, today: day, now: s.clock?.trusted ?? Self.millis())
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
