import Foundation

/**
 * Where the Statenvertaling (the Dutch Bible, SV) numbers a verse differently from the World English Bible (WEB), as
 * VerseMap.kt. Cross-references and the Fathers' quotes in bible.db are keyed in WEB numbering, so a Dutch reader needs
 * them moved to the SV's own chapter and verse before they are shown or opened.
 *
 * Every rule below was checked against the text of both Bibles in bible.db. The SV there follows the English chapter
 * breaks in most books; the differences are the Psalm titles (counted as verse 1, or 1 and 2, in the SV), the Hebrew
 * chapter breaks in Exodus 5/6, 1 Samuel 23/24, Ecclesiastes 4/5, Isaiah 8/9, Daniel 5/6, Hosea, Micah 4/5 and
 * Job 38–41, a few verses split or joined in two, the doxology of Romans at 16:25–27, and the Greek parts of Daniel,
 * which the SV prints as the books S3Y, SUS and BEL. Everything else keeps its number.
 */
enum VerseMap {
    /** The WEB's `enBook` `enChapter`:`from` is the SV's `nlBook` `nlChapter`:`nlFrom`, and on in the same order. */
    private struct Shift {
        let enBook: String
        let enChapter: Int
        let from: ClosedRange<Int>
        let nlBook: String
        let nlChapter: Int
        let nlFrom: Int

        init(_ enBook: String, _ enChapter: Int, _ from: ClosedRange<Int>, _ nlBook: String, _ nlChapter: Int, _ nlFrom: Int) {
            self.enBook = enBook
            self.enChapter = enChapter
            self.from = from
            self.nlBook = nlBook
            self.nlChapter = nlChapter
            self.nlFrom = nlFrom
        }

        var to: ClosedRange<Int> { nlFrom...(nlFrom + from.count - 1) }
    }

    /** An SV verse that is the second half of a WEB verse (or a WEB verse the SV joins to the one before). */
    private struct Half {
        let nl: VerseRef
        let en: VerseRef
    }

    /** Psalms whose title the SV counts as its own verse(s): psalm number to the number of title verses. */
    private static let psalmTitles: [Int: Int] = [
        3: 1, 4: 1, 5: 1, 6: 1, 7: 1, 8: 1, 9: 1, 12: 1, 18: 1, 19: 1, 20: 1, 21: 1, 22: 1, 30: 1, 31: 1, 34: 1,
        36: 1, 38: 1, 39: 1, 40: 1, 41: 1, 42: 1, 44: 1, 45: 1, 46: 1, 47: 1, 48: 1, 49: 1, 51: 2, 52: 2, 53: 1,
        54: 2, 55: 1, 56: 1, 57: 1, 58: 1, 59: 1, 60: 2, 61: 1, 62: 1, 63: 1, 64: 1, 65: 1, 67: 1, 68: 1, 69: 1,
        70: 1, 75: 1, 76: 1, 77: 1, 80: 1, 81: 1, 83: 1, 84: 1, 85: 1, 88: 1, 89: 1, 92: 1, 102: 1, 108: 1, 140: 1,
        142: 1, 151: 1,
    ]

