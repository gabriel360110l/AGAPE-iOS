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

enum DayObservanceKind { case feast, fast, fastFree, ordinary }

/** Whether today is a feast or a fast, for the pill and the sheet on Home. */
struct LiturgicalDayStatus: Hashable {
    let kind: DayObservanceKind
    let badge: L10n
    let title: L10n
    let description: L10n

    var symbol: String {
        switch kind {
        case .feast: "✦"
        case .fast: "🕯"
        case .fastFree: "☦"
        case .ordinary: "•"
        }
    }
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

    /** Today's feast or fasting status, for the badge and the sheet on Home (dayStatus in LiturgicalCalendar.kt). */
    static func dayStatus(_ tradition: Tradition, _ date: CivilDate) -> LiturgicalDayStatus {
        let fromPascha = ChurchCalendar.pascha(tradition, date.year).days(until: date)
        let majorFeast = feasts(tradition, date).first { $0.rank == .great || $0.rank == .major }
        let weekday = date.isoWeekday
        func status(_ kind: DayObservanceKind, _ badge: L10n, _ title: L10n, _ description: L10n) -> LiturgicalDayStatus {
            LiturgicalDayStatus(kind: kind, badge: badge, title: title, description: description)
        }

        // Holy Friday is always a strict fast, even though it is ranked a great feast.
        if fromPascha == -2 {
            return status(.fast, t("Strict Fast · Holy Friday", "Strenge Vasten · Goede Vrijdag"),
                          t("Great and Holy Friday", "Grote en Heilige Vrijdag"),
                          t("Today the Church commemorates the saving Passion and Crucifixion of our Lord Jesus Christ with strict fasting, silence, and prayer.",
                            "Vandaag herdenkt de Kerk het heilzame Lijden en de Kruisiging van onze Heer Jezus Christus met strenge vasten, stilte en gebed."))
        }
        if let majorFeast {
            return status(.feast, t("Feast · \(majorFeast.name.en)", "Feestdag · \(majorFeast.name.nl)"), majorFeast.name,
                          t("Today is a Feast of the Church (\(majorFeast.name.en)). The faithful celebrate with festal hymns, thanksgiving, and joy in the Lord.",
                            "Vandaag viert de Kerk het feest van \(majorFeast.name.nl). Een dag van dankzegging, feestelijke hymnen en geestelijke vreugde."))
        }

        switch tradition {
        case .easternOrthodox:
            if (1...6).contains(fromPascha) {
                return status(.fastFree, t("Bright Week · Fast-free", "Lichte Week · Vastenvrij"),
                              t("Bright Week of Pascha", "Lichte Week van Pascha"),
                              t("During the week following Pascha, the whole week is kept as one continuous day of Resurrection joy without fasting.",
                                "In de week na Pascha viert de Kerk de hele week als één aaneengesloten dag van de Verrijzenis, zonder vasten."))
            }
            if (-48 ... -1).contains(fromPascha) {
                return status(.fast, t("Fast · Great Lent", "Vasten · Grote Vasten"),
                              t("Great and Holy Lent", "De Grote en Heilige Vasten"),
                              t("The Forty Days of Great Lent prepare the heart for Pascha through prayer, almsgiving, and abstinence from meat, dairy, and eggs.",
                                "De Veertig Dagen van de Grote Vasten bereiden het hart voor op Pascha door gebed, aalmoezen en onthouding van vlees en zuivel."))
            }
            if (date.month == 11 && date.day >= 15) || (date.month == 12 && date.day <= 24) {
                return status(.fast, t("Fast · Nativity Fast", "Vasten · Kerstvasten"),
                              t("The Nativity Fast", "De Kerstvasten (Filippusvasten)"),
                              t("A forty-day season of fasting and watchful prayer preparing for the Nativity of our Lord Jesus Christ.",
                                "De veertigdaagse voorbereidingstijd van vasten en gebed op weg naar het feest van de Geboorte van Christus."))
            }
            if date.month == 8 && (1...14).contains(date.day) {
                return status(.fast, t("Fast · Dormition Fast", "Vasten · Moeder Gods-vasten"),
                              t("Fast of the Dormition of the Theotokos", "Vasten van het Ontslapen van de Moeder Gods"),
                              t("Two weeks of fasting and supplication in honour of the Mother of God, leading up to 15 August.",
                                "Twee weken van vasten en smeekgebed ter ere van de Moeder Gods, in voorbereiding op 15 augustus."))
            }
            if weekday == 3 {
                return status(.fast, t("Fast Day · Wednesday", "Vastendag · Woensdag"), t("Wednesday Fast", "Woensdagvasten"),
                              t("Orthodox Christians fast on Wednesdays in remembrance of the betrayal of Christ, turning the heart toward repentance and prayer.",
                                "Op woensdag vast de Kerk ter herinnering aan het verraad van Christus, met extra aandacht voor waakzaamheid en gebed."))
            }
            if weekday == 5 {
                return status(.fast, t("Fast Day · Friday", "Vastendag · Vrijdag"), t("Friday Fast", "Vrijdagvasten"),
                              t("Orthodox Christians fast on Fridays in remembrance of the Crucifixion of our Lord Jesus Christ.",
                                "Op vrijdag vast de Kerk ter gedachtenis aan het Kruis en het Lijden van onze Heer Jezus Christus."))
            }
        case .orientalOrthodox:
            if (1...49).contains(fromPascha) {
                return status(.fastFree, t("Holy Fifty Days · Joyful Season", "Heilige Vijftig Dagen · Paastijd"),
                              t("The Holy Fifty Days (Khamasin)", "De Heilige Vijftig Dagen (Khamasin)"),
                              t("From the Resurrection to Pentecost, the Oriental Orthodox Church celebrates fifty days of Paschal joy without fasting.",
                                "Vanaf het Verrijzenisfeest tot Pinksteren viert de Oriëntaals-Orthodoxe Kerk vijftig dagen van Paasvreugde zonder vasten."))
            }
            if (-69 ... -67).contains(fromPascha) {
                return status(.fast, t("Fast · Fast of Nineveh", "Vasten · Vasten van Nineve"),
                              t("The Fast of Jonah (Nineveh)", "Het Vasten van Jona (Nineve)"),
                              t("Three days of strict fasting and repentance recalling the prophet Jonah and the repentance of Nineveh.",
                                "Drie dagen van vasten en bekering ter herinnering aan de profeet Jona en het berouw van Nineve."))
            }
            if (-55 ... -1).contains(fromPascha) {
                return status(.fast, t("Fast · Great Lent", "Vasten · Grote Vasten"),
                              t("The Great Fast (55 Days)", "De Grote Vasten (55 dagen)"),
                              t("The fifty-five days of the Great Fast in the Oriental Orthodox tradition, combining prayer, fasting, and works of mercy.",
                                "De vijfenvijftig dagen van de Grote Vasten in de Oriëntaals-Orthodoxe traditie, gewijd aan gebed, vasten en barmhartigheid."))
            }
            if (date.month == 11 && date.day >= 25) || date.month == 12 || (date.month == 1 && date.day <= 6) {
                return status(.fast, t("Fast · Nativity Fast (Kiahk)", "Vasten · Kerstvasten (Kiahk)"),
                              t("The Nativity Fast & Month of Kiahk", "De Kerstvasten & Maand Kiahk"),
                              t("A season of fasting and midnight praises honoring the Incarnation of Christ and the Mother of God.",
                                "Periode van vasten en lofprijzing ter voorbereiding op het geheim van de Menswording van Christus."))
            }
            if weekday == 3 || weekday == 5 {
                let wednesday = weekday == 3
                return status(.fast,
                              wednesday ? t("Fast Day · Wednesday", "Vastendag · Woensdag") : t("Fast Day · Friday", "Vastendag · Vrijdag"),
                              wednesday ? t("Wednesday Fast", "Woensdagvasten") : t("Friday Fast", "Vrijdagvasten"),
                              t("Throughout the year (outside the Holy Fifty Days), Wednesdays and Fridays are kept as days of fasting and prayer.",
                                "Door het hele jaar heen (buiten de Vijftig Paasdagen) worden woensdag en vrijdag gehouden als dagen van vasten en gebed."))
            }
        case .catholic:
            if fromPascha == -46 {
                return status(.fast, t("Strict Fast · Ash Wednesday", "Vasten · Aswoensdag"),
                              t("Ash Wednesday", "Aswoensdag · Begin van de Veertigdagentijd"),
                              t("Ash Wednesday opens the season of Lent with fasting, abstinence from meat, and the blessing of ashes.",
                                "Aswoensdag opent de Veertigdagentijd met vasten, onthouding van vlees en het ontvangen van het askruisje."))
            }
            if (-45 ... -1).contains(fromPascha) && weekday != 7 {
                return status(.fast, t("Lent · Day of Penance", "Veertigdagentijd · Vasten"),
                              t("Season of Lent", "De Veertigdagentijd"),
                              t("The forty days of Lent call the faithful to prayer, fasting, and almsgiving in preparation for Easter.",
                                "De Veertigdagentijd roept op tot gebed, soberheid, vasten en naastenliefde als voorbereiding op Pasen."))
            }
            if date >= advent(date.year) && (date.month == 11 || (date.month == 12 && date.day < 25)) {
                return status(.fast, t("Advent · Watchful Preparation", "Advent · Verwachting"),
                              t("Season of Advent", "De Adventstijd"),
                              t("A season of joyful and prayerful expectation preparing for the Nativity of the Lord.",
                                "Een tijd van hoopvolle verwachting, stilte en gebed op weg naar het Kerstfeest."))
            }
            if weekday == 5 && !(0...7).contains(fromPascha) {
                return status(.fast, t("Friday · Day of Abstinence", "Vrijdag · Onthoudingsdag"),
                              t("Friday Penance & Abstinence", "Vrijdagse Onthoudingsdag"),
                              t("In union with the Passion of Christ on the Cross, Fridays are kept as days of abstinence and devotion.",
                                "In verbondenheid met het Lijden van Christus op Goede Vrijdag houdt de Kerk de vrijdag als dag van onthouding en gebed."))
            }
        }

        if weekday == 7 {
            return status(.feast, t("Lord's Day · Sunday", "Dag des Heren · Zondag"),
                          t("The Day of the Lord", "De Dag van de Heer (Zondag)"),
                          t("Every Sunday celebrates the Resurrection of Christ and the new creation.",
                            "Elke zondag is een klein Paasfeest waarop de Kerk de Verrijzenis van Christus viert."))
        }
        return status(.ordinary, t("Liturgical Day · No Fast", "Liturgische dag · Geen vasten"),
                      t("Daily Walk in Prayer", "Dagelijkse wandel in gebed"),
                      t("An ordinary liturgical weekday outside the fasting seasons. A day to give thanks and keep the hours of prayer.",
                        "Een gewone liturgische weekdag zonder bijzonder vastenvoorschrift. Een dag om in dankbaarheid te bidden."))
    }

    /** First Sunday of Advent: the Sunday between 27 November and 3 December. */
    static func advent(_ year: Int) -> CivilDate {
        var d = CivilDate(year, 11, 27)
        while d.isoWeekday != 7 { d = d.plusDays(1) }
        return d
    }
}
