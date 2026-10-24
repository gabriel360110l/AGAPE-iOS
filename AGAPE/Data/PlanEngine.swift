import Foundation

/** A book of the user's canon, as far as plan generation needs it. */
struct CanonBook: Hashable {
    let id: String
    let testament: Testament
    let chapters: Int
}

struct PlanDay: Hashable, Identifiable {
    let number: Int
    var title: L10n? = nil
    let readings: [Passage]
    /** Set on council-plan days. */
    var councilId: String? = nil

    var id: Int { number }
}

/** Turns plan definitions into concrete days for one tradition's canon. Pure, as on Android (PlanEngine.kt). */
enum PlanEngine {
    static func days(_ plan: PlanDefinition, canon: [CanonBook], councils: [Council]) -> [PlanDay] {
        let g = plan.generator
        let books = g.books ?? []
        switch g.type {
        case .FIXED:
            return (g.fixedDays ?? []).enumerated().map { i, d in
                PlanDay(number: i + 1, title: d.title, readings: d.readings.compactMap { Passage.parse($0) })
            }
        case .COUNCILS:
            return councils.enumerated().map { i, c in
                PlanDay(number: i + 1, title: c.name, readings: c.passages.compactMap { Passage.parse($0) }, councilId: c.id)
            }
        case .BOOKS:
            return spread(books.compactMap { id in canon.first { $0.id == id } }, g.days ?? 1)
        case .TESTAMENT:
            return spread(canon.filter { $0.testament == g.testament }, g.days ?? 1)
        case .CANON:
            return spread(canon, g.days ?? 1)
        case .ORDERED:
            let byId = Dictionary(canon.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let ordered = books.compactMap { byId[$0] }
            // Books of the canon the ordering list does not mention still belong in a whole-Bible plan.
            let listed = Set(books)
            return spread(ordered + canon.filter { !listed.contains($0.id) }, g.days ?? 1)
        }
    }

    /** Splits the chapters of `books` over `dayCount` days as evenly as possible, merging adjacent chapters. */
    static func spread(_ books: [CanonBook], _ dayCount: Int) -> [PlanDay] {
        let chapters = books.flatMap { b in (0..<max(b.chapters, 0)).map { (b.id, $0 + 1) } }
        guard !chapters.isEmpty else { return [] }
        let days = min(max(dayCount, 1), chapters.count)
        return (0..<days).map { d in
            let from = d * chapters.count / days
            let to = (d + 1) * chapters.count / days
            return PlanDay(number: d + 1, readings: merge(Array(chapters[from..<to])))
        }
    }

    private static func merge(_ chapters: [(String, Int)]) -> [Passage] {
        var out: [Passage] = []
        for (book, chapter) in chapters {
            if let last = out.last, last.book == book, last.endChapter == chapter - 1 {
                out[out.count - 1].endChapter = chapter
            } else {
                out.append(Passage(book, chapter))
            }
        }
        return out
    }

    /** The quiz that guards a plan day, if any content exists for it. */
    static func quizKey(_ plan: PlanDefinition, _ day: PlanDay, hasQuiz: (String) -> Bool) -> String? {
        var candidates = ["plan:\(plan.id):\(day.number)"]
        if let id = day.councilId { candidates.append("council:\(id)") }
        if day.readings.count == 1, let p = day.readings.first, p.isWholeChapter { candidates.append("chapter:\(p.book).\(p.chapter)") }
        return candidates.first(where: hasQuiz)
    }

    /** In a locked plan a day opens only once every earlier day is complete. */
    static func isUnlocked(_ plan: PlanDefinition, _ dayNumber: Int, completed: Set<Int>) -> Bool {
        !plan.locked || (1..<max(dayNumber, 1)).allSatisfy { completed.contains($0) }
    }

    /** First day that is not complete yet, or nil when the plan is finished. */
    static func nextDay(_ totalDays: Int, completed: Set<Int>) -> Int? {
        totalDays < 1 ? nil : (1...totalDays).first { !completed.contains($0) }
    }
}

extension ContentRepository {
    /** The concrete days of `plan` for this tradition's canon, in the translation of `language`. */
    func planDays(_ plan: PlanDefinition, _ tradition: Tradition, _ language: AppLanguage) -> [PlanDay] {
        PlanEngine.days(plan,
                        canon: canon(tradition, language).map { CanonBook(id: $0.id, testament: $0.testament, chapters: $0.chapterCount(language)) },
                        councils: councils(tradition))
    }

    /** The quiz guarding a day. Every chapter has one: written questions where they exist, otherwise generated. */
    func quizKey(_ plan: PlanDefinition, _ day: PlanDay) -> String? {
        PlanEngine.quizKey(plan, day) { $0.hasPrefix("chapter:") || quiz($0) != nil }
    }
}
