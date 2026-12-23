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
     * without asking for a photo again. The chapter on top opens where it was left, not at the verse it was first opened
     * on, so no verse lights up again.
     */
    func reopened(_ reading: ReaderPlace?) -> LastPlace {
        var pages = self.pages.prefix { if case .quiz = $0 { false } else { true } }.map { page -> Route in
            if case let .verseDay(date, _) = page { .verseDay(date: date, pick: false) } else { page }
        }
        let top = pages.lastIndex { if case .reader = $0 { true } else { false } }
        if let top, let reading, case let .reader(book, chapter, _, _) = pages[top],
           book == reading.openedBook, chapter == reading.openedChapter {
            pages[top] = .reader(book: reading.book, chapter: reading.chapter, at: reading.verse)
        }
        return LastPlace(tab: tab, pages: pages)
    }
}

/** Keeps the last place on this phone, for the next launch: the open pages, and the place in the chapter. */
final class LastPlaceStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /** The pages to open again; nil when nothing was kept or it can no longer be read (a page renamed or removed). */
    func restore() -> LastPlace? { read("last_place", as: LastPlace.self)?.reopened(read("last_reading", as: ReaderPlace.self)) }

    func save(_ place: LastPlace) { write(place, "last_place") }
    func save(_ reading: ReaderPlace) { write(reading, "last_reading") }

    private func read<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write(_ value: some Encodable, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
