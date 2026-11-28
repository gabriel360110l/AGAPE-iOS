import Foundation

/** The four sets of mysteries, and the weekday on which each is usually prayed (Rosarium Virginis Mariae, 2002). */
enum MysterySet: Int, CaseIterable {
    case joyful, luminous, sorrowful, glorious

    var title: L10n {
        switch self {
        case .joyful: L10n(en: "The Joyful Mysteries", nl: "De blijde geheimen")
        case .luminous: L10n(en: "The Luminous Mysteries", nl: "De geheimen van het licht")
        case .sorrowful: L10n(en: "The Sorrowful Mysteries", nl: "De droevige geheimen")
        case .glorious: L10n(en: "The Glorious Mysteries", nl: "De glorievolle geheimen")
        }
    }

    var shortKey: String {
        switch self {
        case .joyful: "rosary_joyful"
        case .luminous: "rosary_luminous"
        case .sorrowful: "rosary_sorrowful"
        case .glorious: "rosary_glorious"
        }
    }

    /** By ISO weekday, Monday = 1. */
    static func forDay(_ isoWeekday: Int) -> MysterySet {
        switch isoWeekday {
        case 1, 6: .joyful
        case 4: .luminous
        case 2, 5: .sorrowful
        default: .glorious
        }
    }

    static var today: MysterySet { forDay(CivilDate().isoWeekday) }
}

/**
 * One mystery: its title, the passage to read before its decade, and its fruit (the grace asked for while it is
 * prayed). The Assumption has no narrative in Scripture; its passage is the Magnificat's "all generations will call
 * me blessed" (Luke 1:48-49). RosaryTests checks that every passage opens.
 */
struct Mystery {
    let title: L10n
    let passage: String?
    let fruit: L10n
}

enum RosaryPrayer {
    case signOfTheCross, apostlesCreed, ourFather, hailMary, gloryBe, fatima, hailHolyQueen, closingPrayer

    var title: L10n {
        switch self {
        case .signOfTheCross: L10n(en: "The Sign of the Cross", nl: "Het kruisteken")
        case .apostlesCreed: L10n(en: "The Apostles' Creed", nl: "De apostolische geloofsbelijdenis")
        case .ourFather: L10n(en: "Our Father", nl: "Onze Vader")
        case .hailMary: L10n(en: "Hail Mary", nl: "Weesgegroet")
        case .gloryBe: L10n(en: "Glory Be", nl: "Eer aan de Vader")
        case .fatima: L10n(en: "O my Jesus", nl: "O mijn Jezus")
        case .hailHolyQueen: L10n(en: "Hail, Holy Queen", nl: "Salve Regina")
        case .closingPrayer: L10n(en: "Closing prayer", nl: "Slotgebed")
        }
    }

