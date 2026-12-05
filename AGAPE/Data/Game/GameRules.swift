import Foundation

/**
 * Everything the Bible Journey keeps about the player, as one small document (see `GameStore`). Times are
 * milliseconds since 1970, days are day numbers as `Streaks.dayNumber` (days since 1970). (GameRules.kt)
 */
struct GameState: Codable, Equatable {
    /** Best stars (1–3) per finished level id, such as "GEN.1". */
    var stars: [String: Int] = [:]
    var talents = 0
    /** Hearts at `heartsSince`; more come back over time, see `Hearts`. */
    var hearts = Hearts.max
    var heartsSince: Int64 = 0
    /** Days on which a level was finished; with the days a chapter was read they fill the lamp. */
    var playedDays: Set<Int> = []
    /** Questions answered wrongly, to come back in the review level. */
    var mistakes: [Mistake] = []
    /** Levels finished per day, for the daily goal. */
    var levelsToday = 0
    var levelsTodayDay = 0
    /** Milestones passed, each a seal on the path. */
    var badges: Set<String> = []
    /** Hearts bought with talents on `heartsBoughtDay` (a UTC day of trusted time), for the day's price and limit. */
    var heartsBoughtToday = 0
    var heartsBoughtDay = 0
    /** The last trusted clock reading, so hearts cannot be won by moving the phone's clock (see `TrustedClock`). */
    var clock: ClockMark?
    /**
     * Ids of figures unlocked beyond the starters (see `Figures.playable`). Older saves have no such field and read as
     * empty; an old enum name stored here is still understood.
     */
    var figures: Set<String> = []

    init(stars: [String: Int] = [:], talents: Int = 0, hearts: Int = Hearts.max, heartsSince: Int64 = 0, clock: ClockMark? = nil,
         figures: Set<String> = []) {
        self.figures = figures
        self.stars = stars
        self.talents = talents
        self.hearts = hearts
        self.heartsSince = heartsSince
        self.clock = clock
    }

    /** A document from an older version (or a partly written one) keeps what it has; the rest starts fresh. */
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        stars = try c.decodeIfPresent([String: Int].self, forKey: .stars) ?? [:]
        talents = try c.decodeIfPresent(Int.self, forKey: .talents) ?? 0
        hearts = try c.decodeIfPresent(Int.self, forKey: .hearts) ?? Hearts.max
        heartsSince = try c.decodeIfPresent(Int64.self, forKey: .heartsSince) ?? 0
        playedDays = try c.decodeIfPresent(Set<Int>.self, forKey: .playedDays) ?? []
        mistakes = try c.decodeIfPresent([Mistake].self, forKey: .mistakes) ?? []
        levelsToday = try c.decodeIfPresent(Int.self, forKey: .levelsToday) ?? 0
        levelsTodayDay = try c.decodeIfPresent(Int.self, forKey: .levelsTodayDay) ?? 0
        badges = try c.decodeIfPresent(Set<String>.self, forKey: .badges) ?? []
        heartsBoughtToday = try c.decodeIfPresent(Int.self, forKey: .heartsBoughtToday) ?? 0
        heartsBoughtDay = try c.decodeIfPresent(Int.self, forKey: .heartsBoughtDay) ?? 0
        clock = try c.decodeIfPresent(ClockMark.self, forKey: .clock)
        figures = try c.decodeIfPresent(Set<String>.self, forKey: .figures) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case stars, talents, hearts, heartsSince, playedDays, mistakes, levelsToday, levelsTodayDay, badges
        case heartsBoughtToday, heartsBoughtDay, clock, figures
    }

    /** As Android saves it: the figures only once one is unlocked, so an old save gains nothing by being written again. */
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(stars, forKey: .stars)
        try c.encode(talents, forKey: .talents)
        try c.encode(hearts, forKey: .hearts)
        try c.encode(heartsSince, forKey: .heartsSince)
        try c.encode(playedDays, forKey: .playedDays)
        try c.encode(mistakes, forKey: .mistakes)
        try c.encode(levelsToday, forKey: .levelsToday)
        try c.encode(levelsTodayDay, forKey: .levelsTodayDay)
        try c.encode(badges, forKey: .badges)
        try c.encode(heartsBoughtToday, forKey: .heartsBoughtToday)
        try c.encode(heartsBoughtDay, forKey: .heartsBoughtDay)
        try c.encodeIfPresent(clock, forKey: .clock)
        if !figures.isEmpty { try c.encode(figures, forKey: .figures) }
    }

    /** Applies a finished level to the state: stars, talents, the day's oil and the daily goal. */
    func finishLevel(_ levelId: String, mistakes count: Int, today: Int, now: Int64 = 0) -> GameState {
        let old = stars[levelId] ?? 0
        let new = Stars.of(levelId, count)
        // A milestone passed for the first time: its seal, extra talents and all hearts back.
        let firstMilestone = Milestones.isMilestone(levelId) && !badges.contains(levelId)
        var s = self
        s.stars[levelId] = max(old, new)
        s.talents = talents + Talents.earned(old, new) + (firstMilestone ? Milestones.bonusTalents : 0)
        if firstMilestone {
            s.badges.insert(levelId)
            s.hearts = Hearts.max
            s.heartsSince = now
        }
        s.playedDays.insert(today)
        s.levelsToday = (levelsTodayDay == today ? levelsToday : 0) + 1
        s.levelsTodayDay = today
        return s
    }
}