    private static let moved: [Shift] = [
        Shift("EXO", 6, 1...1, "EXO", 5, 24),
        Shift("EXO", 6, 2...30, "EXO", 6, 1),
        Shift("1SA", 23, 29...29, "1SA", 24, 1),
        Shift("1SA", 24, 1...22, "1SA", 24, 2),
        Shift("1KI", 22, 44...53, "1KI", 22, 45),
        Shift("NEH", 8, 1...18, "NEH", 8, 2),
        Shift("JOB", 38, 39...41, "JOB", 39, 1),
        Shift("JOB", 39, 1...30, "JOB", 39, 4),
        Shift("JOB", 40, 1...5, "JOB", 39, 34),
        Shift("JOB", 40, 6...24, "JOB", 40, 1),
        Shift("JOB", 41, 1...9, "JOB", 40, 20),
        Shift("JOB", 41, 10...34, "JOB", 41, 1),
        Shift("ECC", 5, 1...1, "ECC", 4, 17),
        Shift("ECC", 5, 2...20, "ECC", 5, 1),
        Shift("ISA", 9, 1...1, "ISA", 8, 23),
        Shift("ISA", 9, 2...21, "ISA", 9, 1),
        Shift("DAN", 3, 24...90, "S3Y", 1, 1),
        Shift("DAN", 3, 91...97, "DAN", 3, 24),
        Shift("DAN", 5, 31...31, "DAN", 6, 1),
        Shift("DAN", 6, 1...28, "DAN", 6, 2),
        Shift("DAN", 13, 1...64, "SUS", 1, 1),
        Shift("DAN", 14, 1...1, "BEL", 1, 1),
        Shift("DAN", 14, 2...2, "BEL", 1, 1), // the SV joins 14:1–2 into one verse
        Shift("DAN", 14, 3...42, "BEL", 1, 2),
        Shift("HOS", 2, 1...1, "HOS", 1, 12),
        Shift("HOS", 2, 2...23, "HOS", 2, 1),
        Shift("HOS", 11, 12...12, "HOS", 12, 1),
        Shift("HOS", 12, 1...14, "HOS", 12, 2),
        Shift("HOS", 13, 16...16, "HOS", 14, 1),
        Shift("HOS", 14, 1...9, "HOS", 14, 2),
        Shift("MIC", 5, 1...1, "MIC", 4, 14),
        Shift("MIC", 5, 2...15, "MIC", 5, 1),
        Shift("JHN", 1, 39...51, "JHN", 1, 40),
        Shift("ACT", 19, 41...41, "ACT", 19, 40),
        Shift("ROM", 14, 24...26, "ROM", 16, 25),
        Shift("2CO", 13, 13...13, "2CO", 13, 12),
        Shift("2CO", 13, 14...14, "2CO", 13, 13),
    ]

    private static let halves: [Half] = [
        Half(nl: VerseRef(book: "1SA", chapter: 20, verse: 43), en: VerseRef(book: "1SA", chapter: 20, verse: 42)),
        Half(nl: VerseRef(book: "1KI", chapter: 22, verse: 44), en: VerseRef(book: "1KI", chapter: 22, verse: 43)),
        Half(nl: VerseRef(book: "NEH", chapter: 8, verse: 1), en: VerseRef(book: "NEH", chapter: 7, verse: 73)),
        Half(nl: VerseRef(book: "BEL", chapter: 1, verse: 1), en: VerseRef(book: "DAN", chapter: 14, verse: 1)),
        Half(nl: VerseRef(book: "JHN", chapter: 1, verse: 39), en: VerseRef(book: "JHN", chapter: 1, verse: 38)),
        Half(nl: VerseRef(book: "ACT", chapter: 19, verse: 40), en: VerseRef(book: "ACT", chapter: 19, verse: 40)),
        Half(nl: VerseRef(book: "ROM", chapter: 7, verse: 26), en: VerseRef(book: "ROM", chapter: 7, verse: 25)),
        Half(nl: VerseRef(book: "2CO", chapter: 13, verse: 12), en: VerseRef(book: "2CO", chapter: 13, verse: 12)),
        Half(nl: VerseRef(book: "REV", chapter: 12, verse: 18), en: VerseRef(book: "REV", chapter: 13, verse: 1)),
        Half(nl: VerseRef(book: "3JN", chapter: 1, verse: 15), en: VerseRef(book: "3JN", chapter: 1, verse: 14)),
    ]

    private static let shifts: [Shift] = moved + psalmTitles.map { Shift("PSA", $0.key, 1...200, "PSA", $0.key, 1 + $0.value) }
    private static let byEnBook = Dictionary(grouping: shifts, by: \.enBook)
    private static let byNlBook = Dictionary(grouping: shifts, by: \.nlBook)

    /** `ref`, given in WEB numbering, as the Bible of `language` numbers it. */
    static func toLanguage(_ ref: VerseRef, _ language: AppLanguage) -> VerseRef {
        guard language == .dutch,
              let s = byEnBook[ref.book]?.first(where: { $0.enChapter == ref.chapter && $0.from.contains(ref.verse) }) else { return ref }
        return VerseRef(book: s.nlBook, chapter: s.nlChapter, verse: s.nlFrom + ref.verse - s.from.lowerBound)
    }