    var text: L10n {
        switch self {
        case .signOfTheCross:
            L10n(en: "In the name of the Father, and of the Son, and of the Holy Spirit. Amen.",
                 nl: "In de naam van de Vader en de Zoon en de heilige Geest. Amen.")
        case .apostlesCreed:
            L10n(en: "I believe in God, the Father almighty, Creator of heaven and earth, and in Jesus Christ, his only Son, our Lord, who was conceived by the Holy Spirit, born of the Virgin Mary, suffered under Pontius Pilate, was crucified, died and was buried; he descended into hell; on the third day he rose again from the dead; he ascended into heaven, and is seated at the right hand of God the Father almighty; from there he will come to judge the living and the dead. I believe in the Holy Spirit, the holy catholic Church, the communion of saints, the forgiveness of sins, the resurrection of the body, and life everlasting. Amen.",
                 nl: "Ik geloof in God, de almachtige Vader, Schepper van hemel en aarde. En in Jezus Christus, zijn enige Zoon, onze Heer, die ontvangen is van de heilige Geest, geboren uit de maagd Maria; die geleden heeft onder Pontius Pilatus, is gekruisigd, gestorven en begraven; die nedergedaald is ter helle, de derde dag verrezen uit de doden; die opgestegen is ten hemel, zit aan de rechterhand van God, de almachtige Vader; vandaar zal Hij komen oordelen de levenden en de doden. Ik geloof in de heilige Geest; de heilige katholieke Kerk, de gemeenschap van de heiligen; de vergeving van de zonden; de verrijzenis van het lichaam; en het eeuwig leven. Amen.")
        case .ourFather:
            L10n(en: "Our Father, who art in heaven, hallowed be thy name; thy kingdom come, thy will be done on earth as it is in heaven. Give us this day our daily bread, and forgive us our trespasses, as we forgive those who trespass against us; and lead us not into temptation, but deliver us from evil. Amen.",
                 nl: "Onze Vader, die in de hemel zijt, uw naam worde geheiligd, uw rijk kome, uw wil geschiede op aarde zoals in de hemel. Geef ons heden ons dagelijks brood en vergeef ons onze schulden, zoals ook wij vergeven aan onze schuldenaren, en breng ons niet in beproeving, maar verlos ons van het kwade. Amen.")
        case .hailMary:
            L10n(en: "Hail, Mary, full of grace, the Lord is with thee. Blessed art thou among women and blessed is the fruit of thy womb, Jesus. Holy Mary, Mother of God, pray for us sinners, now and at the hour of our death. Amen.",
                 nl: "Wees gegroet, Maria, vol van genade, de Heer is met u. Gij zijt de gezegende onder de vrouwen en gezegend is Jezus, de vrucht van uw schoot. Heilige Maria, Moeder van God, bid voor ons, zondaars, nu en in het uur van onze dood. Amen.")
        case .gloryBe:
            L10n(en: "Glory be to the Father and to the Son and to the Holy Spirit, as it was in the beginning is now, and ever shall be world without end. Amen.",
                 nl: "Eer aan de Vader en de Zoon en de heilige Geest, zoals het was in het begin en nu en altijd en in de eeuwen der eeuwen. Amen.")
        case .fatima:
            L10n(en: "O my Jesus, forgive us our sins, save us from the fires of hell, lead all souls to heaven, especially those who have most need of your mercy.",
                 nl: "O mijn Jezus, vergeef ons onze zonden, behoed ons voor het vuur van de hel, breng alle zielen naar de hemel, vooral diegenen die Uw barmhartigheid het meeste nodig hebben.")
        case .hailHolyQueen:
            L10n(en: "Hail, holy Queen, Mother of mercy, our life, our sweetness and our hope. To thee do we cry, poor banished children of Eve; to thee do we send up our sighs, mourning and weeping in this valley of tears. Turn then, most gracious advocate, thine eyes of mercy toward us, and after this our exile show unto us the blessed fruit of thy womb, Jesus. O clement, O loving, O sweet Virgin Mary.\nV. Pray for us, O holy Mother of God.\nR. That we may be made worthy of the promises of Christ.",
                 nl: "Wees gegroet, Koningin, Moeder van barmhartigheid, ons leven, onze vreugde en onze hoop, wees gegroet. Tot u roepen wij, ballingen, kinderen van Eva; tot u smeken wij, zuchtend en wenend in dit dal van tranen. Daarom dan, onze voorspreekster, sla op ons uw barmhartige ogen, en toon ons na deze ballingschap Jezus, de gezegende vrucht van uw schoot. O goedertieren, o liefdevolle, o zoete Maagd Maria.\nV. Bid voor ons, heilige Moeder van God.\nA. Opdat wij de beloften van Christus waardig worden.")
        case .closingPrayer:
            L10n(en: "Let us pray. O God, whose only-begotten Son, by his life, death and resurrection, has purchased for us the rewards of eternal life, grant, we beseech thee, that, meditating upon these mysteries of the most holy Rosary of the Blessed Virgin Mary, we may imitate what they contain and obtain what they promise. Through the same Christ our Lord. Amen.",
                 nl: "Laat ons bidden. God, uw eniggeboren Zoon heeft door zijn leven, dood en verrijzenis voor ons het eeuwig leven verworven. Wij bidden U: geef dat wij, terwijl wij deze geheimen van de heilige rozenkrans van de heilige Maagd Maria overwegen, navolgen wat zij bevatten en verkrijgen wat zij beloven. Door Christus onze Heer. Amen.")
        }
    }
}

