import Foundation

/** A date in the Coptic calendar (Anno Martyrum). */
struct CopticDate: Hashable {
    let year: Int
    let month: Int
    let day: Int

    func monthName(dutch: Bool) -> String { (dutch ? Self.monthsNl : Self.monthsEn)[month - 1] }

    static let monthsEn = ["Thout", "Paopi", "Hathor", "Koiak", "Tobi", "Meshir", "Paremhat", "Parmouti", "Pashons", "Paoni", "Epip", "Mesori", "Nasie"]
    static let monthsNl = ["Thoot", "Paopi", "Hathor", "Kiahk", "Tobi", "Amshir", "Baramhat", "Baramoeda", "Bashans", "Paoni", "Epip", "Mesra", "Nasie"]
}

/** Date rules carried over from the Android app: Pascha for East and West, and the Julian offset. */
enum ChurchCalendar {
    /** Days between the Julian and Gregorian calendars for 1900–2099. */
    static let julianOffset = 13

    /** Orthodox Pascha (Julian computus), as a Gregorian date. Also used by the Coptic Church. */
    static func orthodoxPascha(_ year: Int) -> CivilDate {
        let a = year % 4, b = year % 7, c = year % 19
        let d = (19 * c + 15) % 30
        let e = (2 * a + 4 * b - d + 34) % 7
        let month = (d + e + 114) / 31
        let day = ((d + e + 114) % 31) + 1
        return CivilDate(year, month, day).plusDays(julianOffset)
    }

    /** Western Easter (anonymous Gregorian algorithm). */
    static func westernEaster(_ year: Int) -> CivilDate {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        return CivilDate(year, month, day)
    }

    static func pascha(_ tradition: Tradition, _ year: Int) -> CivilDate {
        tradition == .catholic ? westernEaster(year) : orthodoxPascha(year)
    }

    /** The forty days from Pascha to the eve of the Ascension. */
    static func isPaschalSeason(_ tradition: Tradition, _ date: CivilDate) -> Bool {
        let p = pascha(tradition, date.year)
        return date >= p && date < p.plusDays(39)
    }
}

enum FeastRank { case great, major, season }

struct Feast: Hashable {
    let name: L10n
    let rank: FeastRank
}

/** Calendar arithmetic and the principal feasts of each tradition, all offline (LiturgicalCalendar.kt). */
enum LiturgicalCalendar {
    /** Julian Day Number of 1 Thout, year 1 of the Martyrs (29 August 284, Julian). */
    private static let copticEpoch = 1_825_030

    static func coptic(_ date: CivilDate) -> CopticDate {
        let jdn = date.julianDay
        let year = (4 * (jdn - copticEpoch) + 1463) / 1461
        let startOfYear = copticEpoch + 365 * (year - 1) + year / 4
        let dayOfYear = jdn - startOfYear
        return CopticDate(year: year, month: dayOfYear / 30 + 1, day: dayOfYear % 30 + 1)
    }

    /** The Julian ("old") calendar date shown alongside the civil date. */
    static func julian(_ date: CivilDate) -> CivilDate { date.plusDays(-ChurchCalendar.julianOffset) }

    private static func t(_ en: String, _ nl: String) -> L10n { L10n(en: en, nl: nl) }

