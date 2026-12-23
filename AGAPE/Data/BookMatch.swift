import Foundation

/** Lower case without accents, so "Matteus" finds "Matteüs" and "Korintiers" finds "Korintiërs". */
func fold(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
}

extension Book {
    /** Whether a name of this book, or one of its common spellings, starts with `name`. */
    func nameStarts(_ name: String, _ language: AppLanguage) -> Bool {
        var n = fold(name)
        guard let first = n.first else { return false }
        if id.lowercased() == n { return true }
        // "1kor" as well as "1 kor".
        if first.isNumber, n.dropFirst().first?.isLetter == true { n.insert(" ", at: n.index(after: n.startIndex)) }
        return fold(self.name[language]).hasPrefix(n) || fold(self.name.en).hasPrefix(n)
            || (BookMatch.spellings[id] ?? []).contains { $0.hasPrefix(n) }
    }

    /** Whether this book answers a search for `query`: its name contains it or starts like it. */
    func answers(_ query: String, _ language: AppLanguage) -> Bool {
        let q = fold(query)
        return fold(name[language]).contains(q) || fold(name.en).contains(q) || nameStarts(query, language)
    }
}

/** Finds the books people ask for, however they spell them (BookMatch.kt). */
enum BookMatch {
    static let gospels = ["MAT", "MRK", "LUK", "JHN"]

    /** Common spellings that the book names in books.json do not start with. */
    static let spellings: [String: [String]] = [
        "MAT": ["mattheus", "matth"],
        "MRK": ["markus"],
        "LUK": ["lukas"],
        "JHN": ["joh"],
        "JAS": ["jacobus"],
        "REV": ["apocalyps", "apokalyps"],
        "SNG": ["song of songs"],
    ]

    /** "Evangelie", "Evangeliën", "Gospels" (or their first four letters or more) ask for the four Gospels. */
    static func isGospelQuery(_ query: String) -> Bool {
        let q = fold(query)
        guard q.count >= 4 else { return false }
        return ["evangelie", "evangelien", "gospel", "gospels"].contains { word in
            word.hasPrefix(q) || ["4 ", "vier ", "four "].contains { q == $0 + word }
        }
    }

    /** The books asked for by `query`, Gospels first. */
    static func books(_ query: String, in canon: [Book], _ language: AppLanguage) -> [Book] {
        let found = isGospelQuery(query) ? canon.filter { gospels.contains($0.id) } : canon.filter { $0.answers(query, language) }
        return gospels.compactMap { id in found.first { $0.id == id } } + found.filter { !gospels.contains($0.id) }
    }

    private static let reference = try! NSRegularExpression(pattern: #"^(\d?\s?\p{L}[\p{L} ]*?)\s*(\d+)(?:[:.,](\d+))?$"#)

    /** "John 3:16", "joh 3", "Matteus 5", "1 kor 13": straight to the passage, when the book has that chapter. */
    static func passage(_ query: String, in canon: [Book], _ language: AppLanguage) -> Passage? {
        guard let m = reference.firstMatch(in: query, range: NSRange(query.startIndex..., in: query)) else { return nil }
        func group(_ i: Int) -> String? { Range(m.range(at: i), in: query).map { String(query[$0]) } }
        guard let name = group(1), let chapter = group(2).flatMap({ Int($0) }),
              let book = canon.first(where: { $0.nameStarts(name, language) }),
              chapter >= 1, chapter <= book.chapterCount(language) else { return nil }
        return Passage(book.id, chapter, group(3).flatMap { Int($0) })
    }
}
