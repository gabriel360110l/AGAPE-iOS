import XCTest
@testable import AGAPE

/**
 * The Bible Journey's rules, the same cases as the Android GameRulesTest: hearts, stars, talents, the lamp, the review
 * box, the path per Church and language, strict world-by-world progression with its gates, milestones, the mist,
 * the difficulty tiers, deterministic levels and the chapter quiz kept in step with the reading progress.
 */
final class GameRulesTests: XCTestCase {
    private let min: Int64 = 60_000
    private let content = ContentRepository()

    // MARK: Hearts, stars, talents, the lamp, the review

    func testFiveHeartsOneBackEveryThirtyMinutes() {
        XCTAssertEqual(Hearts.max, 5)
        XCTAssertEqual(Hearts.regenMs, 30 * min)
        var s = GameState()
        for _ in 0..<5 { s = Hearts.lose(s, 0) }
        XCTAssertEqual(Hearts.now(s, 0), 0)
        s = Hearts.lose(s, 0) // nothing left to lose
        XCTAssertEqual(Hearts.now(s, 0), 0)
        XCTAssertEqual(Hearts.nextIn(s, 0), 30 * min)
        XCTAssertEqual(Hearts.now(s, 29 * min), 0)
        XCTAssertEqual(Hearts.now(s, 30 * min), 1)
        XCTAssertEqual(Hearts.now(s, 120 * min), 4)
        XCTAssertEqual(Hearts.now(s, 150 * min), 5) // empty to full in two and a half hours
        XCTAssertEqual(Hearts.now(s, 999 * min), 5)
        XCTAssertEqual(Hearts.nextIn(s, 999 * min), 0)
    }

    func testTheCountdownStopsWhenTheHeartsAreFull() {
        XCTAssertNil(Hearts.fullAt(GameState(), 0))
        let s = Hearts.lose(Hearts.lose(GameState(), 0), 0)
        XCTAssertEqual(Hearts.fullAt(s, 0), 60 * min)
        XCTAssertEqual(Hearts.fullAt(s, 20 * min), 60 * min)
        XCTAssertNil(Hearts.fullAt(s, 60 * min))
        // The clock runs only until then: one tick a second, and nothing at all with full hearts.
        let start = Date(timeIntervalSince1970: 0)
        let ticks = Array(HeartSchedule(start: start, until: start.addingTimeInterval(3)).entries(from: start, mode: .normal))
        XCTAssertEqual(ticks, (0...3).map { start.addingTimeInterval(TimeInterval($0)) })
        XCTAssertEqual(Array(HeartSchedule(start: start, until: nil).entries(from: start, mode: .normal)).count, 1)
    }

    func testLosingAHeartKeepsTheTimeAlreadyWaited() {
        var s = Hearts.lose(GameState(), 0) // 4 left, waiting since 0
        s = Hearts.lose(s, 40 * min) // one came back at 30 (full), then lost at 40
        XCTAssertEqual(Hearts.now(s, 40 * min), 4)
        XCTAssertEqual(Hearts.nextIn(s, 40 * min), 30 * min)
        s = Hearts.lose(Hearts.lose(GameState(), 0), 10 * min)
        XCTAssertEqual(Hearts.now(s, 10 * min), 3)
        XCTAssertEqual(Hearts.nextIn(s, 10 * min), 20 * min)
    }

    private func empty(talents: Int) -> GameState {
        var s = GameState(talents: talents)
        for _ in 0..<Hearts.max { s = Hearts.lose(s, 0) }
        return s
    }

    func testAHeartCosts20Then30Then40AndThreeADay() {
        let day = 100
        var s = empty(talents: 200)
        XCTAssertEqual(HeartShop.status(s, 0, day), .canBuy)
        XCTAssertEqual(HeartShop.price(s, day), 20)
        s = HeartShop.buy(s, 0, day)
        XCTAssertEqual(Hearts.now(s, 0), 1); XCTAssertEqual(s.talents, 180)
        XCTAssertEqual(HeartShop.price(s, day), 30)
        s = HeartShop.buy(s, 0, day)
        XCTAssertEqual(Hearts.now(s, 0), 2); XCTAssertEqual(s.talents, 150)
        s = HeartShop.buy(s, 0, day)
        XCTAssertEqual(Hearts.now(s, 0), 3); XCTAssertEqual(s.talents, 110)
        XCTAssertNil(HeartShop.price(s, day))
        XCTAssertEqual(HeartShop.status(s, 0, day), .dayLimit)
        XCTAssertEqual(HeartShop.buy(s, 0, day), s) // nothing changes past the limit
    }

    func testTheDailyLimitResetsTheNextDay() {
        var s = empty(talents: 500)
        for _ in 0..<3 { s = HeartShop.buy(s, 0, 100) }
        XCTAssertEqual(HeartShop.status(s, 0, 100), .dayLimit)
        XCTAssertEqual(HeartShop.boughtToday(s, 101), 0)
        XCTAssertEqual(HeartShop.price(s, 101), 20)
        XCTAssertEqual(HeartShop.status(s, 0, 101), .canBuy)
        s = HeartShop.buy(s, 0, 101)
        XCTAssertEqual(s.heartsBoughtToday, 1); XCTAssertEqual(s.heartsBoughtDay, 101)
    }

    func testTalentsNeverGoNegativeAndFullHeartsCannotBeBought() {
        let poor = empty(talents: 19)
        XCTAssertEqual(HeartShop.status(poor, 0, 1), .tooFewTalents)
        XCTAssertEqual(HeartShop.buy(poor, 0, 1), poor)
        XCTAssertEqual(HeartShop.buy(empty(talents: 20), 0, 1).talents, 0)
        let full = GameState(talents: 100)
        XCTAssertEqual(HeartShop.status(full, 0, 1), .full)
        XCTAssertEqual(HeartShop.buy(full, 0, 1), full)
        // The second heart of the day costs 30: with 25 left it is refused, not overdrawn.
        let one = HeartShop.buy(empty(talents: 45), 0, 1)
        XCTAssertEqual(one.talents, 25)
        XCTAssertEqual(HeartShop.status(one, 0, 1), .tooFewTalents)
        XCTAssertEqual(HeartShop.buy(one, 0, 1), one)
    }

