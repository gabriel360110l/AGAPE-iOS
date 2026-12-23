import Foundation
import SQLite3

struct Verse: Hashable, Identifiable {
    let book: String
    let chapter: Int
    let verse: Int
    let text: String
    var id: Int { chapter * 1000 + verse }
    var ref: VerseRef { VerseRef(book: book, chapter: chapter, verse: verse) }
}

struct CrossRef: Hashable {
    let book: String
    let chapter: Int
    let verse: Int
    let verseEnd: Int
}

struct ChapterGuide: Hashable {
    let title: String
    let summary: String
    let context: String
    let themes: [String]
    let related: [Passage]
}

struct FatherQuote: Hashable {
    let book: String
    let chapter: Int
    let verse: Int
    let verseEnd: Int
    let father: String
    let year: Int
    let source: String
    let text: String
    /** Set only for writers received by one tradition (e.g. Severus: ORIENTAL_ORTHODOX); empty for the undivided Fathers. */
    var tradition: String = ""
    /** A short status line, e.g. for Origen or a Pseudo- author; empty for most Fathers. */
    var statusEn: String = ""
    var statusNl: String = ""

    func status(_ language: AppLanguage) -> String { language == .dutch && !statusNl.isEmpty ? statusNl : statusEn }

    /** Taken from Thomas Aquinas's Catena Aurea (a 13th-century chain of quotes), not straight from the writer's own work. */
    var viaCatena: Bool { source == Self.catenaSource }

    static let catenaSource = "Catena Aurea by Aquinas"
}

struct FatherNote: Hashable {
    let father: String
    let work: String
    let date: String
    let verseFrom: Int
    let verseTo: Int
    let note: String
    let source: String
}

/**
 * The bundled, read-only Bible database (`Content/bible/bible.db`, the same file as the Android app). Translation
 * follows the app language: WEB for English, Statenvertaling for Dutch. iOS can open it straight from the app bundle.
 * An actor, so queries run off the main thread one at a time on the single connection.
 */