/** One question to review: `questionId` is a `GameQuestion.id`; `due` is the day it comes back. */
struct Mistake: Codable, Hashable {
    let questionId: String
    let box: Int
    let due: Int
}

/**
 * Five hearts, shared by all levels. A wrong answer costs one; one comes back every `regenMs` (30 minutes), so from
 * none to full takes two and a half hours. Reading or practising gives no hearts (both are easy to fake); a heart can
 * be bought with talents instead (see `HeartShop`), and the first pass of a milestone fills them all. A player saved
 * with the old three hearts gets the other two back by themselves, one per 30 minutes. (GameRules.kt)
 */
enum Hearts {
    static let max = 5
    static let regenMs: Int64 = 30 * 60 * 1000

    static func now(_ s: GameState, _ now: Int64) -> Int {
        if s.hearts >= max { return max }
        let back = Int(Swift.max(now - s.heartsSince, 0) / regenMs)
        return Swift.max(Swift.min(s.hearts + back, max), 0)
    }

    /** Milliseconds until the next heart comes back, or 0 when all are there. */
    static func nextIn(_ s: GameState, _ now: Int64) -> Int64 {
        if Self.now(s, now) >= max { return 0 }
        return regenMs - Swift.max(now - s.heartsSince, 0) % regenMs
    }

    /** When every heart is back, or nil when they all are already: the countdown runs until then and no longer. */
    static func fullAt(_ s: GameState, _ now: Int64) -> Int64? {
        let have = Self.now(s, now)
        if have >= max { return nil }
        return now + nextIn(s, now) + Int64(max - have - 1) * regenMs
    }

    /** One heart less. The time already waited towards the next heart is kept. */
    static func lose(_ s: GameState, _ now: Int64) -> GameState {
        let have = Self.now(s, now)
        if have <= 0 { return s }
        var out = s
        out.heartsSince = have >= max ? now : s.heartsSince + (Swift.max(now - s.heartsSince, 0) / regenMs) * regenMs
        out.hearts = have - 1
        return out
    }

    /** One heart more (a bought one). The time already waited towards the next heart is kept. */
    static func add(_ s: GameState, _ now: Int64) -> GameState {
        let have = Self.now(s, now)
        if have >= max { return s }
        let since = s.heartsSince + (Swift.max(now - s.heartsSince, 0) / regenMs) * regenMs
        var out = s
        out.hearts = have + 1
        out.heartsSince = have + 1 >= max ? now : since
        return out
    }
}

/**
 * Talents buy hearts (Matthew 25:27, the talents put to work): 20 for the first heart of the day, 30 for the second,
 * 40 for the third, and no more until tomorrow. Talents only come from levels, so they cannot be farmed, and they
 * never go below zero. `today` is the shop's day, `TrustedClock.day` (UTC), not the phone's date. (GameRules.kt)
 */
enum HeartShop {
    static let prices = [20, 30, 40]
    static var perDay: Int { prices.count }

    enum Status: Equatable { case canBuy, full, tooFewTalents, dayLimit }

    static func boughtToday(_ s: GameState, _ today: Int) -> Int { s.heartsBoughtDay == today ? s.heartsBoughtToday : 0 }

    /** The price of the next heart today, or nil when today's three are bought. */
    static func price(_ s: GameState, _ today: Int) -> Int? {
        let n = boughtToday(s, today)
        return prices.indices.contains(n) ? prices[n] : nil
    }

    static func status(_ s: GameState, _ now: Int64, _ today: Int) -> Status {
        if Hearts.now(s, now) >= Hearts.max { return .full }
        guard let price = price(s, today) else { return .dayLimit }
        return s.talents < price ? .tooFewTalents : .canBuy
    }

    /** One heart for talents, in one step with the balance; unchanged when it cannot be bought. */
    static func buy(_ s: GameState, _ now: Int64, _ today: Int) -> GameState {
        guard status(s, now, today) == .canBuy, let price = price(s, today) else { return s }
        var out = Hearts.add(s, now)
        out.talents = Swift.max(s.talents - price, 0)
        out.heartsBoughtToday = boughtToday(s, today) + 1
        out.heartsBoughtDay = today
        return out
    }
}

/**
 * A finished chapter level counts as the chapter quiz too ("chapter:GEN.1" in the quiz results), so the quiz stats and
 * the reading plans see it without the same questions being asked twice. A better result already saved is kept.
 */
enum ChapterQuizSync {
    struct Result: Equatable {
        let key: String
        let score: Int
        let total: Int
        let passed: Bool
    }

