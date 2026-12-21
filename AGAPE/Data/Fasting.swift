import Foundation

/** The kinds of food a fasting rule speaks about, in the order the Fasting page shows them. */
enum FastFood: String, CaseIterable {
    case meat, dairy, fish, oil, wine

    var title: L10n {
        switch self {
        case .meat: L10n(en: "Meat", nl: "Vlees")
        case .dairy: L10n(en: "Dairy & eggs", nl: "Zuivel & eieren")
        case .fish: L10n(en: "Fish", nl: "Vis")
        case .oil: L10n(en: "Oil", nl: "Olie")
        case .wine: L10n(en: "Wine", nl: "Wijn")
        }
    }

    var symbol: String {
        switch self {
        case .meat: "fork.knife"
        case .dairy: "cup.and.saucer"
        case .fish: "fish"
        case .oil: "drop"
        case .wine: "wineglass"
        }
    }
}

/** How strict a day is, from no fast at all to a total fast. */
enum FastLevel: Int, Comparable {
    case none, fastFree, abstinence, fish, wineOil, strict, total

    static func < (a: FastLevel, b: FastLevel) -> Bool { a.rawValue < b.rawValue }

    var isFast: Bool { self >= .abstinence }
}

/** The rule of one day: how strict it is, which foods are kept, and a word about why. */
struct FastRule: Hashable {
    let level: FastLevel
    let allowed: Set<FastFood>
    let title: L10n
    let note: L10n
}

/** A fasting season of the year, with its first and last day. */
struct FastPeriod: Hashable, Identifiable {
    let id: String
    let name: L10n
    let start: CivilDate
    let end: CivilDate
    let summary: L10n

    var length: Int { start.days(until: end) + 1 }
    func contains(_ d: CivilDate) -> Bool { d >= start && d <= end }
}

/**
 * The fasting rules of each tradition, worked out offline from the dates of Pascha and the fixed feasts. They follow
 * the common practice (the Typikon for the Orthodox, the Coptic canons, the Code of Canon Law) in simplified form;
 * the Fasting page reminds the reader to agree the measure with their priest.
 */
enum Fasting {
    private static func t(_ en: String, _ nl: String) -> L10n { L10n(en: en, nl: nl) }

    private static let all = Set(FastFood.allCases)

    private static func rule(_ level: FastLevel, _ title: L10n, _ note: L10n, tradition: Tradition) -> FastRule {
        let allowed: Set<FastFood>
        switch level {
        case .none, .fastFree: allowed = all
        case .abstinence: allowed = [.dairy, .fish, .oil, .wine]
        case .fish: allowed = [.fish, .oil, .wine]
        case .wineOil: allowed = [.oil, .wine]
        // In the Coptic Church a strict day is plant-based: oil is used, fish is not.
        case .strict: allowed = tradition == .orientalOrthodox ? [.oil] : []
        case .total: allowed = []
        }
        return FastRule(level: level, allowed: allowed, title: title, note: note)
    }

    // MARK: Periods