actor BibleRepository {
    private var db: OpaquePointer?

    private func database() -> OpaquePointer? {
        if let db { return db }
        guard let url = ContentFiles.url("bible/bible.db") else { return nil }
        var handle: OpaquePointer?
        if sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) != SQLITE_OK {
            sqlite3_close(handle)
            return nil
        }
        db = handle
        return handle
    }

    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /** Runs a query with text or integer arguments and maps each row. */
    private func query<T>(_ sql: String, _ args: [Any], _ row: (OpaquePointer) -> T?) -> [T] {
        guard let db = database() else { return [] }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
        defer { sqlite3_finalize(stmt) }
        for (i, arg) in args.enumerated() {
            let index = Int32(i + 1)
            switch arg {
            case let v as Int: sqlite3_bind_int64(stmt, index, Int64(v))
            case let v as String: sqlite3_bind_text(stmt, index, v, -1, Self.transient)
            default: sqlite3_bind_null(stmt, index)
            }
        }
        var out: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let value = row(stmt) { out.append(value) }
        }
        return out
    }

    private static func text(_ s: OpaquePointer, _ i: Int32) -> String {
        sqlite3_column_text(s, i).map { String(cString: $0) } ?? ""
    }

    private static func int(_ s: OpaquePointer, _ i: Int32) -> Int { Int(sqlite3_column_int64(s, i)) }

    private func translation(_ language: AppLanguage) -> String { language == .dutch ? "sv" : "web" }

    func chapter(_ book: String, _ chapter: Int, _ language: AppLanguage) -> [Verse] {
        query("SELECT verse, text FROM verses WHERE translation = ? AND book = ? AND chapter = ? ORDER BY verse",
              [translation(language), book, chapter]) { s in
            Verse(book: book, chapter: chapter, verse: Self.int(s, 0), text: Self.text(s, 1))
        }
    }

    func passage(_ passage: Passage, _ language: AppLanguage) -> [Verse] {
        let start = passage.startVerse ?? 1
        let end = min(passage.endVerse ?? 999, 999)
        return query(
            """
            SELECT chapter, verse, text FROM verses WHERE translation = ? AND book = ?
            AND (chapter * 1000 + verse) BETWEEN ? AND ? ORDER BY chapter, verse
            """,
            [translation(language), passage.book, passage.chapter * 1000 + start, passage.endChapter * 1000 + end]
        ) { s in Verse(book: passage.book, chapter: Self.int(s, 0), verse: Self.int(s, 1), text: Self.text(s, 2)) }
    }

    /** Every verse of a book, for the book quiz. */
    func book(_ book: String, _ language: AppLanguage) -> [Verse] {
        query("SELECT chapter, verse, text FROM verses WHERE translation = ? AND book = ? ORDER BY chapter, verse",
              [translation(language), book]) { s in
            Verse(book: book, chapter: Self.int(s, 0), verse: Self.int(s, 1), text: Self.text(s, 2))
        }
    }

    func passageText(_ passage: Passage, _ language: AppLanguage) -> String {
        self.passage(passage, language).map(\.text).joined(separator: " ")
    }

    /**
     * The passages linked from `ref`, a verse as the Bible of `language` numbers it; the targets come back in that
     * numbering too (the table itself uses WEB numbering, see VerseMap).
     */
    func crossRefs(_ ref: VerseRef, _ language: AppLanguage, limit: Int = 12) -> [CrossRef] {
        let web = VerseMap.toWeb(ref, language)
        return query("SELECT to_book, to_chapter, to_verse, to_verse_end FROM cross_refs WHERE book = ? AND chapter = ? AND verse = ? ORDER BY votes DESC LIMIT ?",
                     [web.book, web.chapter, web.verse, limit]) { s in
            VerseMap.toLanguage(CrossRef(book: Self.text(s, 0), chapter: Self.int(s, 1), verse: Self.int(s, 2), verseEnd: Self.int(s, 3)), language)
        }
    }

    private struct RelatedRow: Decodable {
        let book: String
        let chapter: Int?
        let verse: Int?
    }

    /** The English chapter guide. The legacy Dutch guides are machine-made and are not shown until they are rewritten. */
    func chapterGuide(_ book: String, _ chapter: Int) -> ChapterGuide? {
        query("SELECT title, summary, context, themes, related FROM chapter_guides WHERE book = ? AND chapter = ? AND lang = 'en' LIMIT 1",
              [book, chapter]) { s -> ChapterGuide? in
            let themes = (try? JSONDecoder().decode([String].self, from: Data(Self.text(s, 3).utf8))) ?? []
            let related = ((try? JSONDecoder().decode([RelatedRow].self, from: Data(Self.text(s, 4).utf8))) ?? [])
                .compactMap { r in r.chapter.map { Passage(r.book, $0, r.verse) } }
            return ChapterGuide(title: Self.text(s, 0), summary: Self.text(s, 1), context: Self.text(s, 2), themes: themes, related: related)
        }.first
    }

    /** The Fathers' notes on a chapter, in Dutch where the note has a Dutch text (BibleRepository.fatherNotes on Android). */
    func fatherNotes(_ book: String, _ chapter: Int, _ language: AppLanguage) -> [FatherNote] {
        let note = language == .dutch ? "CASE WHEN note_nl <> '' THEN note_nl ELSE note_en END" : "note_en"
        return query(
            "SELECT father, work, date, verse_from, verse_to, \(note), source FROM father_notes WHERE book = ? AND chapter = ? ORDER BY sort",
            [book, chapter]
        ) { s in
            FatherNote(father: Self.text(s, 0), work: Self.text(s, 1), date: Self.text(s, 2), verseFrom: Self.int(s, 3),
                       verseTo: Self.int(s, 4), note: Self.text(s, 5), source: Self.text(s, 6))
        }
    }

    /**
     * The passages most often linked from anywhere in a chapter, outside the chapter itself. The chapter and the targets
     * are in the numbering of the language's Bible; the table uses WEB numbering, so for Dutch the rows of the
     * neighbouring chapters are read too and moved with VerseMap (a Dutch chapter can start a verse earlier or later).
     */
    func chapterCrossRefs(_ book: String, _ chapter: Int, _ language: AppLanguage, limit: Int = 10) -> [CrossRef] {
        let web = VerseMap.toWeb(VerseRef(book: book, chapter: chapter, verse: 1), language)
        let reach = language == .dutch ? 1 : 0
        let rows = query(
            """
            SELECT chapter, verse, to_book, to_chapter, to_verse, to_verse_end, votes FROM cross_refs
            WHERE book = ? AND chapter BETWEEN ? AND ?
            """,
            [web.book, web.chapter - reach, web.chapter + reach]
        ) { s in
            CrossRefRow(from: VerseRef(book: web.book, chapter: Self.int(s, 0), verse: Self.int(s, 1)),
                        to: CrossRef(book: Self.text(s, 2), chapter: Self.int(s, 3), verse: Self.int(s, 4), verseEnd: Self.int(s, 5)),
                        votes: Self.int(s, 6))
        }
        return VerseMap.chapterRefs(rows, book, chapter, language, limit: limit)
    }

    /** Father commentary anywhere in a chapter. */
    func chapterQuotes(_ book: String, _ chapter: Int) -> [FatherQuote] {
        quotes("SELECT book, chapter, verse, verse_end, father, year, source, text FROM father_quotes WHERE source != '' AND book = ? AND chapter = ? ORDER BY verse",
               [book, chapter])
    }

    /** Church Father commentary on a verse, given as the Bible of `language` numbers it; the quotes are keyed in WEB numbering. */
    func fatherQuotes(_ ref: VerseRef, _ language: AppLanguage) -> [FatherQuote] {
        let web = VerseMap.toWeb(ref, language)
        return quotes("SELECT book, chapter, verse, verse_end, father, year, source, text FROM father_quotes WHERE source != '' AND book = ? AND chapter = ? AND verse = ?",
                      [web.book, web.chapter, web.verse])
    }

    /** Everything one Father wrote on Scripture, in the order of the table. */
    func quotes(by father: String, limit: Int = 200) -> [FatherQuote] {
        quotes("SELECT book, chapter, verse, verse_end, father, year, source, text FROM father_quotes WHERE source != '' AND father = ? ORDER BY rowid LIMIT ?",
               [father, limit])
    }

    /**
     * Verses containing `text` in the language's translation. `order` ranks the books (the Gospels first, then the rest
     * of the New and the Old Testament); without it the database's own key order would fill the limit with 1 Chronicles,
     * 1 Kings… before the Gospels are reached.
     */
    func searchVerses(_ text: String, _ language: AppLanguage, order: [String] = [], limit: Int = 80, books: [String]? = nil) -> [Verse] {
        if let books, books.isEmpty { return [] }
        let rank = order.isEmpty ? "0" : "CASE book " + order.indices.map { "WHEN ? THEN \($0)" }.joined(separator: " ") + " ELSE \(order.count) END"
        let inBooks = books.map { " AND book IN (" + $0.map { _ in "?" }.joined(separator: ",") + ")" } ?? ""
        var args: [Any] = [translation(language), "%" + Self.escapeLike(text) + "%"]
        args += (books ?? []).map { $0 as Any }
        args += order.map { $0 as Any }
        args.append(limit)
        return query("SELECT book, chapter, verse, text FROM verses WHERE translation = ? AND text LIKE ? ESCAPE '\\'\(inBooks) ORDER BY \(rank), chapter, verse LIMIT ?",
                     args) { s in
            Verse(book: Self.text(s, 0), chapter: Self.int(s, 1), verse: Self.int(s, 2), text: Self.text(s, 3))
        }
    }

    /** Father commentary mentioning `text`, or by a Father whose name matches. */
    func searchQuotes(_ text: String, limit: Int = 30) -> [FatherQuote] {
        let like = "%" + Self.escapeLike(text) + "%"
        return quotes("SELECT book, chapter, verse, verse_end, father, year, source, text FROM father_quotes WHERE source != '' AND (text LIKE ? ESCAPE '\\' OR father LIKE ? ESCAPE '\\') LIMIT ?",
                      [like, like, limit])
    }

    private static func escapeLike(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%").replacingOccurrences(of: "_", with: "\\_")
    }

    private struct FatherMeta { let tradition: String, noteEn: String, noteNl: String }
    private var meta: [String: FatherMeta]?

    private func fatherMeta() -> [String: FatherMeta] {
        if let meta { return meta }
        var out: [String: FatherMeta] = [:]
        for (name, m) in query("SELECT name, tradition, note_en, note_nl FROM father_meta", [], { (s: OpaquePointer) -> (String, FatherMeta)? in
            (Self.text(s, 0), FatherMeta(tradition: Self.text(s, 1), noteEn: Self.text(s, 2), noteNl: Self.text(s, 3)))
        }) { out[name] = m }
        meta = out
        return out
    }

    private func quotes(_ sql: String, _ args: [Any]) -> [FatherQuote] {
        let info = fatherMeta()
        return query(sql, args) { s in
            let father = Self.text(s, 4)
            let m = info[father]
            return FatherQuote(book: Self.text(s, 0), chapter: Self.int(s, 1), verse: Self.int(s, 2), verseEnd: Self.int(s, 3),
                               father: father, year: Self.int(s, 5), source: Self.text(s, 6), text: Self.text(s, 7),
                               tradition: m?.tradition ?? "", statusEn: m?.noteEn ?? "", statusNl: m?.noteNl ?? "")
        }
    }
}
