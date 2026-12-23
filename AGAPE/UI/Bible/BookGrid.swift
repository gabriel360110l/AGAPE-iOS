import Foundation

/** The plain rules behind the Bible tab's book grid (BookGrid.kt), free of SwiftUI so the tests can check them. */
enum BookGrid {
    /** Two book cards side by side on a phone, three on a wide screen (an iPad, a phone on its side). */
    static func columns(width: CGFloat) -> Int { width >= 600 ? 3 : 2 }

    /** How much of a book has been read, 0 to 1; chapters outside the book (another translation's count) do not count. */
    static func progress(_ read: Set<Int>, chapters: Int) -> Double {
        guard chapters > 0 else { return 0 }
        return Double(read.filter { (1...chapters).contains($0) }.count) / Double(chapters)
    }

    /** How a card joins the next book in reading order: to its right, or down and back to the start of the next row. */
    enum Link: Equatable { case none, right, wrap }

    static func link(_ index: Int, count: Int, columns: Int) -> Link {
        if index < 0 || index >= count - 1 || columns <= 0 { return .none }
        return index % columns == columns - 1 ? .wrap : .right
    }
}

/** Old Testament, New Testament or the Gospels; a search query looks through every book. */
enum BookSection: CaseIterable, Hashable {
    case ot, nt, gospels

    var labelKey: String {
        switch self {
        case .ot: "bible_ot"
        case .nt: "bible_nt"
        case .gospels: "bible_gospels"
        }
    }

    /** The books a query or a section asks for (filterBooks in BookListComponents.kt). */
    static func filter(_ books: [Book], query: String, section: BookSection, lang: AppLanguage) -> [Book] {
        if !query.trimmingCharacters(in: .whitespaces).isEmpty { return BookMatch.books(query, in: books, lang) }
        switch section {
        case .gospels: return books.filter { BookMatch.gospels.contains($0.id) }
        case .ot: return books.filter { $0.testament == .OT }
        case .nt: return books.filter { $0.testament == .NT }
        }
    }
}