    /** The fasting seasons that touch `year`, in order. A season that runs into the next year belongs to its start. */
    static func periods(_ tradition: Tradition, _ year: Int) -> [FastPeriod] {
        let p = ChurchCalendar.pascha(tradition, year)
        var out: [FastPeriod] = []
        switch tradition {
        case .easternOrthodox:
            out.append(FastPeriod(id: "eo-lent", name: t("Great Lent & Holy Week", "Grote Vasten & Goede Week"),
                                  start: p.plusDays(-48), end: p.plusDays(-1),
                                  summary: t("From Clean Monday to Holy Saturday: no meat, dairy, eggs or fish; wine and oil on Saturdays and Sundays.",
                                             "Van Schone Maandag tot Stille Zaterdag: geen vlees, zuivel, eieren of vis; op zaterdag en zondag wijn en olie.")))
            // The Apostles' Fast starts on the Monday after All Saints and ends before Peter and Paul, so it can be short or missing.
            let apostlesStart = p.plusDays(57)
            let apostlesEnd = CivilDate(year, 6, 28)
            if apostlesStart <= apostlesEnd {
                out.append(FastPeriod(id: "eo-apostles", name: t("Apostles' Fast", "Apostelvasten"), start: apostlesStart, end: apostlesEnd,
                                      summary: t("Until the feast of Peter and Paul: fish on most days, a strict fast on Wednesdays and Fridays.",
                                                 "Tot het feest van Petrus en Paulus: op de meeste dagen vis, op woensdag en vrijdag streng vasten.")))
            }
            out.append(FastPeriod(id: "eo-dormition", name: t("Dormition Fast", "Vasten van de Moeder Gods"),
                                  start: CivilDate(year, 8, 1), end: CivilDate(year, 8, 14),
                                  summary: t("Two weeks before the Dormition: a strict fast, wine and oil at the weekend, fish on the Transfiguration.",
                                             "Twee weken voor het Ontslapen: streng vasten, in het weekend wijn en olie, vis op de Gedaanteverandering.")))
            out.append(FastPeriod(id: "eo-nativity", name: t("Nativity Fast", "Kerstvasten"),
                                  start: CivilDate(year, 11, 15), end: CivilDate(year, 12, 24),
                                  summary: t("Forty days before Christmas: fish on many days until 19 December, then a stricter fast.",
                                             "Veertig dagen voor Kerstmis: tot 19 december op veel dagen vis, daarna strenger.")))
        case .orientalOrthodox:
            out.append(FastPeriod(id: "oo-nineveh", name: t("Fast of Nineveh", "Vasten van Nineve"),
                                  start: p.plusDays(-69), end: p.plusDays(-67),
                                  summary: t("Three days of repentance with Jonah: a strict, plant-based fast without fish.",
                                             "Drie dagen van bekering met Jona: streng en plantaardig, zonder vis.")))
            out.append(FastPeriod(id: "oo-lent", name: t("Great Lent (55 days)", "Grote Vasten (55 dagen)"),
                                  start: p.plusDays(-55), end: p.plusDays(-1),
                                  summary: t("The preparation week, the Holy Forty Days and Holy Week: plant-based, without fish, abstaining from food until the afternoon.",
                                             "De voorbereidingsweek, de Heilige Veertig Dagen en de Goede Week: plantaardig, zonder vis, tot de middag niets eten.")))
            let apostlesStart = p.plusDays(50)
            let apostlesEnd = CivilDate(year, 7, 11)
            if apostlesStart <= apostlesEnd {
                out.append(FastPeriod(id: "oo-apostles", name: t("Apostles' Fast", "Apostelvasten"), start: apostlesStart, end: apostlesEnd,
                                      summary: t("From the day after Pentecost to the feast of the Apostles (5 Epip): plant-based, fish allowed.",
                                                 "Van de dag na Pinksteren tot het feest van de Apostelen (5 Epip): plantaardig, vis toegestaan.")))
            }
            out.append(FastPeriod(id: "oo-mary", name: t("Fast of St Mary", "Vasten van de heilige Maria"),
                                  start: CivilDate(year, 8, 7), end: CivilDate(year, 8, 21),
                                  summary: t("Fifteen days before the Assumption of St Mary (16 Mesori): plant-based, fish allowed.",
                                             "Vijftien dagen voor de Opneming van de heilige Maria (16 Mesori): plantaardig, vis toegestaan.")))
            out.append(FastPeriod(id: "oo-nativity", name: t("Nativity Fast (Kiahk)", "Kerstvasten (Kiahk)"),
                                  start: CivilDate(year, 11, 25), end: CivilDate(year + 1, 1, 6),
                                  summary: t("Forty-three days before the Nativity on 7 January: plant-based, fish allowed, a strict Paramoun on the eve.",
                                             "Drieënveertig dagen voor Kerstmis op 7 januari: plantaardig, vis toegestaan, strenge Paramoun op de vooravond.")))
        case .catholic:
            out.append(FastPeriod(id: "ca-lent", name: t("Lent", "Veertigdagentijd"), start: p.plusDays(-46), end: p.plusDays(-1),
                                  summary: t("From Ash Wednesday to Holy Saturday: prayer, fasting and almsgiving; no meat on Fridays.",
                                             "Van Aswoensdag tot Stille Zaterdag: gebed, vasten en delen; op vrijdag geen vlees.")))
            out.append(FastPeriod(id: "ca-advent", name: t("Advent", "Advent"), start: LiturgicalCalendar.advent(year), end: CivilDate(year, 12, 24),
                                  summary: t("Four weeks of watchful waiting for Christmas: a season of penance, without a set fast.",
                                             "Vier weken van waakzaam wachten op Kerstmis: een tijd van inkeer, zonder vaste vastenregel.")))
        }
        return out.sorted { $0.start < $1.start }
    }

    /** The season running on `date` (also one that started last year), if any. */
    static func period(_ tradition: Tradition, on date: CivilDate) -> FastPeriod? {
        (periods(tradition, date.year - 1) + periods(tradition, date.year)).first { $0.contains(date) }
    }