    /** `ref`, given as the Bible of `language` numbers it, in WEB numbering. */
    static func toWeb(_ ref: VerseRef, _ language: AppLanguage) -> VerseRef {
        guard language == .dutch else { return ref }
        if let half = halves.first(where: { $0.nl == ref }) { return half.en }
        // A Psalm title the SV counts as a verse belongs to the WEB's verse 1, which starts with the title.
        if ref.book == "PSA", let title = psalmTitles[ref.chapter], ref.verse <= title {
            return VerseRef(book: ref.book, chapter: ref.chapter, verse: 1)
        }
        guard let s = byNlBook[ref.book]?.first(where: { $0.nlChapter == ref.chapter && $0.to.contains(ref.verse) }) else { return ref }
        return VerseRef(book: s.enBook, chapter: s.enChapter, verse: s.from.lowerBound + ref.verse - s.nlFrom)
    }

    /**
     * A target in WEB numbering (`verse` to `verseEnd` in one chapter) as `language` numbers it; a range the SV splits
     * over two chapters keeps its first verse only.
     */
    static func toLanguage(_ target: CrossRef, _ language: AppLanguage) -> CrossRef {
        let start = toLanguage(VerseRef(book: target.book, chapter: target.chapter, verse: target.verse), language)
        let end = toLanguage(VerseRef(book: target.book, chapter: target.chapter, verse: max(target.verse, target.verseEnd)), language)
        let sameChapter = end.book == start.book && end.chapter == start.chapter
        return CrossRef(book: start.book, chapter: start.chapter, verse: start.verse, verseEnd: sameChapter ? max(start.verse, end.verse) : start.verse)
    }

    /**
     * The strongest `limit` cross-references of a chapter as `language` numbers it, from `rows` read in WEB numbering
     * around that chapter: the rows whose source verse lies in that chapter, grouped per target (votes added up),
     * without targets inside the chapter itself, each target in the numbering of `language`.
     */
    static func chapterRefs(_ rows: [CrossRefRow], _ book: String, _ chapter: Int, _ language: AppLanguage, limit: Int) -> [CrossRef] {
        /** One target, with the votes of all its rows. */
        struct Found {
            var target: CrossRef
            var votes: Int
        }
        var found: [Found] = []
        var at: [VerseRef: Int] = [:]
        for row in rows {
            let source = toLanguage(row.from, language)
            guard source.book == book, source.chapter == chapter else { continue }
            let key = VerseRef(book: row.to.book, chapter: row.to.chapter, verse: row.to.verse)
            if let i = at[key] {
                let old = found[i].target
                found[i].target = CrossRef(book: old.book, chapter: old.chapter, verse: old.verse, verseEnd: max(old.verseEnd, row.to.verseEnd))
                found[i].votes += row.votes
            } else {
                at[key] = found.count
                found.append(Found(target: row.to, votes: row.votes))
            }
        }
        var seen = Set<CrossRef>()
        let ranked = found.map { Found(target: toLanguage($0.target, language), votes: $0.votes) }
            .filter { $0.target.book != book || $0.target.chapter != chapter }
            .enumerated()
            // Swift's sort does not promise to keep equals in order, so the order found decides.
            .sorted { ($1.element.votes, $0.offset) < ($0.element.votes, $1.offset) }
            .map { $0.element.target }
        return Array(ranked.filter { seen.insert($0).inserted }.prefix(limit))
    }
}

/** One row of the cross_refs table, in WEB numbering. */
struct CrossRefRow {
    let from: VerseRef
    let to: CrossRef
    let votes: Int
}

extension FatherQuote {
    /** Where the quote (kept in WEB numbering) stands in the reader's Bible. */
    func place(_ language: AppLanguage) -> VerseRef {
        VerseMap.toLanguage(VerseRef(book: book, chapter: chapter, verse: verse), language)
    }
}
