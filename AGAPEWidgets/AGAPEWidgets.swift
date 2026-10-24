import AppIntents
import SwiftUI
import WidgetKit

@main
struct AgapeWidgetBundle: WidgetBundle {
    var body: some Widget {
        VerseWidget()
        DayWidget()
    }
}

// MARK: Configuration

enum ChurchChoice: String, AppEnum {
    case automatic, easternOrthodox, orientalOrthodox, catholic

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Church"
    static var caseDisplayRepresentations: [ChurchChoice: DisplayRepresentation] = [
        .automatic: "As in the app",
        .easternOrthodox: "Eastern Orthodox",
        .orientalOrthodox: "Oriental Orthodox",
        .catholic: "Catholic",
    ]

    var tradition: Tradition? {
        switch self {
        case .automatic: nil
        case .easternOrthodox: .easternOrthodox
        case .orientalOrthodox: .orientalOrthodox
        case .catholic: .catholic
        }
    }
}

enum LanguageChoice: String, AppEnum {
    case automatic, english, dutch

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Language"
    static var caseDisplayRepresentations: [LanguageChoice: DisplayRepresentation] = [
        .automatic: "As in the app",
        .english: "English",
        .dutch: "Nederlands",
    ]

    var language: AppLanguage? {
        switch self {
        case .automatic: nil
        case .english: .english
        case .dutch: .dutch
        }
    }
}

struct AgapeWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "AGAPE"
    static var description = IntentDescription("Choose the Church and the language of the widget.")

    @Parameter(title: "Church", default: .automatic)
    var church: ChurchChoice

    @Parameter(title: "Language", default: .automatic)
    var language: LanguageChoice

    /** The widget's own choice first, then the app's (through the App Group), then Eastern Orthodox. */
    var tradition: Tradition { church.tradition ?? WidgetShare.tradition ?? .easternOrthodox }

    /** The widget's own choice first, then the app's, then the phone's language. */
    var appLanguage: AppLanguage {
        if let chosen = language.language ?? WidgetShare.language { return chosen }
        return Locale.current.language.languageCode?.identifier == "nl" ? .dutch : .english
    }
}

// MARK: Data

/** The app's own content, read from the containing app bundle. Opened once per widget process. */
enum WidgetData {
    static let content = ContentRepository()
    static let saints = SaintsRepository(content: content)
    static let bible = BibleRepository()
}

struct DayEntry: TimelineEntry {
    let date: Date
    let day: CivilDate
    let tradition: Tradition
    let language: AppLanguage
    let verseLabel: String
    let verseText: String
    let verseURL: URL
    let saint: SaintOfDay?
    let status: LiturgicalDayStatus
    let fast: FastRule

    func t(_ en: String, _ nl: String) -> String { language == .dutch ? nl : en }

    static func make(_ date: Date, _ config: AgapeWidgetIntent) async -> DayEntry {
        let day = CivilDate(date)
        let tradition = config.tradition
        let language = config.appLanguage
        let ref = WidgetData.content.verseOfDay(tradition, day.date).flatMap(Passage.parse)
        var text = ""
        if let ref { text = await WidgetData.bible.passageText(ref, language) }
        let url = ref.flatMap { URL(string: "agape://bible/\($0.book)/\($0.chapter)?verse=\($0.startVerse ?? 1)") }
        return DayEntry(
            date: date, day: day, tradition: tradition, language: language,
            verseLabel: ref.map { WidgetData.content.passageLabel($0, language) } ?? "",
            verseText: text.isEmpty ? (language == .dutch ? "Want alzo lief heeft God de wereld gehad…" : "For God so loved the world…") : text,
            verseURL: url ?? URL(string: "agape://home")!,
            saint: WidgetData.saints.forDate(tradition, language, day),
            status: LiturgicalCalendar.dayStatus(tradition, day),
            fast: Fasting.rule(tradition, day)
        )
    }
}

struct DayProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DayEntry {
        let day = CivilDate()
        return DayEntry(
            date: Date(), day: day, tradition: .easternOrthodox, language: .english,
            verseLabel: "John 3:16", verseText: "For God so loved the world, that he gave his one and only Son…",
            verseURL: URL(string: "agape://home")!, saint: nil,
            status: LiturgicalCalendar.dayStatus(.easternOrthodox, day), fast: Fasting.rule(.easternOrthodox, day)
        )
    }

    func snapshot(for configuration: AgapeWidgetIntent, in context: Context) async -> DayEntry {
        await DayEntry.make(Date(), configuration)
    }

    /** Today now, tomorrow from midnight, and a fresh timeline the midnight after. */
    func timeline(for configuration: AgapeWidgetIntent, in context: Context) async -> Timeline<DayEntry> {
        let calendar = Calendar.current
        let now = Date()
        let midnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        let next = calendar.date(byAdding: .day, value: 1, to: midnight) ?? midnight
        let today = await DayEntry.make(now, configuration)
        let tomorrow = await DayEntry.make(midnight, configuration)
        return Timeline(entries: [today, tomorrow], policy: .after(next))
    }
}

// MARK: Widgets

struct VerseWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "agape.verse", intent: AgapeWidgetIntent.self, provider: DayProvider()) { entry in
            VerseWidgetView(entry: entry)
        }
        .configurationDisplayName("Verse of the day")
        .description("A verse from Scripture for today.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct DayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "agape.day", intent: AgapeWidgetIntent.self, provider: DayProvider()) { entry in
            DayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today in the Church")
        .description("The saint or feast of the day and today's fast.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}