    /** The running season and those still to come, the next twelve months. */
    static func upcoming(_ tradition: Tradition, from date: CivilDate) -> [FastPeriod] {
        (periods(tradition, date.year - 1) + periods(tradition, date.year) + periods(tradition, date.year + 1))
            .filter { $0.end >= date && $0.start <= date.plusDays(365) }
    }

    // MARK: The rule of a day

    static func rule(_ tradition: Tradition, _ date: CivilDate) -> FastRule {
        switch tradition {
        case .easternOrthodox: eastern(date)
        case .orientalOrthodox: oriental(date)
        case .catholic: catholic(date)
        }
    }

    private static func eastern(_ d: CivilDate) -> FastRule {
        func r(_ l: FastLevel, _ title: L10n, _ note: L10n) -> FastRule { rule(l, title, note, tradition: .easternOrthodox) }
        let fromPascha = ChurchCalendar.orthodoxPascha(d.year).days(until: d)
        let weekday = d.isoWeekday
        let weekend = weekday >= 6
        let md = (d.month, d.day)

        if fromPascha == -2 {
            return r(.total, t("Holy Friday · total fast", "Goede Vrijdag · volledig vasten"),
                     t("No food at all, as far as one is able, until the burial of Christ is sung in the evening.",
                       "Zo mogelijk helemaal niets eten, tot de graflegging van Christus 's avonds is gezongen."))
        }
        if (1...6).contains(fromPascha) {
            return r(.fastFree, t("Bright Week · fast-free", "Lichte Week · vastenvrij"),
                     t("The week after Pascha is kept as one day of the Resurrection, without fasting.",
                       "De week na Pascha is één dag van de Verrijzenis, zonder vasten."))
        }
        if (50...56).contains(fromPascha) {
            return r(.fastFree, t("Week after Pentecost · fast-free", "Week na Pinksteren · vastenvrij"),
                     t("The week of the Holy Spirit is kept without fasting.", "De week van de Heilige Geest wordt zonder vasten gehouden."))
        }
        if (-69 ... -63).contains(fromPascha) {
            return r(.fastFree, t("Week of the Publican · fast-free", "Week van de Tollenaar · vastenvrij"),
                     t("No fast this week, so as not to boast of fasting like the Pharisee.",
                       "Deze week wordt niet gevast, om niet als de Farizeeër op het vasten te roemen."))
        }
        if (-55 ... -49).contains(fromPascha) {
            return r(.abstinence, t("Cheesefare Week · no meat", "Kaasweek · geen vlees"),
                     t("The last week before Lent: no meat, but dairy, eggs and fish are still eaten.",
                       "De laatste week voor de Vasten: geen vlees, maar zuivel, eieren en vis nog wel."))
        }
        if (md.0 == 12 && md.1 >= 25) || (md.0 == 1 && md.1 <= 4) {
            return r(.fastFree, t("Twelve Days of Christmas · fast-free", "Twaalf dagen van Kerstmis · vastenvrij"),
                     t("From Christmas to the eve of Theophany there is no fasting.", "Van Kerstmis tot de vooravond van Theofanie wordt niet gevast."))
        }
        // Great Lent and Holy Week.
        if (-48 ... -1).contains(fromPascha) {
            if md == (3, 25) || fromPascha == -7 {
                return r(.fish, t("Great Lent · fish allowed", "Grote Vasten · vis toegestaan"),
                         t("The Annunciation and Palm Sunday soften the fast: fish, wine and oil.",
                           "De Annunciatie en Palmzondag verzachten het vasten: vis, wijn en olie."))
            }
            if fromPascha == -1 || weekend || fromPascha == -8 {
                return r(.wineOil, t("Great Lent · wine and oil", "Grote Vasten · wijn en olie"),
                         t("On Saturdays and Sundays of Lent, wine and oil are allowed; still no meat, dairy, eggs or fish.",
                           "Op zaterdag en zondag in de Vasten mogen wijn en olie; nog steeds geen vlees, zuivel, eieren of vis."))
            }
            return r(.strict, t("Great Lent · strict fast", "Grote Vasten · streng vasten"),
                     t("A weekday of Lent: plain food without meat, dairy, eggs, fish, wine or oil.",
                       "Een weekdag in de Vasten: eenvoudig eten zonder vlees, zuivel, eieren, vis, wijn of olie."))
        }
        // Days that are always kept as a fast.
        if md == (8, 29) || md == (9, 14) || md == (1, 5) {
            return r(weekend ? .wineOil : .strict, t("Fast day", "Vastendag"),
                     md == (1, 5) ? t("The eve of Theophany is a strict fast.", "De vooravond van Theofanie is een strenge vastendag.")
                         : md == (8, 29) ? t("The Beheading of St John the Baptist is kept with fasting.", "De Onthoofding van Johannes de Doper wordt met vasten gehouden.")
                         : t("The Exaltation of the Cross is kept with fasting.", "De Kruisverheffing wordt met vasten gehouden."))
        }
        // The Apostles' Fast.
        if fromPascha >= 57 && d <= CivilDate(d.year, 6, 28) {
            return seasonal(.easternOrthodox, weekday, t("Apostles' Fast", "Apostelvasten"), fishDays: [2, 4, 6, 7])
        }
        // The Dormition Fast.
        if d.month == 8 && d.day <= 14 {
            if d.day == 6 {
                return r(.fish, t("Transfiguration · fish allowed", "Gedaanteverandering · vis toegestaan"),
                         t("The feast in the Dormition Fast allows fish, wine and oil.", "Het feest midden in de vasten staat vis, wijn en olie toe."))
            }
            return seasonal(.easternOrthodox, weekday, t("Dormition Fast", "Vasten van de Moeder Gods"), fishDays: [])
        }
        // The Nativity Fast: lighter until 19 December, then stricter.
        if (d.month == 11 && d.day >= 15) || (d.month == 12 && d.day <= 24) {
            if md == (11, 21) {
                return r(.fish, t("Entry of the Theotokos · fish allowed", "Intrede van de Moeder Gods · vis toegestaan"),
                         t("The feast in the Nativity Fast allows fish, wine and oil.", "Het feest in de Kerstvasten staat vis, wijn en olie toe."))
            }
            if md == (12, 24) {
                return r(.strict, t("Eve of the Nativity · strict fast", "Kerstavond · streng vasten"),
                         t("A strict fast until the first star, or until the evening liturgy.", "Streng vasten tot de eerste ster, of tot de avondliturgie."))
            }
            let late = d.month == 12 && d.day >= 20
            return seasonal(.easternOrthodox, weekday, t("Nativity Fast", "Kerstvasten"), fishDays: late ? [] : [2, 4, 6, 7])
        }
        if weekday == 3 || weekday == 5 {
            return r(.strict, weekday == 3 ? t("Wednesday fast", "Woensdagvasten") : t("Friday fast", "Vrijdagvasten"),
                     weekday == 3 ? t("In memory of the betrayal of Christ: no meat, dairy, eggs or fish; many keep also from wine and oil.",
                                      "Ter herinnering aan het verraad van Christus: geen vlees, zuivel, eieren of vis; velen laten ook wijn en olie staan.")
                         : t("In memory of the Crucifixion: no meat, dairy, eggs or fish; many keep also from wine and oil.",
                             "Ter herinnering aan de Kruisiging: geen vlees, zuivel, eieren of vis; velen laten ook wijn en olie staan."))
        }
        return r(.none, t("No fast today", "Vandaag geen vasten"),
                 t("An ordinary day: everything may be eaten, with thanksgiving.", "Een gewone dag: alles mag, met dankbaarheid."))
    }

