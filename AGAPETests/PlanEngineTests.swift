import XCTest
@testable import AGAPE

/** The reading plans: plans.json decodes with its new fields, and the week, book and pace helpers match Android's. */
final class PlanEngineTests: XCTestCase {
    private let content = ContentRepository()

    private let canon = [
        CanonBook(id: "GEN", testament: .OT, chapters: 50),
        CanonBook(id: "TOB", testament: .OT, chapters: 14),
        CanonBook(id: "MRK", testament: .NT, chapters: 16),
        CanonBook(id: "JHN", testament: .NT, chapters: 21),
    ]

    private func plan(_ type: PlanGenerator.Kind, books: [String]? = nil, days: Int? = nil, locked: Bool = false, tracks: [PlanTrack]? = nil) -> PlanDefinition {
        PlanDefinition(id: "t", category: .FULL, locked: locked, title: L10n(en: "T", nl: "T"), description: L10n(en: "", nl: ""),
                       generator: PlanGenerator(type: type, books: books, testament: nil, days: days, fixedDays: nil, tracks: tracks))
    }

    func testEveryPlanDecodesWithABilingualDailyPace() {
        XCTAssertEqual(content.plans.count, 17)
        for p in content.plans {
            let pace = p.dailyPace
            XCTAssertNotNil(pace, "\(p.id) has no dailyPace")
            XCTAssertFalse(pace?[.english].isEmpty ?? true, p.id)
            XCTAssertFalse(pace?[.dutch].isEmpty ?? true, p.id)
        }
        XCTAssertEqual(content.plan("mark")?.dailyPace?[.dutch], "1 hoofdstuk per dag")
    }

    func testThematicCategoryName() {
        XCTAssertEqual(L(PlanCategory.OT_NT.nameKey, .english), "Thematic")
        XCTAssertEqual(L(PlanCategory.OT_NT.nameKey, .dutch), "Thematisch")
    }

    func testNewPlanStringsInBothLanguages() {
        let keys = ["plans_all", "plan_read_today", "plans_badge_quiz", "plan_locked_explain", "plan_next_reading", "plan_week",
                    "plan_days_range", "plan_days_range_from", "plan_on_track", "plan_read_day", "plans_paused", "plan_resume",
                    "plan_paused_hint", "plan_started_on", "plan_behind#one", "plan_ahead#other", "plan_days_left#other",
                    "plan_scope_canon_eo", "plan_scope_canon_oo", "plan_scope_canon_ca",
                    "plan_scope_councils_eo", "plan_scope_councils_oo", "plan_scope_councils_ca"]
        for key in keys {
            XCTAssertNotEqual(L(key, .english), key, key)
            XCTAssertNotEqual(L(key, .dutch), key, key)
        }
        XCTAssertEqual(L("plan_next_reading", .dutch), "Volgende lezing")
        XCTAssertEqual(L("plan_next_reading", .english), "Next reading")
    }

    func testEveryPlanHasDaysForEveryChurchAndLanguage() {
        for tradition in Tradition.allCases {
            for language in AppLanguage.allCases {
                for p in content.plans {
                    let days = content.planDays(p, tradition, language)
                    XCTAssertFalse(days.isEmpty, "\(p.id) \(tradition) \(language)")
                    XCTAssertEqual(days.map(\.number), Array(1...days.count), p.id)
                    XCTAssertNotNil(content.planCover(p.id), p.id)
                }
            }
        }
    }