    func testABoughtHeartKeepsTheTimeAlreadyWaited() {
        var s = empty(talents: 100) // waiting since 0
        s = HeartShop.buy(s, 10 * min, 1)
        XCTAssertEqual(Hearts.now(s, 10 * min), 1)
        XCTAssertEqual(Hearts.nextIn(s, 10 * min), 20 * min)
        XCTAssertEqual(Hearts.now(s, 30 * min), 2)
    }

    func testOnlyTimeAPurchaseOrAFirstMilestoneGiveHearts() {
        let none = empty(talents: 0)
        // Finishing an ordinary level (reading it first, or practising, ends the same way) gives no heart.
        XCTAssertEqual(Hearts.now(none.finishLevel("GEN.1", mistakes: 0, today: 5, now: 10), 10), 0)
        // Neither does time that has not passed, or a purchase without talents.
        XCTAssertEqual(Hearts.now(none, 29 * min), 0)
        XCTAssertEqual(HeartShop.buy(none, 0, 1), none)
        // A milestone for the first time fills them; the second time does not.
        let ms = none.finishLevel("MS.0.1", mistakes: 0, today: 5, now: 10)
        XCTAssertEqual(Hearts.now(ms, 10), Hearts.max)
        let again = Hearts.lose(Hearts.lose(ms, 10), 10).finishLevel("MS.0.1", mistakes: 0, today: 6, now: 20)
        XCTAssertEqual(Hearts.now(again, 20), Hearts.max - 2)
        // The "read and get your hearts back" button is gone in both languages.
        XCTAssertEqual(L("journey_out_read", .english), "journey_out_read")
        XCTAssertEqual(L("journey_out_read", .dutch), "journey_out_read")
    }

    func testAPlayerWhoHadAFullThreeHeartsGetsFiveByThemselves() {
        // Saved under the old rules: 3 hearts, last change long ago.
        let old = GameState(hearts: 3, heartsSince: 0)
        XCTAssertEqual(Hearts.now(old, 100 * min), 5)
        // Saved just now: the two extra hearts come back one per 30 minutes.
        XCTAssertEqual(Hearts.now(old, 29 * min), 3)
        XCTAssertEqual(Hearts.now(old, 30 * min), 4)
        XCTAssertEqual(Hearts.now(old, 60 * min), 5)
    }

    func testBuyingAHeartInTheStoreSavesHeartsAndTalentsTogether() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("game-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = GameStore(file: file)
        store.finishLevel("GEN.1", mistakes: 0, wrongIds: []) // 25 talents
        for _ in 0..<Hearts.max { store.loseHeart() }
        XCTAssertEqual(store.heartsNow(), 0)
        XCTAssertTrue(store.buyHeart())
        XCTAssertEqual(store.heartsNow(), 1)
        XCTAssertEqual(store.state.talents, 5)
        XCTAssertFalse(store.buyHeart()) // 30 for the second, only 5 left
        let again = GameStore(file: file)
        XCTAssertEqual(again.heartsNow(), 1)
        XCTAssertEqual(again.state.talents, 5)
        XCTAssertEqual(again.state.heartsBoughtToday, 1)
        XCTAssertNotNil(again.state.clock)
    }

    func testStarsAndTalents() {
        XCTAssertEqual(Stars.of(0), 3); XCTAssertEqual(Stars.of(1), 2); XCTAssertEqual(Stars.of(4), 1)
        XCTAssertEqual(Talents.earned(0, 3), 25)
        XCTAssertEqual(Talents.earned(1, 3), 10)
        XCTAssertEqual(Talents.earned(3, 2), 0)
        let s = GameState().finishLevel("GEN.1", mistakes: 1, today: 100).finishLevel("GEN.1", mistakes: 0, today: 100)
        XCTAssertEqual(s.stars["GEN.1"], 3)
        XCTAssertEqual(s.talents, 25)
        XCTAssertEqual(s.levelsToday, 2)
        XCTAssertEqual(s.playedDays, [100])
    }

    func testTheLampBurnsAndASpareJarCoversOneMissedDay() {
        let wed = (0...6).map { 20000 + $0 }.first { Lamp.week($0) == Lamp.week($0 - 2) && Lamp.week($0) == Lamp.week($0 + 2) }!
        XCTAssertEqual(Lamp.state([wed - 2, wed - 1, wed], today: wed), Lamp.State(days: 3, dimmed: false, spareLeft: true, litToday: true))
        // Today not played yet: not a miss.
        XCTAssertEqual(Lamp.state([wed - 2, wed - 1], today: wed).days, 2)
        XCTAssertFalse(Lamp.state([wed - 2, wed - 1], today: wed).dimmed)
        // Yesterday missed: the spare jar keeps it burning, dimmed.
        let dim = Lamp.state([wed - 2], today: wed)
        XCTAssertEqual(dim.days, 1); XCTAssertTrue(dim.dimmed); XCTAssertFalse(dim.spareLeft)
        // Two days missed: out.
        XCTAssertEqual(Lamp.state([wed - 3], today: wed).days, 0)
        // A second gap in the same week is not covered.
        let sun = (0...6).map { 20000 + $0 }.first { Lamp.week($0) == Lamp.week($0 - 6) }!
        XCTAssertEqual(Lamp.state([sun - 2, sun - 4], today: sun).days, 1)
        // Gaps in two different weeks are each covered by that week's jar.
        XCTAssertEqual(Lamp.state([sun + 2, sun, sun - 2], today: sun + 2).days, 3)
        XCTAssertEqual(Lamp.state([], today: wed).days, 0)
        // 1 January 1970 was a Thursday: day 4 (Monday 5 January) starts the next week.
        XCTAssertEqual(Lamp.week(3), 0); XCTAssertEqual(Lamp.week(4), 1); XCTAssertEqual(Lamp.week(-4), -1)
    }