    /** The quiz result for a finished level, or nil for a milestone, the review or a level without stars. */
    static func of(_ levelId: String, mistakes: Int, total: Int, stars: Int) -> Result? {
        if levelId.isEmpty || Milestones.isMilestone(levelId) || total <= 0 || stars < 1 { return nil }
        return Result(key: "chapter:\(levelId)", score: min(max(total - mistakes, 0), total), total: total, passed: true)
    }

    /** Whether `new` should replace what is saved: nothing saved, not passed yet, or a lower share right. */
    static func replaces(_ new: Result, oldScore: Int?, oldTotal: Int?, oldPassed: Bool?) -> Bool {
        guard let oldScore, let oldTotal, oldPassed == true, oldTotal > 0 else { return true }
        return Int64(new.score) * Int64(oldTotal) > Int64(oldScore) * Int64(new.total)
    }
}

/** Stars for a level from the number of mistakes: none 3, one 2, more 1. */
enum Stars {
    static func of(_ mistakes: Int) -> Int {
        if mistakes <= 0 { return 3 }
        return mistakes == 1 ? 2 : 1
    }

    /** A milestone has twelve questions, so one slip still gives three stars and up to three give two. */
    static func ofMilestone(_ mistakes: Int) -> Int {
        if mistakes <= 1 { return 3 }
        return mistakes <= 3 ? 2 : 1
    }

    static func of(_ levelId: String, _ mistakes: Int) -> Int {
        Milestones.isMilestone(levelId) ? ofMilestone(mistakes) : of(mistakes)
    }
}

/** Talents (Matthew 25:14): 10 for a new level plus 5 per star, and 5 for every star added when a level is replayed. */
enum Talents {
    static func earned(_ oldStars: Int, _ newStars: Int) -> Int {
        if oldStars <= 0 { return 10 + 5 * newStars }
        if newStars > oldStars { return 5 * (newStars - oldStars) }
        return 0
    }
}

/**
 * Oil in the lamp (Matthew 25:1–13). Each day with a level or a chapter read adds oil; `days` counts them. A missed
 * day is covered by the spare jar, one per week (Monday to Sunday), so the lamp dims instead of going out; a second
 * missed day in that week puts it out. Today does not count as missed until it is over.
 */
enum Lamp {
    struct State: Equatable {
        /** Days of oil in a row (covered days do not add). */
        let days: Int
        /** Burning, but a spare jar was needed for yesterday: nudges, never scolds. */
        let dimmed: Bool
        /** Whether this week's spare jar is still unused. */
        let spareLeft: Bool
        let litToday: Bool
    }

    /** Monday-based week number: day 0 (1 January 1970) was a Thursday. */
    static func week(_ day: Int) -> Int {
        let n = day + 3
        return n >= 0 ? n / 7 : (n - 6) / 7
    }

    static func state(_ active: Set<Int>, today: Int) -> State {
        var usedWeeks = Set<Int>()
        var day = active.contains(today) ? today : today - 1
        var days = 0
        var dimmed = false
        while true {
            if active.contains(day) {
                days += 1
            } else if days > 0 || day == today - 1 {
                // A gap: the spare jar of that week covers one day, if there is older oil to keep burning.
                let w = week(day)
                if usedWeeks.contains(w) || !active.contains(day - 1) { break }
                usedWeeks.insert(w)
                if day == today - 1 && !active.contains(today) { dimmed = true }
            } else {
                break
            }
            day -= 1
        }
        return State(days: days, dimmed: dimmed && days > 0, spareLeft: !usedWeeks.contains(week(today)), litToday: active.contains(today))
    }
}

/**
 * The review box (Leitner): a wrong answer comes back the next day, then after 3 and 7 days; answered right in the
 * third box it is learnt and leaves the box. A wrong answer in the review goes back to the first box.
 */
enum Review {
    private static let gaps = [1, 3, 7]

    static func wrong(_ list: [Mistake], _ questionId: String, _ today: Int) -> [Mistake] {
        list.filter { $0.questionId != questionId } + [Mistake(questionId: questionId, box: 0, due: today + gaps[0])]
    }

    static func right(_ list: [Mistake], _ questionId: String, _ today: Int) -> [Mistake] {
        guard let m = list.first(where: { $0.questionId == questionId }) else { return list }
        let rest = list.filter { $0.questionId != questionId }
        let box = m.box + 1
        return box >= gaps.count ? rest : rest + [Mistake(questionId: questionId, box: box, due: today + gaps[box])]
    }

    static func due(_ list: [Mistake], _ today: Int, max: Int = 8) -> [Mistake] {
        Array(list.filter { $0.due <= today }.enumerated().sorted { ($0.element.due, $0.offset) < ($1.element.due, $1.offset) }
            .map(\.element).prefix(max))
    }
}

/** The daily goal: one level a day, counted from `GameState.levelsToday`; a chapter read today counts as well. */
enum DailyGoal {
    static let levels = 1

    /** Levels played today; a chapter read today counts as one as well, as the goal's text promises. */
    static func done(_ s: GameState, _ today: Int, readToday: Bool = false) -> Int {
        (s.levelsTodayDay == today ? s.levelsToday : 0) + (readToday ? 1 : 0)
    }
}