    /** A day in one of the longer Orthodox fasts: strict on Wednesday and Friday, wine and oil on Monday and the weekend, fish where the season allows. */
    private static func seasonal(_ tradition: Tradition, _ weekday: Int, _ name: L10n, fishDays: Set<Int>) -> FastRule {
        if weekday == 3 || weekday == 5 {
            return rule(.strict, t("\(name.en) · strict fast", "\(name.nl) · streng vasten"),
                        t("Wednesday or Friday in the fast: no meat, dairy, eggs, fish, wine or oil.",
                          "Woensdag of vrijdag in de vasten: geen vlees, zuivel, eieren, vis, wijn of olie."), tradition: tradition)
        }
        if fishDays.contains(weekday) {
            return rule(.fish, t("\(name.en) · fish allowed", "\(name.nl) · vis toegestaan"),
                        t("Fish, wine and oil are allowed today; no meat, dairy or eggs.",
                          "Vandaag mogen vis, wijn en olie; geen vlees, zuivel of eieren."), tradition: tradition)
        }
        if weekday == 1 || weekday >= 6 {
            return rule(.wineOil, t("\(name.en) · wine and oil", "\(name.nl) · wijn en olie"),
                        t("Wine and oil are allowed today; no meat, dairy, eggs or fish.",
                          "Vandaag mogen wijn en olie; geen vlees, zuivel, eieren of vis."), tradition: tradition)
        }
        return rule(.strict, t("\(name.en) · strict fast", "\(name.nl) · streng vasten"),
                    t("A strict day of the fast: no meat, dairy, eggs, fish, wine or oil.",
                      "Een strenge dag van de vasten: geen vlees, zuivel, eieren, vis, wijn of olie."), tradition: tradition)
    }

