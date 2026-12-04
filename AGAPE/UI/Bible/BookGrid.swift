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

    /** Where Tobias stands on the grid: the book and chapter of the reader's Journey stop. */
    struct Mark: Equatable {
        let book: String
        let chapter: Int
        let milestone: Bool
    }

    /** A milestone has no chapter of its own, so Tobias waits at the last chapter it looks back on. */
    static func mark(_ stop: Level?) -> Mark? {
        guard let stop else { return nil }
        if !stop.milestone { return stop.book.isEmpty ? nil : Mark(book: stop.book, chapter: stop.chapter, milestone: false) }
        guard let last = stop.covers.last else { return nil }
        let parts = last.split(separator: ".")
        guard parts.count == 2, let chapter = Int(parts[1]) else { return nil }
        return Mark(book: String(parts[0]), chapter: chapter, milestone: true)
    }
}
