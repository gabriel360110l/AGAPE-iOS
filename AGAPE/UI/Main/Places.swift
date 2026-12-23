import Foundation

/**
 * Where the reader was in the Bible: the chapter, and the verse at the top of the page (0 = the chapter's title). The
 * reader turns to other chapters without opening a new page, so it also says which chapter the page was opened with.
 */
struct ReaderPlace: Codable, Equatable {
    let openedBook: String
    let openedChapter: Int
    let book: String
    let chapter: Int
    let verse: Int
}

/** The last place in the app, kept between launches: the tab, and the pages open on it (Places.kt). */
struct LastPlace: Codable, Equatable {
    let tab: AppTab
    let pages: [Route]

    /**
     * How it opens again. A quiz half done is not reopened, nor anything opened from it, and a verse picture comes back
     * without asking for a photo again. A chapter opens where it was left, not at the verse it was first opened on, so no
     * verse lights up again: the one on top, and the ones below it that a cross-reference was followed from.
     */
    func reopened(_ readings: [ReaderPlace]) -> LastPlace {
        let kept = pages.prefix { if case .quiz = $0 { false } else { true } }
        let pages = kept.map { page -> Route in
            switch page {
            case let .verseDay(date, _):
                return .verseDay(date: date, pick: false)
            case let .reader(book, chapter, _, _):
                let left = readings.first { $0.openedBook == book && $0.openedChapter == chapter }
                return left.map { .reader(book: $0.book, chapter: $0.chapter, at: $0.verse) } ?? page
            default:
                return page
            }
        }
        return LastPlace(tab: tab, pages: pages)
    }
}

/** Keeps the last place on this phone, for the next launch: the open pages, and the place in the chapters read last. */
final class LastPlaceStore {
    private let defaults: UserDefaults
    /** Newest first, one for each chapter a page was opened with. */
    private lazy var readings: [ReaderPlace] = read("last_reading", as: [ReaderPlace].self) ?? []

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /** The pages to open again; nil when nothing was kept or it can no longer be read (a page renamed or removed). */
    func restore() -> LastPlace? { read("last_place", as: LastPlace.self)?.reopened(readings) }

    func save(_ place: LastPlace) { write(place, "last_place") }

    /** Asked for again and again while a chapter is on screen; written only when the place changed. */
    func save(_ reading: ReaderPlace) {
        guard reading != readings.first else { return }
        let others = readings.filter { $0.openedBook != reading.openedBook || $0.openedChapter != reading.openedChapter }
        readings = [reading] + others.prefix(7)
        write(readings, "last_reading")
    }

    private func read<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write(_ value: some Encodable, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
