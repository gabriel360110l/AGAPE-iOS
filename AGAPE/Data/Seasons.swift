import Foundation

/**
 * The periods of the church year that reading plans are tied to. The raw value is how plans.json names them (`seasons`).
 * Not every tradition keeps every period: the Catholic Church has no Apostles' or Dormition fast, so for Catholics
 * those weeks are ordinary time. As on Android (Season in Seasons.kt).
 */
enum Season: String, CaseIterable {
    /** The Nativity Fast (Eastern and Oriental Orthodox) or Advent (Catholic). */
    case advent
    /** From the Nativity of Christ to Theophany / the Baptism of the Lord. */
    case nativityTheophany = "nativity_theophany"
    case greatLent = "great_lent"
    /** Palm Sunday to Holy Saturday. */
    case holyWeek = "holy_week"
    /** Pascha up to the eve of Pentecost. */
    case pascha
    /** Pentecost and the days after it, before the Apostles' Fast or ordinary time begins. */
    case pentecost
    case apostlesFast = "apostles_fast"
    /** The August fast before the Dormition (EO) or the Fast of St Mary (OO). */
    case dormitionFast = "dormition_fast"
    case ordinary
}

/**
 * Which period of the church year a day falls in, per tradition. Built on the app's own calendar: Pascha from
 * `ChurchCalendar`, the fasting seasons from `Fasting.period` (so the advice always matches the fasting seasons in
 * the calendar), the Coptic months from `LiturgicalCalendar.coptic` and Advent from `LiturgicalCalendar.advent`.
 * No date of Pascha or of a fast is written out here.
 */
enum Seasons {
    private static let palmSunday = -7
    private static let pentecost = 49

    static func current(_ tradition: Tradition, _ date: CivilDate) -> Season {
        let fromPascha = ChurchCalendar.pascha(tradition, date.year).days(until: date)
        let fast = Fasting.period(tradition, on: date)?.id
        switch tradition {
        case .easternOrthodox: return byzantine(date, fromPascha, fast)
        case .orientalOrthodox: return oriental(date, fromPascha, fast)
        case .catholic: return latin(date, fromPascha)
        }
    }

    private static func byzantine(_ date: CivilDate, _ fromPascha: Int, _ fast: String?) -> Season {
        if (palmSunday ... -1).contains(fromPascha) { return .holyWeek }
        if fast == "eo-lent" { return .greatLent }
        if (0..<pentecost).contains(fromPascha) { return .pascha }
        // Pentecost to the Sunday of All Saints, the week before the Apostles' Fast begins.
        if (pentecost...(pentecost + 7)).contains(fromPascha) { return .pentecost }
        if fast == "eo-apostles" { return .apostlesFast }
        if fast == "eo-dormition" { return .dormitionFast }
        if fast == "eo-nativity" { return .advent }
        // The Nativity of Christ to Theophany: the twelve days, the eve and the feast itself.
        if christmastide(date, until: { CivilDate($0, 1, 6) }) { return .nativityTheophany }
        return .ordinary
    }

    private static func oriental(_ date: CivilDate, _ fromPascha: Int, _ fast: String?) -> Season {
        let c = LiturgicalCalendar.coptic(date)
        if (palmSunday ... -1).contains(fromPascha) { return .holyWeek }
        if fast == "oo-lent" { return .greatLent }
        if (0..<pentecost).contains(fromPascha) { return .pascha }
        if fromPascha == pentecost { return .pentecost }
        if fast == "oo-apostles" { return .apostlesFast }
        if fast == "oo-mary" { return .dormitionFast }
        // The Nativity Fast runs to the Paramoun, the strict eve of the Nativity.
        if fast == "oo-nativity" { return .advent }
        // The Nativity (29 Kiahk, kept on 7 January) and the days up to Theophany (11 Tobi).
        if date.month == 1 && date.day >= 7 && (c.month == 4 || (c.month == 5 && c.day <= 11)) { return .nativityTheophany }
        return .ordinary
    }

    private static func latin(_ date: CivilDate, _ fromPascha: Int) -> Season {
        let ashWednesday = -46
        let advent = LiturgicalCalendar.advent(date.year)
        if (palmSunday ... -1).contains(fromPascha) { return .holyWeek }
        if (ashWednesday..<palmSunday).contains(fromPascha) { return .greatLent }
        if (0..<pentecost).contains(fromPascha) { return .pascha }
        // Pentecost and the two weeks after it, with Trinity Sunday and Corpus Christi.
        if (pentecost...(pentecost + 13)).contains(fromPascha) { return .pentecost }
        if date >= advent && date < CivilDate(date.year, 12, 25) { return .advent }
        // Christmas to the Baptism of the Lord, the Sunday after 6 January.
        if christmastide(date, until: { year in
            var d = CivilDate(year, 1, 7)
            while d.isoWeekday != 7 { d = d.plusDays(1) }
            return d
        }) { return .nativityTheophany }
        return .ordinary
    }

