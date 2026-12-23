import Foundation

/** What Home shows of one day (HomeSnapshot on Android). */
struct HomeDay {
    /** The hours of the Church's prayer book, for the hour of now. */
    let hours: [PrayerHour]
    let verse: Passage?
    let verseText: String
    let saint: SaintOfDay?
    /** The readings of the bundled calendar; empty on days it has none for. */
    let readings: [Passage]

    /**
     * Works a day out, away from the main thread, and reads everything else Home needs for its first frame: the canon, the
     * plans and the pictures. The two big files (the prayer book and the saints) are read side by side.
     */
    static func prepare(_ tradition: Tradition, _ language: AppLanguage, _ date: CivilDate, content: ContentRepository,
                        saints: SaintsRepository, bible: BibleRepository) async -> HomeDay {
        async let readBook = content.prayerBook(tradition)
        async let foundSaint = saints.forDate(tradition, language, date)
        let verse = content.verseOfDay(tradition, date.date).flatMap(Passage.parse)
        let verseText = if let verse { await bible.passageText(verse, language) } else { "" }
        _ = (content.canon(tradition, language).count, content.recommendedPlan(tradition, date) != nil)
        let hours = await readBook?.hours ?? []
        let saint = await foundSaint
        var seen = Set<String>()
        let readings = saints.day(tradition, date).readings
            .compactMap { $0.ref.flatMap(Passage.parse) }
            .filter { seen.insert($0.description).inserted }
        // Decoded here too, so they stand there together with the words.
        let background = content.background(for: date.date, tradition: tradition)
        for picture in [background?.file, saint?.icon?.file].compactMap({ $0 }) { _ = await BundledImages.shared.load(picture) }
        return HomeDay(hours: hours, verse: verse, verseText: verseText, saint: saint, readings: readings)
    }
}