enum BeadKind { case crucifix, large, small, medal }

/**
 * One step of the Rosary: the bead it is prayed on and its prayers. `decade` is the mystery the step belongs to (0–4),
 * or nil before the first and after the last. A step with `announce` opens a decade: the mystery is named before its
 * Our Father. `count` is the Hail Mary's place in its group (1–10, or 1–3 on the pendant).
 */
struct RosaryStep {
    let bead: Int
    let prayers: [RosaryPrayer]
    var decade: Int? = nil
    var announce = false
    var count = 0
    var intention: L10n? = nil
}

/**
 * The Rosary as beads and steps (Rosary.kt). Beads are numbered from the crucifix up the pendant to the medal, then
 * round the loop: crucifix 0, Our Father bead 1, three Hail Mary beads 2–4, Our Father bead 5, medal 6, and then for
 * each decade ten small beads followed (between decades) by one large bead.
 */
enum Rosary {
    static let crucifix = 0
    static let medal = 6
    static let loopStart = 7
    static let beadCount = loopStart + 5 * 10 + 4

    /** The bead of the `i`-th Hail Mary (0–9) of decade `d` (0–4). */
    static func decadeBead(_ d: Int, _ i: Int) -> Int { loopStart + d * 11 + i }

    /** The large bead after decade `d` (0–3); after the last decade the medal closes the loop. */
    static func largeBead(after d: Int) -> Int { d < 4 ? loopStart + d * 11 + 10 : medal }

    static func kind(_ bead: Int) -> BeadKind {
        if bead == crucifix { return .crucifix }
        if bead == medal { return .medal }
        if bead == 1 || bead == 5 { return .large }
        if bead < loopStart { return .small }
        return (bead - loopStart) % 11 == 10 ? .large : .small
    }

    private static let virtues = [
        L10n(en: "For an increase of faith", nl: "Om een groter geloof"),
        L10n(en: "For an increase of hope", nl: "Om een sterkere hoop"),
        L10n(en: "For an increase of love", nl: "Om een vuriger liefde"),
    ]

    static let steps: [RosaryStep] = {
        var out: [RosaryStep] = [
            RosaryStep(bead: crucifix, prayers: [.signOfTheCross]),
            RosaryStep(bead: crucifix, prayers: [.apostlesCreed]),
            RosaryStep(bead: 1, prayers: [.ourFather]),
        ]
        for i in 0..<3 { out.append(RosaryStep(bead: 2 + i, prayers: [.hailMary], count: i + 1, intention: virtues[i])) }
        out.append(RosaryStep(bead: 5, prayers: [.gloryBe]))
        out.append(RosaryStep(bead: 5, prayers: [.ourFather], decade: 0, announce: true))
        for d in 0..<5 {
            for i in 0..<10 { out.append(RosaryStep(bead: decadeBead(d, i), prayers: [.hailMary], decade: d, count: i + 1)) }
            out.append(RosaryStep(bead: largeBead(after: d), prayers: [.gloryBe, .fatima], decade: d))
            if d < 4 { out.append(RosaryStep(bead: largeBead(after: d), prayers: [.ourFather], decade: d + 1, announce: true)) }
        }
        out.append(RosaryStep(bead: medal, prayers: [.hailHolyQueen]))
        out.append(RosaryStep(bead: medal, prayers: [.closingPrayer]))
        out.append(RosaryStep(bead: medal, prayers: [.signOfTheCross]))
        return out
    }()

