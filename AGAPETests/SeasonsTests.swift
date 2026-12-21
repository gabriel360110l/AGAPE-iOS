import XCTest
@testable import AGAPE

/** The period of the church year per tradition and the plan recommended for it, as Android's SeasonsTest. */
final class SeasonsTests: XCTestCase {
    private let content = ContentRepository()

    private func season(_ t: Tradition, _ y: Int, _ m: Int, _ d: Int) -> Season { Seasons.current(t, CivilDate(y, m, d)) }
    private func fromPascha(_ t: Tradition, _ year: Int, _ days: Int) -> Season {
        Seasons.current(t, ChurchCalendar.pascha(t, year).plusDays(days))
    }

    func testPaschalCycleFollowsEachTraditionsPascha() {
        for year in 2025...2035 {
            for t in Tradition.allCases {
                XCTAssertEqual(fromPascha(t, year, -7), .holyWeek, "\(t) \(year) Palm Sunday")
                XCTAssertEqual(fromPascha(t, year, -1), .holyWeek, "\(t) \(year) Holy Saturday")
                XCTAssertEqual(fromPascha(t, year, 0), .pascha, "\(t) \(year) Pascha")
                XCTAssertEqual(fromPascha(t, year, 48), .pascha, "\(t) \(year) eve of Pentecost")
                XCTAssertEqual(fromPascha(t, year, 49), .pentecost, "\(t) \(year) Pentecost")
                XCTAssertEqual(fromPascha(t, year, -20), .greatLent, "\(t) \(year) mid-Lent")
            }
        }
    }

    func testLentBeginsWhereEachTraditionBeginsIt() {
        for year in 2025...2035 {
            XCTAssertEqual(fromPascha(.easternOrthodox, year, -48), .greatLent) // Clean Monday
            XCTAssertEqual(fromPascha(.easternOrthodox, year, -49), .ordinary) // Cheesefare Sunday
            XCTAssertEqual(fromPascha(.orientalOrthodox, year, -55), .greatLent)
            XCTAssertEqual(fromPascha(.catholic, year, -46), .greatLent) // Ash Wednesday
            XCTAssertEqual(fromPascha(.catholic, year, -47), .ordinary)
        }
    }

