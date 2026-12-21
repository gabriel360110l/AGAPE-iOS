import Foundation

/**
 * Psalm 151 used to be a book of its own ("PS2", one chapter); it is now chapter 151 of the Psalms (Psalm151.kt).
 * Progress kept under the old book (chapters read, bookmarks, highlights, notes, quiz results, activity, and copies on
 * the server made before the change) is moved over with these rules. Pure, so it is unit tested.
 */
enum Psalm151 {
    static let oldBook = "PS2"
    static let book = "PSA"
    static let chapter = 151

    static func book(_ book: String) -> String { book == oldBook ? self.book : book }

    static func chapter(_ book: String, _ chapter: Int) -> Int { book == oldBook ? self.chapter - 1 + chapter : chapter }

    private static let oldRef = try! NSRegularExpression(pattern: #"(^|:)PS2\.(\d+)"#)

    /** "PS2.1" -> "PSA.151", "PS2.1.4" -> "PSA.151.4", "chapter:PS2.1" -> "chapter:PSA.151"; anything else unchanged. */
    static func ref(_ ref: String) -> String {
        let range = NSRange(ref.startIndex..., in: ref)
        guard let m = oldRef.firstMatch(in: ref, range: range),
              let whole = Range(m.range, in: ref), let lead = Range(m.range(at: 1), in: ref), let num = Range(m.range(at: 2), in: ref),
              let n = Int(ref[num]) else { return ref }
        return ref.replacingCharacters(in: whole, with: "\(ref[lead])\(book).\(chapter(oldBook, n))")
    }
}