    static func feasts(_ tradition: Tradition, _ date: CivilDate) -> [Feast] {
        var out: [Feast] = []
        let fromPascha = ChurchCalendar.pascha(tradition, date.year).days(until: date)
        func fixed(_ list: [(Int, Int, L10n)]) {
            for (m, d, name) in list where m == date.month && d == date.day { out.append(Feast(name: name, rank: .great)) }
        }
        switch tradition {
        case .easternOrthodox:
            switch fromPascha {
            case -48: out.append(Feast(name: t("Clean Monday · Great Lent begins", "Schone Maandag · begin van de Grote Vasten"), rank: .season))
            case -7: out.append(Feast(name: t("Palm Sunday", "Palmzondag"), rank: .great))
            case -2: out.append(Feast(name: t("Great and Holy Friday", "Grote en Heilige Vrijdag"), rank: .great))
            case 0: out.append(Feast(name: t("Pascha · The Resurrection of the Lord", "Pascha · De Verrijzenis van de Heer"), rank: .great))
            case 39: out.append(Feast(name: t("Ascension", "Hemelvaart"), rank: .great))
            case 49: out.append(Feast(name: t("Pentecost", "Pinksteren"), rank: .great))
            default: break
            }
            fixed([
                (1, 6, t("Theophany", "Theofanie")), (2, 2, t("Meeting of the Lord", "Ontmoeting van de Heer")),
                (3, 25, t("Annunciation", "Annunciatie")), (8, 6, t("Transfiguration", "Gedaanteverandering")),
                (8, 15, t("Dormition of the Theotokos", "Ontslapen van de Moeder Gods")), (9, 8, t("Nativity of the Theotokos", "Geboorte van de Moeder Gods")),
                (9, 14, t("Exaltation of the Cross", "Kruisverheffing")), (11, 21, t("Entry of the Theotokos", "Intrede van de Moeder Gods")),
                (12, 25, t("Nativity of Christ", "Geboorte van Christus")),
            ])
            if date.month == 11 && date.day == 15 { out.append(Feast(name: t("Nativity Fast begins", "Begin van de Kerstvasten"), rank: .season)) }
        case .orientalOrthodox:
            switch fromPascha {
            case -69: out.append(Feast(name: t("Fast of Jonah (Nineveh) begins", "Vasten van Jona (Nineve) begint"), rank: .season))
            case -55: out.append(Feast(name: t("Great Lent begins", "De Grote Vasten begint"), rank: .season))
            case -7: out.append(Feast(name: t("Palm Sunday", "Palmzondag"), rank: .great))
            case -2: out.append(Feast(name: t("Good Friday", "Goede Vrijdag"), rank: .great))
            case 0: out.append(Feast(name: t("Feast of the Resurrection", "Feest van de Verrijzenis"), rank: .great))
            case 39: out.append(Feast(name: t("Ascension", "Hemelvaart"), rank: .great))
            case 49: out.append(Feast(name: t("Pentecost", "Pinksteren"), rank: .great))
            default: break
            }
            let c = coptic(date)
            let copticFeasts: [(Int, Int, Feast)] = [
                (1, 1, Feast(name: t("Nayrouz · Coptic New Year", "Nayrouz · Koptisch Nieuwjaar"), rank: .major)),
                (1, 17, Feast(name: t("Feast of the Cross", "Feest van het Kruis"), rank: .major)),
                (5, 11, Feast(name: t("Theophany", "Theofanie"), rank: .great)),
                (7, 29, Feast(name: t("Annunciation", "Annunciatie"), rank: .great)),
                (9, 24, Feast(name: t("Entry of the Lord into Egypt", "Intocht van de Heer in Egypte"), rank: .major)),
                (11, 5, Feast(name: t("Feast of the Apostles", "Feest van de Apostelen"), rank: .major)),
                (12, 16, Feast(name: t("Assumption of St Mary", "Opneming van de heilige Maria"), rank: .major)),
            ]
            for (m, d, feast) in copticFeasts where c.month == m && c.day == d { out.append(feast) }
            // 29 Kiahk, but kept on 7 January (28 Kiahk) in the years after a Coptic leap year.
            if date.month == 1 && date.day == 7 { out.append(Feast(name: t("Nativity of Christ", "Geboorte van Christus"), rank: .great)) }
        case .catholic:
            switch fromPascha {
            case -46: out.append(Feast(name: t("Ash Wednesday", "Aswoensdag"), rank: .season))
            case -7: out.append(Feast(name: t("Palm Sunday", "Palmzondag"), rank: .great))
            case -3: out.append(Feast(name: t("Holy Thursday", "Witte Donderdag"), rank: .great))
            case -2: out.append(Feast(name: t("Good Friday", "Goede Vrijdag"), rank: .great))
            case 0: out.append(Feast(name: t("Easter Sunday", "Pasen"), rank: .great))
            case 39: out.append(Feast(name: t("Ascension", "Hemelvaart"), rank: .great))
            case 49: out.append(Feast(name: t("Pentecost", "Pinksteren"), rank: .great))
            case 56: out.append(Feast(name: t("Holy Trinity", "Heilige Drie-eenheid"), rank: .major))
            case 60: out.append(Feast(name: t("Corpus Christi", "Sacramentsdag"), rank: .major))
            case 68: out.append(Feast(name: t("Sacred Heart", "Heilig Hart"), rank: .major))
            default: break
            }
            let advent = advent(date.year)
            if date == advent { out.append(Feast(name: t("First Sunday of Advent", "Eerste zondag van de Advent"), rank: .season)) }
            if date == advent.plusDays(-7) { out.append(Feast(name: t("Christ the King", "Christus Koning"), rank: .major)) }
            fixed([
                (1, 1, t("Mary, Mother of God", "Maria, Moeder van God")), (1, 6, t("Epiphany", "Driekoningen")),
                (2, 2, t("Presentation of the Lord", "Opdracht van de Heer")), (3, 19, t("St Joseph", "Heilige Jozef")),
                (3, 25, t("Annunciation", "Aankondiging van de Heer")), (6, 29, t("Sts Peter and Paul", "Heiligen Petrus en Paulus")),
                (8, 6, t("Transfiguration", "Gedaanteverandering")), (8, 15, t("Assumption of Mary", "Maria-Tenhemelopneming")),
                (11, 1, t("All Saints", "Allerheiligen")), (11, 2, t("All Souls", "Allerzielen")),
                (12, 8, t("Immaculate Conception", "Onbevlekte Ontvangenis")), (12, 25, t("Christmas", "Kerstmis")),
            ])
        }
        return out
    }

    /** First Sunday of Advent: the Sunday between 27 November and 3 December. */
    static func advent(_ year: Int) -> CivilDate {
        var d = CivilDate(year, 11, 27)
        while d.isoWeekday != 7 { d = d.plusDays(1) }
        return d
    }
}