    func testEasternAndWesternPaschaDifferIn2026() {
        XCTAssertEqual(season(.catholic, 2026, 4, 8), .pascha)
        XCTAssertEqual(season(.easternOrthodox, 2026, 4, 8), .holyWeek)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 4, 8), .holyWeek)
    }

    func testFastsOnlyWhereTheTraditionKeepsThem() {
        XCTAssertEqual(season(.easternOrthodox, 2026, 6, 15), .apostlesFast)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 6, 15), .apostlesFast)
        XCTAssertEqual(season(.catholic, 2026, 6, 15), .ordinary)
        XCTAssertEqual(season(.easternOrthodox, 2026, 8, 5), .dormitionFast)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 8, 5), .ordinary) // the Fast of St Mary starts on 7 August
        XCTAssertEqual(season(.orientalOrthodox, 2026, 8, 10), .dormitionFast)
        XCTAssertEqual(season(.catholic, 2026, 8, 10), .ordinary)
    }

    func testNativityCycle() {
        XCTAssertEqual(season(.easternOrthodox, 2026, 11, 20), .advent)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 11, 20), .ordinary)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 11, 30), .advent)
        XCTAssertEqual(season(.catholic, 2026, 11, 28), .ordinary) // Advent begins 29 November 2026
        XCTAssertEqual(season(.catholic, 2026, 11, 29), .advent)
        XCTAssertEqual(season(.easternOrthodox, 2026, 12, 25), .nativityTheophany)
        XCTAssertEqual(season(.catholic, 2026, 12, 25), .nativityTheophany)
        XCTAssertEqual(season(.orientalOrthodox, 2026, 12, 25), .advent) // Coptic Christmas is on 7 January
        XCTAssertEqual(season(.orientalOrthodox, 2027, 1, 6), .advent) // Paramoun of the Nativity
        XCTAssertEqual(season(.orientalOrthodox, 2027, 1, 7), .nativityTheophany)
        XCTAssertEqual(season(.orientalOrthodox, 2027, 1, 19), .nativityTheophany) // Theophany, 11 Tobi
        XCTAssertEqual(season(.orientalOrthodox, 2027, 1, 21), .ordinary)
        XCTAssertEqual(season(.easternOrthodox, 2027, 1, 6), .nativityTheophany)
        XCTAssertEqual(season(.easternOrthodox, 2027, 1, 7), .ordinary)
        XCTAssertEqual(season(.catholic, 2027, 1, 10), .nativityTheophany) // Baptism of the Lord
        XCTAssertEqual(season(.catholic, 2027, 1, 11), .ordinary)
    }

    func testEverySeasonHasANameInBothLanguages() {
        for t in Tradition.allCases {
            for s in Season.allCases {
                let n = Seasons.name(s, t)
                XCTAssertFalse(n.en.isEmpty || n.nl.isEmpty, "\(t) \(s)")
            }
        }
        XCTAssertEqual(Seasons.name(.advent, .catholic).en, "Advent")
        XCTAssertEqual(Seasons.name(.advent, .easternOrthodox).nl, "Kerstvasten")
    }

    private func pick(_ t: Tradition, _ date: CivilDate) -> String? { SeasonalPlans.recommend(content.plans, t, date)?.plan.id }

    func testRecommendsThePlanOfThePeriodFromPlansJson() {
        for t in Tradition.allCases {
            let p = ChurchCalendar.pascha(t, 2027)
            XCTAssertEqual(pick(t, p.plusDays(-20)), "great-lent", "\(t)")
            XCTAssertEqual(pick(t, p.plusDays(-3)), "holy-week", "\(t)")
            XCTAssertEqual(pick(t, p.plusDays(10)), "pascha-50", "\(t)")
            XCTAssertEqual(pick(t, p.plusDays(49)), "apostles-pentecost", "\(t)")
        }
        XCTAssertEqual(pick(.easternOrthodox, CivilDate(2027, 8, 3)), "dormition-14")
        XCTAssertEqual(pick(.orientalOrthodox, CivilDate(2027, 7, 1)), "apostles-pentecost")
        XCTAssertEqual(pick(.catholic, CivilDate(2026, 12, 1)), "nativity-fast")
        XCTAssertEqual(pick(.easternOrthodox, CivilDate(2026, 12, 1)), "nativity-fast")
        XCTAssertEqual(pick(.catholic, CivilDate(2026, 12, 28)), "nativity-theophany")
    }

    func testOrdinaryDaysFallBackToATimelessPlan() {
        let oct = SeasonalPlans.recommend(content.plans, .catholic, CivilDate(2027, 10, 12))
        XCTAssertEqual(oct?.plan.id, "proverbs-31") // October has 31 days
        XCTAssertEqual(oct?.season, .ordinary)
        XCTAssertEqual(pick(.catholic, CivilDate(2027, 9, 12)), "psalms-30")
        // The Catholic Church keeps no fast in August: a timeless plan, named after ordinary time.
        let aug = SeasonalPlans.recommend(content.plans, .catholic, CivilDate(2027, 8, 3))
        XCTAssertEqual(aug?.plan.id, "proverbs-31")
        XCTAssertEqual(aug?.seasonName.en, "Ordinary Time")
        XCTAssertEqual(aug?.seasonName.nl, "Tijd door het jaar")
    }

    func testEverySeasonKeyInPlansJsonIsKnownAndEverySeasonHasAPlan() {
        for p in content.plans {
            for key in p.seasons ?? [] { XCTAssertNotNil(Season(rawValue: key), "\(p.id): \(key)") }
        }
        for s in Season.allCases {
            XCTAssertTrue(content.plans.contains { ($0.seasons ?? []).contains(s.rawValue) }, "no plan for \(s)")
        }
    }

    func testSeasonalPlansHaveTheirLengthAndTitledDays() {
        let expected = ["psalms-30": 30, "proverbs-31": 31, "nativity-fast": 24, "nativity-theophany": 12, "great-lent": 40,
                        "holy-week": 7, "pascha-50": 50, "apostles-pentecost": 14, "dormition-14": 14]
        for (id, length) in expected {
            guard let plan = content.plan(id) else { XCTFail("missing \(id)"); continue }
            XCTAssertEqual(plan.generator.fixedDays?.count, length, id)
            XCTAssertNotNil(plan.dailyPace, id)
            for day in plan.generator.fixedDays ?? [] {
                XCTAssertFalse(day.title.en.isEmpty || day.title.nl.isEmpty, id)
                for r in day.readings { XCTAssertNotNil(Passage.parse(r), "\(id): \(r)") }
            }
        }
    }

    /** Psalm 151 closes the Psalms for the Eastern and Oriental Orthodox; for Catholics the plan ends with Psalm 150. */
    func testPsalmsPlanEndsWithPsalm151OnlyWhereTheCanonHasIt() throws {
        let plan = try XCTUnwrap(content.plan("psalms-30"))
        for language in [AppLanguage.english, .dutch] {
            for t in [Tradition.easternOrthodox, .orientalOrthodox] {
                let last = try XCTUnwrap(content.planDays(plan, t, language).last)
                XCTAssertEqual(last.readings.last?.book, "PSA", "\(t) \(language)")
                XCTAssertEqual(last.readings.last?.endChapter, 151, "\(t) \(language)")
            }
            let days = content.planDays(plan, .catholic, language)
            XCTAssertFalse(days.contains { $0.readings.contains { $0.endChapter > 150 && $0.book == "PSA" } })
            XCTAssertEqual(days.last?.readings.last?.endChapter, 150)
            XCTAssertEqual(days.count, 30)
        }
    }

    /** Every reading of every new plan opens in the bundled Bible, in English and Dutch, for each Church. */
    func testEverySeasonalReadingOpensInBothLanguages() async {
        let bible = BibleRepository()
        let ids = ["psalms-30", "proverbs-31", "nativity-fast", "nativity-theophany", "great-lent", "holy-week", "pascha-50",
                   "apostles-pentecost", "dormition-14"]
        for id in ids {
            guard let plan = content.plan(id) else { XCTFail("missing \(id)"); continue }
            for t in Tradition.allCases {
                for language in [AppLanguage.english, .dutch] {
                    for day in content.planDays(plan, t, language) {
                        XCTAssertFalse(day.readings.isEmpty, "\(id) day \(day.number) \(t)")
                        for passage in day.readings {
                            let text = await bible.passageText(passage, language)
                            XCTAssertFalse(text.isEmpty, "\(id) day \(day.number): \(passage) \(language)")
                        }
                    }
                }
            }
        }
    }

    func testInCanonLeavesOutBooksOutsideTheCanon() {
        let catholic = [CanonBook(id: "PSA", testament: .OT, chapters: 150)]
        let orthodox = [CanonBook(id: "PSA", testament: .OT, chapters: 151)]
        let plan = PlanDefinition(id: "t", category: .TIMELESS, locked: false, title: L10n(en: "T", nl: "T"), description: L10n(en: "", nl: ""),
                                  generator: PlanGenerator(type: .FIXED, books: nil, testament: nil, days: nil,
                                                           fixedDays: [FixedDay(title: L10n(en: "x", nl: "x"), readings: ["PSA 146-150", "PSA 151"])]))
        XCTAssertEqual(PlanEngine.days(plan, canon: catholic, councils: []).first?.readings.map(\.book), ["PSA"])
        XCTAssertEqual(PlanEngine.days(plan, canon: orthodox, councils: []).first?.readings.map(\.book), ["PSA", "PSA"])
        XCTAssertFalse(PlanEngine.inCanon(Passage.parse("PSA 151")!, catholic))
    }

    func testNewStringsInBothLanguages() {
        for key in ["plans_timeless", "plans_seasonal", "plans_recommended", "plan_open", "plan_scope_ps151", "plan_scope_left_out"] {
            XCTAssertNotEqual(L(key, .english), key, key)
            XCTAssertNotEqual(L(key, .dutch), key, key)
        }
        XCTAssertEqual(L("plans_recommended", .dutch), "Aanbevolen voor deze periode")
        XCTAssertEqual(L("plans_recommended", .english), "Recommended for this season")
    }
}