    func testCanonAndCouncilLinesFollowTheChurch() throws {
        let bible = try XCTUnwrap(content.plan("bible-1y"))
        let councils = try XCTUnwrap(content.plan("councils"))
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .catholic, .english)), 73)
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .orientalOrthodox, .english)), 74)
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .easternOrthodox, .english)), 78)
        XCTAssertEqual(content.planDays(councils, .easternOrthodox, .english).count, 7)
        XCTAssertEqual(content.planDays(councils, .orientalOrthodox, .english).count, 3)
        XCTAssertEqual(content.planDays(councils, .catholic, .english).count, 21)
        XCTAssertEqual(L("plan_scope_canon_ca", .dutch, 73), "Leest de 73 boeken van de katholieke canon")
    }

    func testBookStartsMarkWhereEachBookFirstAppears() {
        let days = PlanEngine.days(plan(.CANON, days: 30), canon: canon, councils: [])
        let starts = PlanEngine.bookStarts(days)
        XCTAssertEqual(starts[1], ["GEN"])
        XCTAssertEqual(starts.keys.sorted().flatMap { starts[$0]! }, ["GEN", "TOB", "MRK", "JHN"])
    }

    func testFirstReadingNamesTheWeek() {
        let days = PlanEngine.days(plan(.BOOKS, books: ["MRK"], days: 16), canon: canon, councils: [])
        let weeks = PlanEngine.weeks(days.count)
        XCTAssertEqual(weeks, [1...7, 8...14, 15...16])
        XCTAssertEqual(PlanEngine.firstReading(days, weeks[1])?.chapter, 8)
        XCTAssertNil(PlanEngine.firstReading(days, 40...46))
        XCTAssertEqual(PlanEngine.weekOf(1), 0)
        XCTAssertEqual(PlanEngine.weekOf(8), 1)
    }

    func testBookCountFoldsTheAdditionsIntoTheirBook() {
        let withAdditions = canon + [CanonBook(id: "EST", testament: .OT, chapters: 10), CanonBook(id: "ESG", testament: .OT, chapters: 7),
                                     CanonBook(id: "SUS", testament: .OT, chapters: 1)]
        let days = PlanEngine.days(plan(.CANON, days: 50), canon: withAdditions, councils: [])
        XCTAssertEqual(PlanEngine.bookCount(days), 5)
    }

    func testOnlyChapterPlansAreGenerated() {
        XCTAssertTrue(PlanEngine.isGenerated(plan(.CANON, days: 3)))
        XCTAssertTrue(PlanEngine.isGenerated(plan(.TRACKS, days: 3)))
        XCTAssertFalse(PlanEngine.isGenerated(plan(.COUNCILS)))
        XCTAssertFalse(PlanEngine.isGenerated(plan(.FIXED)))
    }

    private func chaptersOf(_ days: [PlanDay]) -> [(String, Int)] {
        days.flatMap { d in d.readings.flatMap { p in (p.chapter...p.endChapter).map { (p.book, $0) } } }
    }

    func testTracksAppendUnlistedCanonBooksAndSkipMissingOnes() {
        let mini = [
            CanonBook(id: "GEN", testament: .OT, chapters: 2),
            CanonBook(id: "EXO", testament: .OT, chapters: 2),
            CanonBook(id: "PSA", testament: .OT, chapters: 3),
            CanonBook(id: "JHN", testament: .NT, chapters: 2),
            CanonBook(id: "REV", testament: .NT, chapters: 2),
        ]
        let days = PlanEngine.days(plan(.TRACKS, days: 5, tracks: [
            PlanTrack(remainder: "OT"),
            PlanTrack(books: ["PSA", "PS2"]),
            PlanTrack(books: ["JHN", "HEB"], remainder: "NT"),
        ]), canon: mini, councils: [])
        XCTAssertEqual(days.count, 5)
        let got = Set(chaptersOf(days).map { "\($0.0).\($0.1)" })
        let expected = Set(["GEN.1", "GEN.2", "EXO.1", "EXO.2", "PSA.1", "PSA.2", "PSA.3", "JHN.1", "JHN.2", "REV.1", "REV.2"])
        XCTAssertEqual(got, expected)
        XCTAssertEqual(chaptersOf(days).count, expected.count)
        let day1 = Set(chaptersOf([days[0]]).map { "\($0.0).\($0.1)" })
        XCTAssertTrue(day1.contains("GEN.1"))
        XCTAssertTrue(day1.contains("PSA.1"))
        XCTAssertTrue(day1.contains("JHN.1"))
        let spine = PlanEngine.spineBooks(plan(.TRACKS, days: 5, tracks: [
            PlanTrack(remainder: "OT"),
            PlanTrack(books: ["PSA", "PS2"]),
            PlanTrack(books: ["JHN", "HEB"], remainder: "NT"),
        ]), mini)
        XCTAssertEqual(spine, Set(["GEN", "EXO"]))
        let starts = PlanEngine.bookStarts(days, spine: spine)
        XCTAssertEqual(starts[1], ["GEN"])
        XCTAssertFalse(starts.values.flatMap { $0 }.contains { ["PSA", "JHN", "REV"].contains($0) })
    }

    func testWholeBibleTracksCoverEveryCanonOnce() throws {
        for id in ["bible-1y", "bible-2y"] {
            let plan = try XCTUnwrap(content.plan(id))
            let expectedDays = id == "bible-1y" ? 365 : 730
            for tradition in Tradition.allCases {
                for language in AppLanguage.allCases {
                    let days = content.planDays(plan, tradition, language)
                    let where_ = "\(id) \(tradition) \(language)"
                    XCTAssertEqual(days.count, expectedDays, where_)
                    XCTAssertFalse(days.contains { $0.readings.isEmpty }, "\(where_) empty day")
                    let canon = content.canon(tradition, language)
                    let expected = Set(canon.filter { $0.chapterCount(language) > 0 }.flatMap { b in
                        (1...b.chapterCount(language)).map { "\(b.id).\($0)" }
                    })
                    let got = chaptersOf(days)
                    XCTAssertEqual(Set(got.map { "\($0.0).\($0.1)" }), expected, "\(where_) missing or extra")
                    XCTAssertEqual(got.count, expected.count, "\(where_) duplicates")
                    let day1 = Set(chaptersOf([days[0]]).map { "\($0.0).\($0.1)" })
                    XCTAssertTrue(day1.contains("GEN.1"), "\(where_) day 1 GEN 1")
                    XCTAssertTrue(day1.contains("PSA.1"), "\(where_) day 1 PSA 1")
                    XCTAssertTrue(day1.contains("JHN.1"), "\(where_) day 1 JHN 1")
                    let levDays = Set(days.filter { $0.readings.contains { $0.book == "LEV" } }.map(\.number))
                    let hebDays = Set(days.filter { $0.readings.contains { $0.book == "HEB" } }.map(\.number))
                    XCTAssertFalse(levDays.intersection(hebDays).isEmpty, "\(where_) Leviticus and Hebrews should overlap (LEV=\(levDays) HEB=\(hebDays))")
                    let revDays = days.filter { $0.readings.contains { $0.book == "REV" } }.map(\.number)
                    XCTAssertEqual(revDays.last, expectedDays, "\(where_) Revelation should finish on the last day (\(revDays))")
                }
            }
        }
    }

    func testPace() {
        let start = CivilDate(2026, 12, 1).date
        func on(_ day: Int) -> Date { Calendar.current.date(byAdding: .day, value: day - 1, to: start)! }
        // The first day, nothing read yet: not behind.
        XCTAssertEqual(PlanEngine.pace(startedOn: start, today: on(1), completed: 0, totalDays: 30), 0)
        XCTAssertEqual(PlanEngine.pace(startedOn: start, today: on(1), completed: 1, totalDays: 30), 0)
        XCTAssertEqual(PlanEngine.pace(startedOn: start, today: on(1), completed: 3, totalDays: 30), 2)
        // Day five with two read: two days behind (today's day is not owed yet).
        XCTAssertEqual(PlanEngine.pace(startedOn: start, today: on(5), completed: 2, totalDays: 30), -2)
        // After the plan's last day there is no grace day.
        XCTAssertEqual(PlanEngine.pace(startedOn: start, today: on(12), completed: 8, totalDays: 10), -2)
    }
}
