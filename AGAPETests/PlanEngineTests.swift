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

    private func plan(_ type: PlanGenerator.Kind, books: [String]? = nil, days: Int? = nil, locked: Bool = false) -> PlanDefinition {
        PlanDefinition(id: "t", category: .FULL, locked: locked, title: L10n(en: "T", nl: "T"), description: L10n(en: "", nl: ""),
                       generator: PlanGenerator(type: type, books: books, testament: nil, days: days, fixedDays: nil))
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
        // Psalm 151 is a chapter of Psalms now (Android #295), not a book of its own.
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .catholic, .english)), 73)
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .orientalOrthodox, .english)), 73)
        XCTAssertEqual(PlanEngine.bookCount(content.planDays(bible, .easternOrthodox, .english)), 77)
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
        XCTAssertFalse(PlanEngine.isGenerated(plan(.COUNCILS)))
        XCTAssertFalse(PlanEngine.isGenerated(plan(.FIXED)))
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

    // MARK: - Chronological (SEQUENCE) and parallel (PAIRED) plans, as on Android v3/round20

    /** The chapters a plan's days read, in order, as "BOOK chapter". */
    private func chapters(_ days: [PlanDay]) -> [String] {
        days.flatMap(\.readings).flatMap { p in (p.chapter...p.endChapter).map { "\(p.book) \($0)" } }
    }

    func testChronologicalHas365DaysAndEveryCanonChapterOnceForEveryChurch() throws {
        let chronological = try XCTUnwrap(content.plan("chronological"))
        XCTAssertEqual(chronological.generator.type, .SEQUENCE)
        for tradition in Tradition.allCases {
            for language in AppLanguage.allCases {
                let days = content.planDays(chronological, tradition, language)
                XCTAssertEqual(days.count, 365, "\(tradition) \(language)")
                XCTAssertFalse(days.contains { $0.readings.isEmpty }, "\(tradition) \(language) has an empty day")
                let read = chapters(days)
                let canon = content.canon(tradition, language).flatMap { b in (0..<b.chapterCount(language)).map { "\(b.id) \($0 + 1)" } }
                XCTAssertEqual(read.count, canon.count, "\(tradition) \(language): a chapter is read twice or missing")
                XCTAssertEqual(Set(read), Set(canon), "\(tradition) \(language)")
            }
        }
    }

    func testParallelPlansReadEveryCanonChapterOnceAndCarryTheirNotes() throws {
        for (id, length) in [("bible-1y", 365), ("bible-2y", 730)] {
            let plan = try XCTUnwrap(content.plan(id))
            XCTAssertEqual(plan.generator.type, .PAIRED)
            XCTAssertEqual(plan.generator.pairs?.count, 8)
            for pair in plan.generator.pairs ?? [] {
                XCTAssertFalse(pair.note?[.english].isEmpty ?? true, id)
                XCTAssertFalse(pair.note?[.dutch].isEmpty ?? true, id)
            }
            for tradition in Tradition.allCases {
                for language in AppLanguage.allCases {
                    let days = content.planDays(plan, tradition, language)
                    XCTAssertEqual(days.count, length, "\(id) \(tradition) \(language)")
                    XCTAssertFalse(days.contains { $0.readings.isEmpty }, "\(id) \(tradition) \(language) has an empty day")
                    let read = chapters(days)
                    let canon = content.canon(tradition, language).flatMap { b in (0..<b.chapterCount(language)).map { "\(b.id) \($0 + 1)" } }
                    XCTAssertEqual(read.count, canon.count, "\(id) \(tradition) \(language)")
                    XCTAssertEqual(Set(read), Set(canon), "\(id) \(tradition) \(language)")
                    XCTAssertEqual(days.filter { $0.note != nil }.count, 8, "\(id) \(tradition) \(language)")
                }
            }
        }
    }

    /** Days of the three whole-Bible plans as Android builds them (tools/verify_plans.py mirrors PlanEngine.kt). */
    private struct Golden {
        let plan: String
        let tradition: Tradition
        let language: AppLanguage
        let pairingStarts: [Int]
        let readings: [Int: String]

        init(_ plan: String, _ tradition: Tradition, _ language: AppLanguage, _ pairingStarts: [Int], _ readings: [Int: String]) {
            self.plan = plan
            self.tradition = tradition
            self.language = language
            self.pairingStarts = pairingStarts
            self.readings = readings
        }
    }

    private let golden: [Golden] = [
        Golden("chronological", .easternOrthodox, .english, [], [1: "GEN 1-3", 60: "DEU 26-29", 183: "ISA 31-33", 365: "REV 19-22"]),
        Golden("chronological", .easternOrthodox, .dutch, [], [1: "GEN 1-3", 60: "DEU 24-27", 183: "ISA 26-28", 365: "REV 19-22"]),
        Golden("chronological", .orientalOrthodox, .english, [], [1: "GEN 1-3", 60: "DEU 20-23", 183: "ISA 13-16", 365: "REV 19-22"]),
        Golden("chronological", .orientalOrthodox, .dutch, [], [1: "GEN 1-3", 60: "DEU 22-24", 183: "ISA 17-20", 365: "REV 19-22"]),
        Golden("chronological", .catholic, .english, [], [1: "GEN 1-3", 60: "DEU 20-23", 183: "ISA 14-16", 365: "REV 19-22"]),
        Golden("chronological", .catholic, .dutch, [], [1: "GEN 1-3", 60: "DEU 21-24", 183: "ISA 18-20", 365: "REV 19-22"]),
        Golden("bible-1y", .easternOrthodox, .english, [1, 19, 41, 79, 151, 187, 240, 288], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 23-25 + 1CO 16", 183: "4MA 5-8", 365: "MAL 2-4"]),
        Golden("bible-1y", .easternOrthodox, .dutch, [1, 20, 41, 80, 152, 186, 239, 288], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 22-23", 183: "2MA 13-15 + 3MA 1", 365: "MAL 2-4"]),
        Golden("bible-1y", .orientalOrthodox, .english, [1, 20, 42, 82, 155, 183, 236, 286], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 17-19", 183: "PSA 1-3 + ROM 1", 365: "MAL 2-4"]),
        Golden("bible-1y", .orientalOrthodox, .dutch, [1, 20, 42, 81, 154, 184, 237, 287], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 19-21 + 1CO 15", 183: "2MA 13-15", 365: "MAL 2-4"]),
        Golden("bible-1y", .catholic, .english, [1, 20, 42, 82, 155, 183, 236, 286], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 17-19", 183: "PSA 1-3 + ROM 1", 365: "MAL 2-4"]),
        Golden("bible-1y", .catholic, .dutch, [1, 20, 42, 81, 154, 184, 237, 287], [1: "GEN 1-3 + JHN 1-2", 60: "DEU 19-21 + 1CO 15", 183: "2MA 13-15", 365: "MAL 2-4"]),
        Golden("bible-2y", .easternOrthodox, .english, [1, 38, 81, 158, 301, 374, 479, 576], [1: "GEN 1-2 + JHN 1", 60: "EXO 36", 183: "1SA 27-28 + MAT 18", 730: "MAL 4"]),
        Golden("bible-2y", .easternOrthodox, .dutch, [1, 39, 82, 160, 303, 371, 477, 575], [1: "GEN 1-2 + JHN 1", 60: "EXO 34-35", 183: "1SA 25 + MAT 17", 730: "MAL 4"]),
        Golden("bible-2y", .orientalOrthodox, .english, [1, 39, 83, 163, 309, 365, 472, 572], [1: "GEN 1-2 + JHN 1", 60: "EXO 33-34", 183: "1SA 21", 730: "MAL 4"]),
        Golden("bible-2y", .orientalOrthodox, .dutch, [1, 39, 83, 162, 307, 367, 473, 573], [1: "GEN 1-2 + JHN 1", 60: "EXO 33-34", 183: "1SA 22 + MAT 15", 730: "MAL 4"]),
        Golden("bible-2y", .catholic, .english, [1, 40, 84, 163, 309, 366, 472, 572], [1: "GEN 1-2 + JHN 1", 60: "EXO 32 + HEB 7", 183: "1SA 21", 730: "MAL 4"]),
        Golden("bible-2y", .catholic, .dutch, [1, 39, 83, 162, 308, 367, 473, 573], [1: "GEN 1-2 + JHN 1", 60: "EXO 33-34", 183: "1SA 22 + MAT 15", 730: "MAL 4"]),
    ]

    func testWholeBiblePlansMatchAndroidForEveryChurchAndLanguage() throws {
        for row in golden {
            let plan = try XCTUnwrap(content.plan(row.plan))
            let days = content.planDays(plan, row.tradition, row.language)
            let label = "\(row.plan) \(row.tradition) \(row.language)"
            XCTAssertEqual(days.filter { $0.note != nil }.map(\.number), row.pairingStarts, label)
            for (day, text) in row.readings {
                let readings = days.first { $0.number == day }?.readings.map(\.description).joined(separator: " + ")
                XCTAssertEqual(readings, text, "\(label) day \(day)")
            }
        }
    }

    func testSequenceReadsUnlistedChaptersAfterTheChapterBefore() {
        let books = [CanonBook(id: "GEN", testament: .OT, chapters: 5), CanonBook(id: "PSA", testament: .OT, chapters: 4),
                     CanonBook(id: "TOB", testament: .OT, chapters: 2)]
        let order = PlanEngine.sequence(["GEN 1-2", "PSA 2", "GEN 4-5", "PSA 9"], books).map { "\($0.book) \($0.chapter)" }
        // GEN 3 follows GEN 2; PSA 1 comes before PSA 2; PSA 3-4 after PSA 2; TOB, never named, at the end.
        XCTAssertEqual(order, ["GEN 1", "GEN 2", "GEN 3", "PSA 1", "PSA 2", "PSA 3", "PSA 4", "GEN 4", "GEN 5", "TOB 1", "TOB 2"])
    }

    func testPairedRunsBothPartsSideBySideAndNotesTheirFirstDay() {
        let note = L10n(en: "Why", nl: "Waarom")
        let pairs = [PlanPair(first: ["GEN"], second: ["JHN"], note: note), PlanPair(first: ["TOB"], second: ["MRK"], note: nil)]
        let days = PlanEngine.paired(pairs, canon, 20)
        XCTAssertEqual(days.count, 20)
        XCTAssertEqual(days.first?.readings.map(\.book), ["GEN", "JHN"])
        XCTAssertEqual(days.first?.note, note)
        XCTAssertEqual(days.filter { $0.note != nil }.count, 1)
        XCTAssertEqual(PlanEngine.pairingNote(days, 5), note)
        XCTAssertEqual(chapters(days).count, 101)
        XCTAssertEqual(Set(chapters(days)).count, 101)
    }

    func testPairingNoteShowsWhileItsPairingRuns() throws {
        let plan = try XCTUnwrap(content.plan("bible-1y"))
        let days = content.planDays(plan, .easternOrthodox, .dutch)
        let genesis = try XCTUnwrap(days.first?.note)
        XCTAssertTrue(genesis[.dutch].hasPrefix("Genesis en Johannes"))
        XCTAssertEqual(PlanEngine.pairingNote(days, 10), genesis)
        XCTAssertNotEqual(PlanEngine.pairingNote(days, 300), genesis)
        XCTAssertTrue(PlanEngine.pairingNote(days, 300)?[.english].contains("new heaven") ?? false)
        XCTAssertNil(PlanEngine.pairingNote(content.planDays(try XCTUnwrap(content.plan("chronological")), .catholic, .english), 10))
    }

    func testReminderStringsInBothLanguages() {
        for key in ["plan_pairing_why", "plan_reminder", "plan_reminder_hint", "plan_reminder_on", "plan_reminder_change_time",
                    "plan_reminder_time", "plan_reminder_denied", "notif_plan_title", "notif_plan_text"] {
            XCTAssertNotEqual(L(key, .english), key, key)
            XCTAssertNotEqual(L(key, .dutch), key, key)
        }
        XCTAssertEqual(L("plan_pairing_why", .dutch), "Waarom deze combinatie?")
        XCTAssertEqual(L("plan_reminder", .english), "Daily reminder")
        XCTAssertEqual(L("plan_reminder", .dutch), "Dagelijkse herinnering")
        XCTAssertEqual(L("notif_plan_text", .dutch, 3, "De hele Bijbel in één jaar"), "Dag 3 van De hele Bijbel in één jaar")
    }
}