    private static func oriental(_ d: CivilDate) -> FastRule {
        func r(_ l: FastLevel, _ title: L10n, _ note: L10n) -> FastRule { rule(l, title, note, tradition: .orientalOrthodox) }
        let fromPascha = ChurchCalendar.orthodoxPascha(d.year).days(until: d)
        let weekday = d.isoWeekday
        let md = (d.month, d.day)

        if fromPascha == -2 {
            return r(.total, t("Good Friday · total fast", "Goede Vrijdag · volledig vasten"),
                     t("Many keep from all food and drink until after the evening prayers.", "Velen eten en drinken niets tot na de avondgebeden."))
        }
        if (0...49).contains(fromPascha) {
            return r(.fastFree, t("Holy Fifty Days · fast-free", "Heilige Vijftig Dagen · vastenvrij"),
                     t("From the Resurrection to Pentecost there is no fasting, not even on Wednesdays and Fridays.",
                       "Van de Verrijzenis tot Pinksteren wordt niet gevast, ook niet op woensdag en vrijdag."))
        }
        if fromPascha == -1 {
            // Joyous Saturday, the one Saturday of the year without food and drink (copticheritage.org, Fasting.kt).
            return r(.total, t("Joyous Saturday · strict", "Sabbat van het Licht · streng"),
                     t("The one Saturday of the year kept without food and drink, from Good Friday until the Paschal liturgy.",
                       "De enige zaterdag van het jaar zonder eten en drinken, van Goede Vrijdag tot de paasliturgie."))
        }
        if (-69 ... -67).contains(fromPascha) {
            return r(.strict, t("Fast of Nineveh · strict", "Vasten van Nineve · streng"),
                     t("A plant-based fast without fish; many eat nothing until the evening.", "Plantaardig en zonder vis; velen eten niets tot de avond."))
        }
        if (-55 ... -1).contains(fromPascha) {
            return r(.strict, t("Great Lent · strict", "Grote Vasten · streng"),
                     t("Plant-based, without fish, and nothing to eat until the afternoon (except on Saturdays and Sundays).",
                       "Plantaardig, zonder vis, en tot de middag niets eten (behalve op zaterdag en zondag)."))
        }
        if let strictDay = copticParamoun(d) {
            if strictDay {
                return r(.strict, t("Paramoun · strict", "Paramoun · streng"),
                         t("The eve of the feast is kept with a strict fast until the evening.", "De vooravond van het feest wordt streng gevast tot de avond."))
            }
            return r(.wineOil, t("Paramoun · fast", "Paramoun · vasten"),
                     t("The eve falls on a weekend, which is never a strict fast day: the Friday before is the strict day, and the days up to the feast are kept plant-based.",
                       "De vooravond valt in het weekend, dat nooit een strenge vastendag is: de vrijdag ervoor is de strenge dag, en de dagen tot het feest blijven plantaardig."))
        }
        if md.0 == 1 && md.1 >= 7 && d <= copticTheophany(d.year) {
            return r(.fastFree, t("From Nativity to Theophany · fast-free", "Van Kerstmis tot Theofanie · vastenvrij"),
                     t("Between the two feasts there is no fasting, apart from the Paramoun.", "Tussen de twee feesten wordt niet gevast, behalve op de Paramoun."))
        }
        if let season = Self.period(.orientalOrthodox, on: d), ["oo-apostles", "oo-mary", "oo-nativity"].contains(season.id) {
            if weekday == 3 || weekday == 5 {
                return r(.strict, t("\(season.name.en) · Wednesday or Friday", "\(season.name.nl) · woensdag of vrijdag"),
                         t("Plant-based and without fish on the fast's Wednesdays and Fridays.", "Op woensdag en vrijdag in de vasten plantaardig en zonder vis."))
            }
            return r(.fish, t("\(season.name.en) · fish allowed", "\(season.name.nl) · vis toegestaan"),
                     t("Plant-based, with fish allowed; no meat, dairy or eggs.", "Plantaardig, vis toegestaan; geen vlees, zuivel of eieren."))
        }
        if weekday == 3 || weekday == 5 {
            return r(.strict, weekday == 3 ? t("Wednesday fast", "Woensdagvasten") : t("Friday fast", "Vrijdagvasten"),
                     t("Plant-based and without fish, often with nothing to eat until noon.", "Plantaardig en zonder vis, vaak tot de middag niets eten."))
        }
        return r(.none, t("No fast today", "Vandaag geen vasten"),
                 t("An ordinary day: everything may be eaten, with thanksgiving.", "Een gewone dag: alles mag, met dankbaarheid."))
    }