    func testMistakesComeBackAfterOneThreeAndSevenDays() {
        var m = Review.wrong([], "GEN.1#q2", 10)
        XCTAssertEqual(m.first?.due, 11)
        XCTAssertTrue(Review.due(m, 10).isEmpty)
        m = Review.right(m, "GEN.1#q2", 11); XCTAssertEqual(m.first?.due, 14)
        m = Review.right(m, "GEN.1#q2", 14); XCTAssertEqual(m.first?.due, 21)
        m = Review.right(m, "GEN.1#q2", 21); XCTAssertTrue(m.isEmpty)
        m = Review.wrong(Review.right(Review.wrong([], "x", 0), "x", 1), "x", 4)
        XCTAssertEqual(m.count, 1); XCTAssertEqual(m[0].box, 0); XCTAssertEqual(m[0].due, 5)
    }

    func testAChapterReadTodayFillsTheDailyGoal() {
        XCTAssertEqual(DailyGoal.done(GameState(), 10), 0)
        XCTAssertEqual(DailyGoal.done(GameState(), 10, readToday: true), 1)
        let played = GameState().finishLevel("GEN.1", mistakes: 0, today: 10)
        XCTAssertEqual(DailyGoal.done(played, 10), 1)
        XCTAssertEqual(DailyGoal.done(played, 11), 0)
    }