    /** From Christmas (25 December) to the day `until` gives for the new year, both included. */
    private static func christmastide(_ date: CivilDate, until end: (Int) -> CivilDate) -> Bool {
        let christmas = CivilDate(date.month == 12 ? date.year : date.year - 1, 12, 25)
        return date >= christmas && date <= end(christmas.year + 1)
    }

    private static func t(_ en: String, _ nl: String) -> L10n { L10n(en: en, nl: nl) }

    /** The name of `season` as `tradition` calls it, in Android's words (Seasons.name). */
    static func name(_ season: Season, _ tradition: Tradition) -> L10n {
        switch season {
        case .advent:
            return tradition == .catholic ? t("Advent", "Advent") : t("Nativity Fast", "Kerstvasten")
        case .nativityTheophany:
            return tradition == .catholic ? t("Christmas season", "Kersttijd") : t("From the Nativity to Theophany", "Van Kerstmis tot Theofanie")
        case .greatLent:
            return tradition == .catholic ? t("Lent", "Veertigdagentijd") : t("Great Lent", "Grote Vasten")
        case .holyWeek:
            return t("Holy Week", "Goede Week")
        case .pascha:
            switch tradition {
            case .easternOrthodox: return t("The Paschal season", "De paastijd")
            case .orientalOrthodox: return t("The Holy Fifty Days", "De Heilige Vijftig Dagen")
            case .catholic: return t("Easter season", "Paastijd")
            }
        case .pentecost:
            return t("Pentecost", "Pinksteren")
        case .apostlesFast:
            return t("Apostles' Fast", "Apostelvasten")
        case .dormitionFast:
            return tradition == .orientalOrthodox ? t("Fast of St Mary", "Vasten van de heilige Maria") : t("Dormition Fast", "Vasten van de Moeder Gods")
        case .ordinary:
            return tradition == .catholic ? t("Ordinary Time", "Tijd door het jaar") : t("Ordinary days", "Gewone dagen")
        }
    }
}

/** The plan that fits the present period of the church year, with the name of that period in the reader's tradition. */
struct SeasonalRecommendation: Hashable {
    let season: Season
    let seasonName: L10n
    let plan: PlanDefinition
}

/** Picks the reading plan for the period of the church year a day falls in. Pure, as on Android (SeasonalPlans.kt). */
enum SeasonalPlans {
    /** Timeless plans, for ordinary days: Proverbs in months of 31 days (a chapter per date), the Psalms otherwise. */
    static let psalms = "psalms-30"
    static let proverbs = "proverbs-31"

    static func recommend(_ plans: [PlanDefinition], _ tradition: Tradition, _ date: CivilDate) -> SeasonalRecommendation? {
        let season = Seasons.current(tradition, date)
        guard let plan = forSeason(plans, season, date) ?? forSeason(plans, .ordinary, date) else { return nil }
        let shown: Season = (plan.seasons ?? []).contains(Season.ordinary.rawValue) && season != .ordinary ? .ordinary : season
        return SeasonalRecommendation(season: season, seasonName: Seasons.name(shown, tradition), plan: plan)
    }

    private static func forSeason(_ plans: [PlanDefinition], _ season: Season, _ date: CivilDate) -> PlanDefinition? {
        let fitting = plans.filter { ($0.seasons ?? []).contains(season.rawValue) }
        if season != .ordinary { return fitting.first }
        let preferred = daysInMonth(date) == 31 ? proverbs : psalms
        return fitting.first { $0.id == preferred } ?? fitting.first
    }

    static func daysInMonth(_ date: CivilDate) -> Int {
        let next = date.month == 12 ? CivilDate(date.year + 1, 1, 1) : CivilDate(date.year, date.month + 1, 1)
        return CivilDate(date.year, date.month, 1).days(until: next)
    }
}

extension ContentRepository {
    /** The plan to recommend on `date` for `tradition`. */
    func recommendedPlan(_ tradition: Tradition, _ date: CivilDate) -> SeasonalRecommendation? {
        SeasonalPlans.recommend(plans, tradition, date)
    }
}