    /**
     * Theophany in the Coptic Church: 11 Tobi, which is 19 January, or 20 January in the year after a Coptic leap year
     * (2024, 2028), the same date the liturgical calendar uses (Fasting.kt).
     */
    static func copticTheophany(_ year: Int) -> CivilDate {
        (18...21).map { CivilDate(year, 1, $0) }.first { c in
            let coptic = LiturgicalCalendar.coptic(c)
            return coptic.month == 5 && coptic.day == 11
        } ?? CivilDate(year, 1, 19)
    }

    /**
     * The paramoun before the Nativity (7 January) and Theophany: nil outside it, true on the strict day, false on a
     * weekend day of it. The eve is strict until sunset; when it falls on a Saturday or Sunday, which cannot be strict
     * fast days, the Friday before is the strict day and the paramoun runs from that Friday to the eve
     * (copticchurch.net synaxarium, 10 Tobi).
     */
    static func copticParamoun(_ d: CivilDate) -> Bool? {
        for feast in [CivilDate(d.year, 1, 7), copticTheophany(d.year)] {
            let eve = feast.plusDays(-1)
            var first = eve
            while first.isoWeekday >= 6 { first = first.plusDays(-1) }
            if d >= first && d <= eve { return d.isoWeekday < 6 }
        }
        return nil
    }

    private static func catholic(_ d: CivilDate) -> FastRule {
        func r(_ l: FastLevel, _ title: L10n, _ note: L10n) -> FastRule { rule(l, title, note, tradition: .catholic) }
        let fromPascha = ChurchCalendar.westernEaster(d.year).days(until: d)
        let weekday = d.isoWeekday
        let solemnity = LiturgicalCalendar.feasts(.catholic, d).contains { $0.rank == .great }

        if fromPascha == -46 || fromPascha == -2 {
            return r(.abstinence, fromPascha == -46 ? t("Ash Wednesday · fast and abstinence", "Aswoensdag · vasten en onthouding")
                         : t("Good Friday · fast and abstinence", "Goede Vrijdag · vasten en onthouding"),
                     t("No meat, and one full meal with two small ones (from 18 to 59; abstinence from 14).",
                       "Geen vlees, en één volle maaltijd met twee kleine (van 18 tot 59 jaar; onthouding vanaf 14)."))
        }
        if fromPascha == -1 {
            return r(.abstinence, t("Holy Saturday · paschal fast", "Stille Zaterdag · paasvasten"),
                     t("The fast of Good Friday may be kept until the Easter Vigil.", "Het vasten van Goede Vrijdag mag doorgaan tot de Paaswake."))
        }
        if weekday == 5 && !solemnity && !(0...7).contains(fromPascha) {
            let lent = (-45 ... -3).contains(fromPascha)
            return r(.abstinence, lent ? t("Friday of Lent · abstinence", "Vrijdag in de Vasten · onthouding") : t("Friday · abstinence or penance", "Vrijdag · onthouding of boete"),
                     lent ? t("No meat on the Fridays of Lent.", "Op de vrijdagen in de Veertigdagentijd geen vlees.")
                          : t("Fridays recall the Passion: keep from meat, or another penance your bishops allow.",
                              "De vrijdag gedenkt het Lijden: laat vlees staan, of doe een andere boete die je bisschoppen toestaan."))
        }
        if (-45 ... -1).contains(fromPascha) {
            return r(.none, t("Lent · a season of penance", "Veertigdagentijd · tijd van inkeer"),
                     t("No set fast today, but Lent invites prayer, fasting and almsgiving.", "Vandaag geen vaste regel, maar de Vasten nodigt uit tot gebed, vasten en delen."))
        }
        return r(.none, t("No fast today", "Vandaag geen vasten"),
                 t("Before Communion keep one hour's fast from food and drink (water and medicine excepted).",
                   "Vóór de communie één uur niets eten of drinken (water en medicijnen uitgezonderd)."))
    }
}