    func testTheStateIsKeptOnDiskAndAnOldDocumentStillReads() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("game-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = GameStore(file: file)
        store.finishLevel("GEN.1", mistakes: 2, wrongIds: ["GEN.1#q0", "GEN.1#tf1"])
        store.loseHeart()
        let again = GameStore(file: file)
        XCTAssertEqual(again.state.stars["GEN.1"], 1)
        XCTAssertEqual(again.state.mistakes.count, 2)
        XCTAssertEqual(again.heartsNow(), Hearts.max - 1)
        let old = try JSONDecoder().decode(GameState.self, from: Data(#"{"stars":{"GEN.1":3},"talents":25}"#.utf8))
        XCTAssertEqual(old.stars["GEN.1"], 3); XCTAssertEqual(old.hearts, Hearts.max); XCTAssertTrue(old.badges.isEmpty)
    }

    // MARK: The path per Church and language

    private func canon(_ tradition: Tradition, _ language: AppLanguage) -> [PathBook] {
        content.canon(tradition, language).map {
            PathBook(id: $0.id, testament: $0.testament, deuterocanonical: $0.deuterocanonical, chapters: $0.chapterCount(language))
        }
    }

    private let everyCanon: [(Tradition, AppLanguage)] = Tradition.allCases.flatMap { t in AppLanguage.allCases.map { (t, $0) } }

    func testThePathHoldsEveryChapterOfTheCanonOnce() {
        for (t, lang) in everyCanon {
            let c = canon(t, lang)
            XCTAssertGreaterThan(c.count, 60, "\(t) \(lang) canon read")
            let worlds = GamePath.worlds(c)
            XCTAssertEqual(worlds.count, 8)
            let ids = worlds.flatMap { w in w.levels.filter { !$0.milestone }.map(\.id) }
            XCTAssertEqual(ids.count, c.reduce(0) { $0 + $1.chapters }, "\(t) \(lang)")
            XCTAssertEqual(Set(ids).count, ids.count)
            XCTAssertTrue(worlds.allSatisfy { !$0.levels.isEmpty })
            XCTAssertEqual(ids.first, "GEN.1"); XCTAssertEqual(ids.last, "REV.22")
        }
    }

    func testOnlyBooksTheChurchReadsAppear() {
        let ids = { (t: Tradition, l: AppLanguage) in Set(GamePath.worlds(self.canon(t, l)).flatMap(\.levels).map(\.book)) }
        // The canon is the Church's own: what one Church reads and another does not shows only for the first.
        for (t, lang) in everyCanon {
            let books = Set(content.canon(t, lang).map(\.id))
            XCTAssertEqual(ids(t, lang).subtracting([""]), books, "\(t) \(lang)")
        }
        XCTAssertFalse(ids(.catholic, .dutch).contains("3MA"))
        XCTAssertFalse(ids(.catholic, .english).contains("3MA"))
        // The worlds follow salvation history: Genesis first, the Gospels in world 7, Acts opens world 8.
        let worlds = GamePath.worlds(canon(.easternOrthodox, .english))
        XCTAssertEqual(worlds[0].levels.first?.book, "GEN")
        XCTAssertEqual(worlds[1].levels.first?.book, "EXO")
        XCTAssertEqual(worlds[6].levels.first?.book, "MAT")
        XCTAssertEqual(worlds[7].levels.first?.book, "ACT")
    }

    func testEveryBookIsNamedInAWorld() {
        XCTAssertEqual(Set(content.books.map(\.id)).subtracting(GamePath.namedBooks), [])
    }

    func testLevelsOpenOneAfterTheOther() {
        let worlds = GamePath.worlds([PathBook(id: "GEN", testament: .OT, deuterocanonical: false, chapters: 3),
                                      PathBook(id: "MAT", testament: .NT, deuterocanonical: false, chapters: 2)])
        let gen = worlds[0]
        XCTAssertTrue(GamePath.unlocked(worlds, gen.levels[0], [:]))
        XCTAssertFalse(GamePath.unlocked(worlds, gen.levels[1], [:]))
        XCTAssertTrue(GamePath.unlocked(worlds, gen.levels[1], ["GEN.1": 1]))
        XCTAssertEqual(GamePath.current(gen, ["GEN.1": 2])?.id, "GEN.2")
        XCTAssertNil(GamePath.current(gen, ["GEN.1": 2, "GEN.2": 1, "GEN.3": 3]))
        XCTAssertEqual(GamePath.startWorld(worlds, [:]), 0)
    }

    // MARK: Strict progression: world by world, through the gates

    func testOnlyGenesisOneIsOpenAtTheStart() {
        for (t, lang) in everyCanon {
            let worlds = GamePath.worlds(canon(t, lang))
            let open = worlds.flatMap(\.levels).filter { GamePath.unlocked(worlds, $0, [:]) }
            XCTAssertEqual(open.map(\.id), ["GEN.1"], "\(t) \(lang)")
            XCTAssertTrue(GamePath.worldOpen(worlds, 0, [:]))
            for i in 1..<worlds.count { XCTAssertFalse(GamePath.worldOpen(worlds, i, [:]), "\(t) \(lang) world \(i)") }
            XCTAssertEqual(GamePath.currentStop(worlds, [:])?.id, "GEN.1")
        }
    }

    func testLockedWorldsAreHiddenFromTheTabs() {
        let worlds = GamePath.worlds(canon(.catholic, .english))
        // At the start only the first world is offered as a tab.
        XCTAssertEqual(GamePath.openWorlds(worlds, [:], shown: 0), [0])
        // With the first world walked, its gate opens and the second world appears; the rest stays hidden.
        let walked = Dictionary(uniqueKeysWithValues: worlds[0].levels.map { ($0.id, 1) })
        XCTAssertEqual(GamePath.openWorlds(worlds, walked, shown: 0), [0, 1])
        // Stars from before the gates keep a world open.
        XCTAssertEqual(GamePath.openWorlds(worlds, [worlds[6].levels[0].id: 2], shown: 0), [0, 6])
    }

    func testAWorldOpensOnlyWhenTheWorldBeforeIsFinished() {
        let worlds = GamePath.worlds(canon(.catholic, .english))
        let first = worlds[0].levels
        // Everything but the last stop of world 1: the gate stays shut, the next world locked.
        var almost: [String: Int] = [:]
        for l in first.dropLast() { almost[l.id] = 2 }
        XCTAssertFalse(GamePath.worldOpen(worlds, 1, almost))
        XCTAssertFalse(GamePath.unlocked(worlds, worlds[1].levels[0], almost))
        XCTAssertEqual(GamePath.startWorld(worlds, almost), 0)
        XCTAssertEqual(GamePath.currentStop(worlds, almost)?.id, first.last?.id)
        // The last stop (a milestone or a chapter) done: the gate opens, the next world starts at its first stop only.
        var done = almost
        done[first.last!.id] = 1
        XCTAssertTrue(GamePath.worldOpen(worlds, 1, done))
        XCTAssertTrue(GamePath.unlocked(worlds, worlds[1].levels[0], done))
        XCTAssertFalse(GamePath.unlocked(worlds, worlds[1].levels[1], done))
        XCTAssertFalse(GamePath.worldOpen(worlds, 2, done))
        XCTAssertEqual(GamePath.startWorld(worlds, done), 1)
        XCTAssertEqual(GamePath.currentStop(worlds, done)?.id, worlds[1].levels[0].id)
    }

    func testStarsEarnedBeforeTheGatesStayValid() {
        let worlds = GamePath.worlds(canon(.easternOrthodox, .dutch))
        let nt = worlds[6]
        let old = ["MAT.1": 3]
        XCTAssertTrue(GamePath.worldOpen(worlds, 6, old))
        XCTAssertTrue(GamePath.unlocked(worlds, nt.levels[0], old))
        XCTAssertTrue(GamePath.unlocked(worlds, nt.levels[1], old))
        XCTAssertFalse(GamePath.unlocked(worlds, nt.levels[2], old))
        XCTAssertFalse(GamePath.worldOpen(worlds, 7, old))
        XCTAssertFalse(GamePath.worldOpen(worlds, 1, old))
        XCTAssertEqual(GamePath.startWorld(worlds, old), 6)
        // A level with stars stays open whatever comes before it.
        XCTAssertTrue(GamePath.unlocked(worlds, worlds[3].levels[5], [worlds[3].levels[5].id: 1]))
    }

    func testEveryWorldAfterTheFirstHasAGateInBothLanguages() {
        let worlds = GamePath.worlds(canon(.catholic, .dutch))
        XCTAssertTrue(worlds[0].gate.en.isEmpty)
        for w in worlds.dropFirst() {
            XCTAssertTrue(w.gate.en.hasPrefix("Gate to"), "gate \(w.index) en")
            XCTAssertTrue(w.gate.nl.hasPrefix("Poort naar"), "gate \(w.index) nl")
        }
        XCTAssertEqual(worlds[1].gate.en, "Gate to the Exodus")
        XCTAssertEqual(worlds[1].gate.nl, "Poort naar de Uittocht")
        XCTAssertEqual(Set(worlds.dropFirst().map(\.gate.en)).count, worlds.count - 1)
    }

    func testAChapterLockHoldsOutsideThePathToo() {
        let worlds = GamePath.worlds(canon(.easternOrthodox, .english))
        // Still locked: "Play as a level" from the reader must not open it.
        XCTAssertFalse(GamePath.isOpen(worlds, "EXO.3", [:]))
        XCTAssertFalse(GamePath.isOpen(worlds, "GEN.2", [:]))
        XCTAssertFalse(GamePath.isOpen(worlds, "MS.0.1", [:]))
        // Open: the current stop, and the next one once the stop before it has stars.
        XCTAssertTrue(GamePath.isOpen(worlds, "GEN.1", [:]))
        XCTAssertTrue(GamePath.isOpen(worlds, "GEN.2", ["GEN.1": 1]))
        // Completed: always open again, to play for more stars.
        XCTAssertTrue(GamePath.isOpen(worlds, "PSA.23", ["PSA.23": 2]))
        // Not on the path (the review, an unknown id): no lock to keep.
        XCTAssertTrue(GamePath.isOpen(worlds, "XYZ.1", [:]))
        XCTAssertTrue(GamePath.isOpen(worlds, "", [:]))
        XCTAssertNil(GamePath.find(worlds, "XYZ.1"))
        XCTAssertEqual(GamePath.find(worlds, "EXO.3")?.id, "EXO.3")
    }

    func testTheChapterButtonOpensOnlyWhatTheJourneyHasReached() {
        let worlds = GamePath.worlds(canon(.catholic, .dutch))
        let stars = ["GEN.1": 3, "GEN.2": 1]
        XCTAssertTrue(GamePath.isOpen(worlds, "GEN.1", stars))
        XCTAssertTrue(GamePath.isOpen(worlds, "GEN.3", stars))
        XCTAssertFalse(GamePath.isOpen(worlds, "GEN.4", stars))
        XCTAssertFalse(GamePath.isOpen(worlds, "MAT.5", stars))
        XCTAssertEqual(GamePath.currentStop(worlds, stars)?.id, "GEN.3")
    }

    // MARK: The mist, compact worlds, milestones

    private func genesisWorlds() -> [World] {
        GamePath.worlds([PathBook(id: "GEN", testament: .OT, deuterocanonical: false, chapters: 50),
                         PathBook(id: "MAT", testament: .NT, deuterocanonical: false, chapters: 28)])
    }

    func testThePathShowsOnlyTheNextStopsAndHidesTheRest() {
        let gen = genesisWorlds()[0]
        XCTAssertEqual(GamePath.visible(gen, [:]).count, 1 + GamePath.ahead)
        var stars: [String: Int] = [:]
        for l in gen.levels.prefix(12) { stars[l.id] = 2 }
        let shown = GamePath.visible(gen, stars)
        XCTAssertEqual(shown.count, 12 + 1 + GamePath.ahead)
        XCTAssertEqual(shown[12], GamePath.current(gen, stars))
        XCTAssertLessThan(shown.count, gen.levels.count)
        // Near the end of a world nothing beyond the world is invented, and a finished world shows all its stops.
        var nearEnd: [String: Int] = [:]
        for l in gen.levels.dropLast(2) { nearEnd[l.id] = 1 }
        XCTAssertEqual(GamePath.visible(gen, nearEnd).count, gen.levels.count)
        var all: [String: Int] = [:]
        for l in gen.levels { all[l.id] = 3 }
        XCTAssertEqual(GamePath.visible(gen, all).count, gen.levels.count)
    }

    func testAFinishedLongWorldShowsOnlyItsLastStopsUntilAskedForMore() {
        let worlds = GamePath.worlds(canon(.catholic, .english))
        let long = worlds.max { $0.levels.count < $1.levels.count }!
        XCTAssertGreaterThan(long.levels.count, 200)
        var all: [String: Int] = [:]
        for l in long.levels { all[l.id] = 3 }
        let first = GamePath.firstShown(long, all, 0)
        XCTAssertEqual(first, long.levels.count - 1 - GamePath.keepBehind)
        XCTAssertEqual(GamePath.firstShown(long, all, 1), first - GamePath.page)
        XCTAssertEqual(GamePath.firstShown(long, all, 1000), 0)
        var half: [String: Int] = [:]
        for l in long.levels.prefix(100) { half[l.id] = 1 }
        XCTAssertEqual(GamePath.firstShown(long, half, 0), 100 - GamePath.keepBehind)
        XCTAssertEqual(GamePath.firstShown(long, [:], 0), 0)
    }

    func testEveryTenthStopIsAMilestoneOnTheNineChaptersBefore() {
        for (t, lang) in everyCanon {
            for w in GamePath.worlds(canon(t, lang)) {
                for (i, l) in w.levels.enumerated() {
                    XCTAssertEqual(l.milestone, (i + 1) % Milestones.every == 0, "\(t) \(lang) \(l.id)")
                    XCTAssertEqual(l.indexInWorld, i)
                    if l.milestone {
                        XCTAssertEqual(l.covers, w.levels[(i - 9)..<i].map(\.id))
                        XCTAssertTrue(Milestones.isMilestone(l.id))
                    }
                }
                let chapters = w.levels.filter { !$0.milestone }.count
                XCTAssertEqual(w.levels.filter(\.milestone).count, chapters / 9)
            }
        }
        let gen = genesisWorlds()[0]
        XCTAssertEqual(gen.levels[9].id, "MS.0.1")
        XCTAssertEqual(gen.levels[10].id, "GEN.10")
        XCTAssertEqual(gen.levels[19].id, "MS.0.2")
    }

    func testAMilestoneGivesASealExtraTalentsAndFullHeartsOnce() {
        let s0 = GameState(hearts: 1, heartsSince: 0)
        let s1 = s0.finishLevel("MS.0.1", mistakes: 1, today: 10, now: 99)
        XCTAssertEqual(s1.stars["MS.0.1"], 3)
        XCTAssertEqual(s1.talents, Talents.earned(0, 3) + Milestones.bonusTalents)
        XCTAssertEqual(s1.badges, ["MS.0.1"])
        XCTAssertEqual(s1.hearts, Hearts.max)
        let s2 = s1.finishLevel("MS.0.1", mistakes: 0, today: 11, now: 120)
        XCTAssertEqual(s2.talents, s1.talents)
        XCTAssertEqual(Stars.ofMilestone(3), 2); XCTAssertEqual(Stars.ofMilestone(4), 1)
        XCTAssertTrue(GameState().finishLevel("GEN.1", mistakes: 0, today: 10).badges.isEmpty)
    }

    // MARK: Difficulty and the questions

    func testTheDifficultyRisesAlongEachWorld() {
        XCTAssertEqual(Difficulty.tier(0), 1); XCTAssertEqual(Difficulty.tier(4), 1)
        XCTAssertEqual(Difficulty.tier(5), 2); XCTAssertEqual(Difficulty.tier(14), 2)
        XCTAssertEqual(Difficulty.tier(15), 3); XCTAssertEqual(Difficulty.tier(200), 3)
        let easy: Set<QuestionKind> = [.choice, .trueFalse, .fillIn]
        XCTAssertTrue(Difficulty.kinds(1).allSatisfy { easy.contains($0) })
        XCTAssertTrue(Difficulty.kinds(2).contains(.order))
        XCTAssertFalse(Difficulty.kinds(2).contains(.pairs))
        XCTAssertTrue(Set(Difficulty.kinds(3)).isSuperset(of: [.order, .pairs, .link]))
        // Every world starts gently again: the step counts chapters in the world.
        let worlds = genesisWorlds()
        XCTAssertEqual(worlds[6].levels.first?.step, 0)
        XCTAssertEqual(Difficulty.tier(worlds[6].levels[0].step), 1)
        XCTAssertEqual(Difficulty.tier(worlds[0].levels.first { $0.id == "GEN.20" }!.step), 3)
        XCTAssertEqual(Difficulty.tier(worlds[0].levels.first { $0.id == "GEN.6" }!.step), 2)
    }

    private func q(_ n: Int) -> QuizQuestion {
        QuizQuestion(q: L10n(en: "Q\(n)", nl: "V\(n)"), options: ["a", "b", "c", "d"].map { L10n(en: $0, nl: $0) }, answer: n % 4, explanation: nil)
    }

    private func short(_ n: Int) -> QuizQuestion {
        QuizQuestion(q: L10n(en: "Who \(n)?", nl: "Wie \(n)?"), options: ["A", "B", "C", "D"].map { L10n(en: "\($0)\(n)", nl: "\($0)\(n)") },
                     answer: n % 4, explanation: nil)
    }

    private func long(_ n: Int) -> QuizQuestion {
        QuizQuestion(q: L10n(en: "Q\(n)", nl: "V\(n)"),
                     options: (0..<4).map { L10n(en: "a very long answer that cannot be paired with anything \(n) \($0)",
                                                 nl: "een heel lang antwoord dat niet in een paar past \(n) \($0)") },
                     answer: 0, explanation: nil)
    }

    private let fill = [QuizQuestion(q: L10n(en: "fill", nl: "fill"), options: ["w", "x", "y", "z"].map { L10n(en: $0, nl: $0) }, answer: 2, explanation: nil)]

    func testALevelMixesWrittenQuestionsTrueFalseAndAMissingWord() {
        let labels = LevelBuilder.Labels(isTrue: "True", isFalse: "False")
        let level = LevelBuilder.build("GEN.1", written: (0..<6).map(q), fillIns: fill, .dutch, labels)
        XCTAssertEqual(level.count, 7)
        XCTAssertEqual(level.filter { $0.kind == .trueFalse }.count, 2)
        XCTAssertEqual(level.filter { $0.kind == .fillIn }.count, 1)
        // The same level is built the same way every time, so the review finds its questions again.
        let again = LevelBuilder.build("GEN.1", written: (0..<6).map(q), fillIns: fill, .dutch, labels)
        XCTAssertEqual(level, again)
        XCTAssertEqual(Set(level.map(\.id)).count, level.count)
        let tf = level.first { $0.kind == .trueFalse }!
        let source = q(Int(tf.id.components(separatedBy: "#tf")[1])!)
        XCTAssertEqual(tf.answer, tf.claim == source.options[source.answer].nl ? 0 : 1)
        XCTAssertTrue(level[0].prompt.hasPrefix("V"))
        XCTAssertEqual(level[0].levelId, "GEN.1")
        // Without written questions the level is made of missing words only.
        XCTAssertTrue(LevelBuilder.build("XYZ.1", written: [], fillIns: fill, .english, labels).allSatisfy { $0.kind == .fillIn })
        XCTAssertEqual(LevelBuilder.seed("GEN.1"), LevelBuilder.seed("GEN.1"))
        XCTAssertNotEqual(LevelBuilder.seed("GEN.1"), LevelBuilder.seed("GEN.2"))
    }

    private let order = GameQuestion(id: "GEN.20#o0", kind: .order, prompt: "order", options: ["b", "a", "c"], order: [1, 0, 2])
    private let link = GameQuestion(id: "GEN.20#l0", kind: .link, prompt: "link", options: ["x", "y", "z", "w"], answer: 2)
    private let versePairs = GameQuestion(id: "GEN.20#p1", kind: .pairs, prompt: "pairs", options: ["a …", "b …"],
                                          matches: ["… B", "… A"], pairs: [1, 0])

    func testHarderLevelsAskOrderPairsAndLinks() {
        var labels = LevelBuilder.Labels(isTrue: "True", isFalse: "False")
        labels.pairs = "Match"
        let m = LevelBuilder.Material(written: (0..<6).map(short), fillIns: fill, order: order, link: link, pairs: versePairs)
        let easy = LevelBuilder.build("GEN.2", m, tier: 1, .dutch, labels)
        XCTAssertTrue(easy.allSatisfy { [.choice, .trueFalse, .fillIn].contains($0.kind) })
        let mid = LevelBuilder.build("GEN.8", m, tier: 2, .dutch, labels)
        XCTAssertTrue(mid.contains { $0.kind == .order })
        XCTAssertFalse(mid.contains { $0.kind == .pairs || $0.kind == .link })
        let hard = LevelBuilder.build("GEN.20", m, tier: 3, .dutch, labels)
        XCTAssertEqual(hard.count, 7)
        XCTAssertEqual(Set(hard.map(\.id)).count, hard.count)
        let pairs = hard.first { $0.kind == .pairs }!
        XCTAssertEqual(pairs.id, "GEN.20#p0")
        XCTAssertTrue(pairs.isRight(pairs.pairs))
        XCTAssertFalse(pairs.isRight(pairs.pairs.reversed()))
        // The questions used for the pairs are not asked again.
        XCTAssertTrue(hard.filter { $0.kind == .choice }.allSatisfy { !pairs.options.contains($0.prompt) })
        XCTAssertTrue(hard.contains { $0.kind == .link })
        // Long written answers cannot be paired: the verse halves stand in.
        var longMaterial = m
        longMaterial.written = (0..<6).map(long)
        let longLevel = LevelBuilder.build("GEN.20", longMaterial, tier: 3, .dutch, labels)
        XCTAssertEqual(longLevel.first { $0.kind == .pairs }?.id, "GEN.20#p1")
        XCTAssertEqual(longLevel.count, 7)
    }

    private let lines = [
        "In the beginning God created the heavens and the earth, and the earth was without form",
        "And God said, Let there be light: and there was light in the whole wide world",
        "And God saw the light, that it was good: and God divided the light from the darkness",
        "And God called the light Day, and the darkness he called Night, and the evening came",
        "And God said, Let there be a firmament in the midst of the waters to divide them",
        "And God made the firmament, and divided the waters which were under the firmament",
        "And God called the firmament Heaven. And the evening and the morning were the second day",
        "And God said, Let the waters under the heaven be gathered together unto one place",
    ].enumerated().map { Puzzles.Line(label: "Genesis 1:\($0.offset + 1)", text: $0.element) }

    func testPuzzlesFromTheChapterCanBeSolved() {
        var r = SeededRandom(seed: 1)
        let verse = Puzzles.orderVerse("GEN.1", lines, "Order %1$@", &r)!
        XCTAssertEqual(verse.kind, .order)
        XCTAssertTrue(verse.prompt.hasPrefix("Order Genesis 1:"))
        XCTAssertTrue(verse.isRight(verse.order))
        XCTAssertFalse(verse.isRight(Array(verse.options.indices)))
        XCTAssertTrue(verse.isComplete(verse.order)); XCTAssertFalse(verse.isComplete(Array(verse.order.dropFirst())))
        let chapter = Puzzles.orderChapter("GEN.1", lines, "Order", &r)!
        XCTAssertEqual(chapter.options.count, 4)
        XCTAssertTrue(chapter.isRight(chapter.order))
        XCTAssertNil(Puzzles.orderChapter("GEN.1", Array(lines.prefix(5)), "Order", &r))
        let halves = Puzzles.verseHalves("GEN.1", lines, "Match", &r)!
        XCTAssertEqual(halves.options.count, 3)
        XCTAssertTrue(halves.isRight(halves.pairs))
        XCTAssertFalse(halves.isComplete([0, -1, 2]))
        for seed in 0..<20 {
            var s = SeededRandom(seed: UInt64(seed))
            XCTAssertNotEqual(Puzzles.shuffleAway([1, 2, 3], &s), [1, 2, 3])
        }
        XCTAssertEqual(Puzzles.short("one two three"), "one two three")
        XCTAssertEqual(Puzzles.short("a b c d e f g h i j k l, m n"), "a b c d e f g h i j k l …")
    }

    func testALinkIsTheHeadOfTheChaptersFirstPattern() {
        XCTAssertEqual(Puzzles.firstLink("The beloved son: Isaac is a figure of Christ (Mark 1:11; John 3:16). More follows.")?.head, "The beloved son")
        XCTAssertEqual(Puzzles.firstLink("A sentence without a colon about the ark (1 Peter 3:20). Then more.")?.head,
                       "A sentence without a colon about the ark")
        var r = SeededRandom(seed: 3)
        let q = Puzzles.link("GEN.22", "The beloved son: Isaac.",
                             ["Form and fullness: days.", "The second time: Abimelech.", "The flood: water.", "Babel: tongues."], "Which?", &r)!
        XCTAssertEqual(q.options[q.answer], "The beloved son")
        XCTAssertEqual(q.options.count, 4)
        XCTAssertNil(Puzzles.link("GEN.22", "The beloved son: Isaac.", ["Only one: x."], "Which?", &r))
    }

    func testAMilestoneMixesTwelveQuestionsAndKeepsTheirChapters() {
        var labels = LevelBuilder.Labels(isTrue: "True", isFalse: "False")
        labels.pairs = "Match"; labels.milestonePairs = "Chapters"; labels.milestoneOrder = "Order"; labels.milestoneWhich = "Which"
        let ids = (1...9).map { "GEN.\($0)" }
        var perLevel: [String: [GameQuestion]] = [:]
        for id in ids {
            let o = GameQuestion(id: "\(id)#o0", kind: .order, prompt: "order", options: ["b", "a", "c"], order: [1, 0, 2])
            perLevel[id] = LevelBuilder.build(id, LevelBuilder.Material(written: (0..<6).map(short), fillIns: fill, order: o), tier: 2, .dutch, labels)
        }
        let chapters = ids.enumerated().map { Puzzles.Chapter(levelId: $0.element, label: "Genesis \($0.offset + 1)",
                                                               title: "Title \($0.offset + 1)", summary: "Summary \($0.offset + 1)") }
        let ms = Puzzles.milestone("MS.0.1", chapters, perLevel, labels)
        XCTAssertEqual(ms.count, Milestones.questions)
        XCTAssertEqual(Set(ms.map(\.id)).count, ms.count)
        XCTAssertTrue(Set(ms.map(\.kind)).isSuperset(of: [.pairs, .order, .choice, .trueFalse]))
        // Questions from the chapters keep their own ids, so a wrong one comes back in that chapter's review.
        XCTAssertTrue(ms.filter { !$0.id.hasPrefix("MS.") }.allSatisfy { ids.contains($0.levelId) })
        let inOrder = ms.first { $0.id == "MS.0.1#m1" }!
        XCTAssertTrue(inOrder.isRight(inOrder.order))
        // Built again, the milestone asks the same questions.
        XCTAssertEqual(ms, Puzzles.milestone("MS.0.1", chapters, perLevel, labels))
    }

    func testLandscapesFollowTheStory() {
        let w = genesisWorlds()
        func zone(_ id: String) -> Zone { Zones.of(w.flatMap(\.levels).first { $0.id == id }!) }
        XCTAssertEqual(zone("GEN.1"), .eden); XCTAssertEqual(zone("GEN.5"), .eden)
        XCTAssertEqual(zone("GEN.6"), .flood); XCTAssertEqual(zone("MS.0.1"), .flood)
        XCTAssertEqual(zone("GEN.11"), .babel); XCTAssertEqual(zone("GEN.22"), .babel)
        XCTAssertEqual(zone("GEN.37"), .egypt); XCTAssertEqual(zone("MAT.5"), .galilee)
        XCTAssertEqual(Zones.of("EXO", 14, 1), .egypt); XCTAssertEqual(Zones.of("1SA", 17, 3), .land)
        XCTAssertEqual(Zones.of("DAN", 6, 4), .exile); XCTAssertEqual(Zones.of("ACT", 27, 7), .church)
        // Every tradition's path passes through all eight landscapes.
        for (t, lang) in everyCanon {
            XCTAssertEqual(Set(GamePath.worlds(canon(t, lang)).flatMap(\.levels).map(Zones.of)), Set(Zone.allCases), "\(t) \(lang)")
        }
        // Each landscape has its landmarks and figures.
        for zone in Zone.allCases {
            XCTAssertEqual(propsOf(zone).count, 4)
            XCTAssertFalse(figuresOf(zone, "GEN").isEmpty)
        }
        // Every medallion figure (the portraits and the tree of life) stands in some landscape; the players and the guide do not.
        XCTAssertEqual(Set(Zone.allCases.flatMap { figuresOf($0, "GEN") + figuresOf($0, "EXO") }),
                       Set(Figures.all.filter { $0.role == .portrait || $0.role == .symbol }))
    }

    func testARealLevelIsBuiltTheSameWayTwice() async {
        let journey = JourneyContent(content: content, bible: BibleRepository())
        let worlds = GamePath.worlds(canon(.easternOrthodox, .english))
        let a = await journey.level("GEN.1", worlds: worlds, .english)
        let b = await journey.level("GEN.1", worlds: worlds, .english)
        XCTAssertFalse(a.isEmpty)
        XCTAssertEqual(a, b)
        let hard = await journey.level("GEN.22", worlds: worlds, .dutch)
        XCTAssertTrue(hard.contains { $0.kind == .order })
        let ms = await journey.level("MS.0.1", worlds: worlds, .english)
        XCTAssertFalse(ms.isEmpty)
        XCTAssertLessThanOrEqual(ms.count, Milestones.questions)
    }

    // MARK: One quiz per chapter: the level is the chapter quiz

    func testAFinishedLevelIsRecordedAsTheChapterQuiz() {
        let r = ChapterQuizSync.of("GEN.1", mistakes: 1, total: 7, stars: Stars.of("GEN.1", 1))!
        XCTAssertEqual(r.key, "chapter:GEN.1")
        XCTAssertEqual(r.score, 6); XCTAssertEqual(r.total, 7); XCTAssertTrue(r.passed)
        XCTAssertEqual(ChapterQuizSync.of("PSA.23", mistakes: 9, total: 7, stars: 1)?.score, 0)
        XCTAssertNil(ChapterQuizSync.of("MS.0.1", mistakes: 0, total: 12, stars: 3))
        XCTAssertNil(ChapterQuizSync.of("", mistakes: 0, total: 5, stars: 3))
        XCTAssertNil(ChapterQuizSync.of("GEN.1", mistakes: 0, total: 7, stars: 0))
        XCTAssertNil(ChapterQuizSync.of("GEN.1", mistakes: 0, total: 0, stars: 3))
    }

    func testABetterSavedQuizResultIsKept() {
        let r = ChapterQuizSync.Result(key: "chapter:GEN.1", score: 5, total: 7, passed: true)
        XCTAssertTrue(ChapterQuizSync.replaces(r, oldScore: nil, oldTotal: nil, oldPassed: nil))
        XCTAssertTrue(ChapterQuizSync.replaces(r, oldScore: 6, oldTotal: 6, oldPassed: false))
        XCTAssertTrue(ChapterQuizSync.replaces(r, oldScore: 3, oldTotal: 6, oldPassed: true))
        XCTAssertFalse(ChapterQuizSync.replaces(r, oldScore: 6, oldTotal: 6, oldPassed: true))
        XCTAssertFalse(ChapterQuizSync.replaces(r, oldScore: 5, oldTotal: 7, oldPassed: true))
    }

    func testTheProgressStoreFollowsTheJourney() {
        let progress = ProgressStore(file: nil)
        // A first level: saved as the chapter quiz, passed, so plans and stats see it.
        progress.syncChapterQuiz(ChapterQuizSync.of("GEN.1", mistakes: 2, total: 7, stars: 1)!, title: "Genesis 1")
        XCTAssertEqual(progress.quizResult("chapter:GEN.1")?.score, 5)
        XCTAssertTrue(progress.quizPassed("chapter:GEN.1"))
        // Played better: the result goes up.
        progress.syncChapterQuiz(ChapterQuizSync.of("GEN.1", mistakes: 0, total: 7, stars: 3)!, title: "Genesis 1")
        XCTAssertEqual(progress.quizResult("chapter:GEN.1")?.score, 7)
        // Played worse later: the better result stays.
        progress.syncChapterQuiz(ChapterQuizSync.of("GEN.1", mistakes: 3, total: 7, stars: 1)!, title: "Genesis 1")
        XCTAssertEqual(progress.quizResult("chapter:GEN.1")?.score, 7)
        // A quiz passed before with a better share is not overwritten.
        progress.saveQuizResult("chapter:EXO.1", score: 6, total: 6, passed: true)
        progress.syncChapterQuiz(ChapterQuizSync.of("EXO.1", mistakes: 1, total: 7, stars: 2)!, title: "Exodus 1")
        XCTAssertEqual(progress.quizResult("chapter:EXO.1")?.total, 6)
    }

    // MARK: Texts

    func testEveryJourneyTextIsThereInBothLanguages() {
        func table(_ name: String) -> [String: Any] {
            let data = ContentFiles.data("strings/\(name).json")!
            return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        }
        let en = table("en"), nl = table("nl")
        let enKeys = Set(en.keys.filter { $0.hasPrefix("journey_") })
        let nlKeys = Set(nl.keys.filter { $0.hasPrefix("journey_") })
        XCTAssertGreaterThan(enKeys.count, 100)
        XCTAssertEqual(enKeys, nlKeys)
        for key in enKeys {
            XCTAssertFalse((en[key] as? String ?? "").isEmpty, key)
            XCTAssertFalse((nl[key] as? String ?? "").isEmpty, key)
        }
        // The keys the screens ask for by name.
        let used = ["journey_read_chapter_btn", "journey_already_read", "journey_start", "journey_reread",
                    "journey_level_locked_title", "journey_level_locked_text", "journey_go_current", "journey_gate_locked",
                    "journey_gate_open", "journey_gate_enter", "journey_show_earlier", "journey_mist",
                    "journey_goal", "journey_goal_todo", "journey_goal_done", "journey_lamp_days#one", "journey_lamp_days#other",
                    "journey_review_due#one", "journey_out_practise#other", "journey_stars#other"]
            + QuestionKind.allCases.map(\.labelKey) + Figures.all.map { figureNameKey($0.id) } + Zone.allCases.map(zoneNameKey)
        for key in used {
            XCTAssertNotNil(en[key], key)
            XCTAssertNotNil(nl[key], key)
        }
        // The reader's "Play as a level" button and the locked-world note are gone with Android d494015.
        XCTAssertNil(en["journey_play_level"])
        XCTAssertNil(en["journey_world_locked"])
        XCTAssertEqual(L("journey_read_chapter_btn", .dutch), "Lees hoofdstuk")
        XCTAssertEqual(L("journey_already_read", .dutch), "Al gelezen, start vragen")
        XCTAssertEqual(L("journey_level_locked_title", .dutch), "Dit hoofdstuk komt later")
        XCTAssertEqual(L("journey_read_chapter", .english, "Genesis 1"), "Read Genesis 1")
    }
}