    /** The first step prayed on `bead`. */
    /** The prayers said on a step; the Fatima prayer only when the reader keeps it (My day of prayer). */
    static func shown(_ step: RosaryStep, fatima: Bool) -> [RosaryPrayer] {
        fatima ? step.prayers : step.prayers.filter { $0 != .fatima }
    }

    static func firstStep(on bead: Int) -> Int { steps.firstIndex { $0.bead == bead } ?? 0 }

    static func mysteries(_ set: MysterySet) -> [Mystery] {
        func m(_ en: String, _ nl: String, _ passage: String, _ fruitEn: String, _ fruitNl: String) -> Mystery {
            Mystery(title: L10n(en: en, nl: nl), passage: passage, fruit: L10n(en: fruitEn, nl: fruitNl))
        }
        switch set {
        case .joyful:
            return [
                m("The Annunciation", "De boodschap van de engel aan Maria", "LUK 1:26-38", "Humility", "Nederigheid"),
                m("The Visitation", "Maria bezoekt haar nicht Elisabet", "LUK 1:39-56", "Love of neighbour", "Naastenliefde"),
                m("The Nativity", "De geboorte van Jezus in Betlehem", "LUK 2:1-20", "Poverty of spirit", "Armoede van geest"),
                m("The Presentation in the Temple", "Jezus wordt in de tempel opgedragen", "LUK 2:22-38", "Obedience", "Gehoorzaamheid"),
                m("The Finding in the Temple", "Jezus wordt teruggevonden in de tempel", "LUK 2:41-52", "Joy in finding Jesus", "Vreugde om Jezus te vinden"),
            ]
        case .luminous:
            return [
                m("The Baptism in the Jordan", "Het doopsel van Jezus in de Jordaan", "MAT 3:13-17", "Openness to the Holy Spirit", "Openheid voor de heilige Geest"),
                m("The Wedding at Cana", "De bruiloft te Kana", "JHN 2:1-11", "To Jesus through Mary", "Door Maria naar Jezus"),
                m("The Proclamation of the Kingdom", "De verkondiging van het Rijk Gods", "MRK 1:14-15", "Conversion and trust in God", "Bekering en vertrouwen op God"),
                m("The Transfiguration", "De gedaanteverandering op de berg", "LUK 9:28-36", "Desire for holiness", "Verlangen naar heiligheid"),
                m("The Institution of the Eucharist", "De instelling van de eucharistie", "LUK 22:14-20", "Adoration", "Aanbidding"),
            ]
        case .sorrowful:
            return [
                m("The Agony in the Garden", "De doodsangst van Jezus in de hof", "LUK 22:39-46", "Sorrow for sin", "Berouw over de zonde"),
                m("The Scourging at the Pillar", "Jezus wordt gegeseld", "JHN 19:1", "Purity", "Zuiverheid"),
                m("The Crowning with Thorns", "Jezus wordt met doornen gekroond", "MAT 27:27-31", "Moral courage", "Moed om het goede te doen"),
                m("The Carrying of the Cross", "Jezus draagt het kruis", "JHN 19:16-17", "Patience", "Geduld"),
                m("The Crucifixion", "Jezus sterft aan het kruis", "LUK 23:33-46", "Perseverance", "Volharding"),
            ]
        case .glorious:
            return [
                m("The Resurrection", "De verrijzenis van Jezus", "MAT 28:1-10", "Faith", "Geloof"),
                m("The Ascension", "De hemelvaart van Jezus", "ACT 1:6-11", "Hope", "Hoop"),
                m("The Descent of the Holy Spirit", "De nederdaling van de heilige Geest", "ACT 2:1-4", "Love of God", "Liefde tot God"),
                m("The Assumption of Mary", "De tenhemelopneming van Maria", "LUK 1:48-49", "The grace of a holy death", "De genade van een zalige dood"),
                m("The Coronation of Mary", "De kroning van Maria", "REV 12:1", "Trust in Mary's intercession", "Vertrouwen op de voorspraak van Maria"),
            ]
        }
    }
}
