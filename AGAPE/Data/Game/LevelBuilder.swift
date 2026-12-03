import Foundation

/**
 * The kinds of question on the journey. choice, trueFalse and fillIn pick one option; order puts pieces in their
 * order; pairs matches each item on the left with one on the right; link asks which connection with the rest of
 * Scripture belongs to the chapter.
 */
enum QuestionKind: String, CaseIterable, Hashable {
    case choice, trueFalse, fillIn, order, pairs, link

    /** The label above the question ("Multiple choice", "Put in order"). */
    var labelKey: String {
        switch self {
        case .choice: "journey_kind_choice"
        case .trueFalse: "journey_kind_true_false"
        case .fillIn: "journey_kind_fill_in"
        case .order: "journey_kind_order"
        case .pairs: "journey_kind_pairs"
        case .link: "journey_kind_link"
        }
    }
}

/**
 * One question of a level, already in the shown language. `id` stays the same every time the level is built, so a
 * wrong answer can come back in the review: "GEN.1#q3" (written question 3), "GEN.1#tf3" (true or false built from
 * it), "GEN.1#c0" (a missing word), "GEN.1#o0" (put in order), "GEN.1#p0" (pairs), "GEN.1#l0" (a link), or
 * "MS.0.1#m0" (a question on a milestone's whole stretch).
 *
 * The answer is given as a list of indices: one option for the kinds that pick one; for order the `options` (shown
 * shuffled) in their right order (`order`); for pairs, for each of the `options` on the left, the index of its match
 * in `matches` (`pairs`).
 */
struct GameQuestion: Hashable, Identifiable {
    let id: String
    let kind: QuestionKind
    let prompt: String
    /** For trueFalse: the answer offered, to be judged right or wrong; for a milestone's "which chapter": the summary. */
    var claim: String? = nil
    let options: [String]
    var answer: Int = -1
    var explanation: String? = nil
    var order: [Int] = []
    var matches: [String] = []
    var pairs: [Int] = []

    var levelId: String { String(id.prefix { $0 != "#" }) }

    /** Whether `response` is right; pieces with the same text count as the same piece. */
    func isRight(_ response: [Int]) -> Bool {
        switch kind {
        case .order:
            return response.count == order.count
                && response.map { options.indices.contains($0) ? options[$0] : nil } == order.map { Optional(options[$0]) }
        case .pairs:
            return response.count == pairs.count
                && response.map { matches.indices.contains($0) ? matches[$0] : nil } == pairs.map { Optional(matches[$0]) }
        default:
            return response.count == 1 && response[0] == answer
        }
    }

    /** Whether the player has given a full answer that can be checked. */
    func isComplete(_ response: [Int]) -> Bool {
        switch kind {
        case .order: response.count == options.count
        case .pairs: response.count == options.count && !response.contains { $0 < 0 }
        default: response.count == 1
        }
    }

    /** The right answer as text, shown after a wrong one. */
    func solution() -> String {
        switch kind {
        case .order: order.map { options[$0] }.joined(separator: "  →  ")
        case .pairs: options.indices.map { "\(options[$0])  →  \(matches[pairs[$0]])" }.joined(separator: "\n")
        default: options.indices.contains(answer) ? options[answer] : ""
        }
    }
}

/**
 * Builds a level from what the app already has: the written chapter quiz (six questions per chapter, English and
 * Dutch), the chapter's text (missing words and verses to put in order, see `Puzzles`) and the commentary's links
 * with the rest of Scripture. Which kinds a level asks depends on its `Difficulty` tier. Deterministic per level, so
 * the same ids always mean the same questions. (LevelBuilder.kt)
 */
enum LevelBuilder {
    /** Localised wording, so the builder stays free of the string tables. */
    struct Labels {
        var isTrue: String
        var isFalse: String
        /** "Put the words of %1$@ in order" with the verse reference. */
        var orderVerse = "%1$@"
        /** "Put these verses in the order of the chapter" */
        var orderChapter = ""
        /** "Match each question with its answer" */
        var pairs = ""
        /** "Match the start of each verse with its end" */
        var pairsVerse = ""
        /** "Which link with the rest of Scripture belongs to %1$@?" with the chapter. */
        var link = "%1$@"
        /** "Match each chapter with what happens in it" */
        var milestonePairs = ""
        /** "Put these in the order they come in Scripture" */
        var milestoneOrder = ""
        /** "Which chapter is this about?" */
        var milestoneWhich = ""

        /** Every label from the app's texts in `language`. */
        static func of(_ language: AppLanguage) -> Labels {
            Labels(isTrue: L("journey_true", language), isFalse: L("journey_false", language),
                   orderVerse: L("journey_order_verse", language), orderChapter: L("journey_order_chapter", language),
                   pairs: L("journey_pairs", language), pairsVerse: L("journey_pairs_verse", language),
                   link: L("journey_link", language), milestonePairs: L("journey_ms_pairs", language),
                   milestoneOrder: L("journey_ms_order", language), milestoneWhich: L("journey_ms_which", language))
        }
    }

    /** The chapter material a level is built from; the puzzles are made from the chapter text. */
    struct Material {
        var written: [QuizQuestion]
        var fillIns: [QuizQuestion]
        var order: GameQuestion? = nil
        var link: GameQuestion? = nil
        /** Verse halves to match, for chapters whose written answers are too long to pair. */
        var pairs: GameQuestion? = nil
    }

    static func build(_ levelId: String, written: [QuizQuestion], fillIns: [QuizQuestion], _ language: AppLanguage, _ labels: Labels) -> [GameQuestion] {
        build(levelId, Material(written: written, fillIns: fillIns), tier: 1, language, labels)
    }

    static func build(_ levelId: String, _ m: Material, tier: Int, _ language: AppLanguage, _ labels: Labels) -> [GameQuestion] {
        var random = SeededRandom(seed: seed(levelId))
        let written = m.written
        // Without written questions (a chapter not yet covered), missing words from the text carry the level.
        if written.isEmpty {
            return m.fillIns.enumerated().map { fill(levelId, $0.offset, $0.element, language) } + (tier >= 2 ? [m.order].compactMap { $0 } : [])
        }
        var pool = Array(written.indices).shuffled(using: &random)
        // Pairs need short answers and distinct ones; they take three written questions of their own.
        var pairIdx: [Int] = []
        if Difficulty.kinds(tier).contains(.pairs) {
            var seen = Set<String>()
            let candidates = pool.filter { pairable(written[$0], language) && seen.insert(written[$0].options[written[$0].answer][language].lowercased()).inserted }
            if candidates.count >= 3 { pairIdx = Array(candidates.prefix(3)) }
        }
        pool.removeAll { pairIdx.contains($0) }
        var fillCount = 0
        var out: [GameQuestion] = []
        func nextWritten() -> Int? { pool.isEmpty ? nil : pool.removeFirst() }
        for kind in Difficulty.kinds(tier) {
            var q: GameQuestion?
            switch kind {
            case .choice:
                q = nextWritten().map { choice(levelId, $0, written[$0], language) }
            case .trueFalse:
                if let i = nextWritten() { q = trueFalse(levelId, i, written[i], language, labels, &random) }
            case .fillIn:
                if m.fillIns.indices.contains(fillCount) {
                    q = fill(levelId, fillCount, m.fillIns[fillCount], language)
                    fillCount += 1
                }
            case .order:
                q = m.order
            case .pairs:
                q = pairIdx.isEmpty ? m.pairs : pairs(levelId, pairIdx.map { written[$0] }, language, labels, &random)
            case .link:
                q = m.link
            }
            // A kind that cannot be made here gives way to a written question, so a level keeps its length.
            if let q { out.append(q) } else if let i = nextWritten() { out.append(choice(levelId, i, written[i], language)) }
        }
        return out
    }

    private static func choice(_ levelId: String, _ i: Int, _ q: QuizQuestion, _ language: AppLanguage) -> GameQuestion {
        GameQuestion(id: "\(levelId)#q\(i)", kind: .choice, prompt: q.q[language], options: q.options.map { $0[language] },
                     answer: q.answer, explanation: q.explanation?[language])
    }

    private static func fill(_ levelId: String, _ i: Int, _ q: QuizQuestion, _ language: AppLanguage) -> GameQuestion {
        GameQuestion(id: "\(levelId)#c\(i)", kind: .fillIn, prompt: q.q[language], options: q.options.map { $0[language] },
                     answer: q.answer, explanation: q.explanation?[language])
    }

    private static func trueFalse(_ levelId: String, _ i: Int, _ q: QuizQuestion, _ language: AppLanguage, _ labels: Labels,
                                  _ random: inout SeededRandom) -> GameQuestion {
        let offerRight = Bool.random(using: &random)
        let wrong = q.options.indices.filter { $0 != q.answer }
        let offered = offerRight || wrong.isEmpty ? q.answer : wrong[Int.random(in: 0..<wrong.count, using: &random)]
        return GameQuestion(id: "\(levelId)#tf\(i)", kind: .trueFalse, prompt: q.q[language], claim: q.options[offered][language],
                            options: [labels.isTrue, labels.isFalse], answer: offered == q.answer ? 0 : 1,
                            explanation: q.explanation?[language] ?? q.options[q.answer][language])
    }

    private static func pairable(_ q: QuizQuestion, _ language: AppLanguage) -> Bool {
        guard q.options.indices.contains(q.answer) else { return false }
        return (1...40).contains(q.options[q.answer][language].count) && q.q[language].count <= 140
    }

    private static func pairs(_ levelId: String, _ qs: [QuizQuestion], _ language: AppLanguage, _ labels: Labels,
                              _ random: inout SeededRandom) -> GameQuestion {
        let right = qs.map { $0.options[$0.answer][language] }
        let shown = Puzzles.shuffleAway(Array(right.indices), &random)
        return GameQuestion(id: "\(levelId)#p0", kind: .pairs, prompt: labels.pairs, options: qs.map { $0.q[language] },
                            matches: shown.map { right[$0] }, pairs: right.indices.map { shown.firstIndex(of: $0) ?? 0 })
    }

    /** A seed that is the same on every device and run (Swift's own hash values are not). */
    static func seed(_ levelId: String) -> UInt64 { QuizGenerator.seed("journey:" + levelId) }
}

/**
 * Gathers a level's material from the app's content: the written chapter quiz (`ContentRepository`), the chapter's
 * text (`BibleRepository`, for missing words and verses to put in order) and the commentary's patterns (links). The
 * questions are built off the main thread, as hard as the level's place on the path asks. (GameRepository.kt)
 */
struct JourneyContent {
    let content: ContentRepository
    let bible: BibleRepository

    private func parse(_ levelId: String) -> (String, Int)? {
        guard !Milestones.isMilestone(levelId) else { return nil }
        let p = levelId.split(separator: ".")
        guard p.count == 2, let ch = Int(p[1]) else { return nil }
        return (String(p[0]), ch)
    }

    func chapterLabel(_ book: String, _ chapter: Int, _ language: AppLanguage) -> String {
        "\(content.bookName(book, language)) \(chapter)"
    }

    /** "Genesis 1", or "Milestone" for a milestone. */
    func title(_ level: Level, _ language: AppLanguage) -> String {
        level.milestone ? L("journey_milestone", language) : chapterLabel(level.book, level.chapter, language)
    }

    /** "Genesis 1 – Genesis 9": the stretch a milestone covers. */
    func milestoneRange(_ level: Level, _ language: AppLanguage) -> String {
        guard let first = level.covers.first, let last = level.covers.last, let a = parse(first), let b = parse(last) else { return "" }
        return "\(chapterLabel(a.0, a.1, language)) – \(chapterLabel(b.0, b.1, language))"
    }

    /** The chapter titles of a world's levels ("GEN.6" to "Noah"), from the written commentary where it has them. */
    func titles(_ world: World, _ language: AppLanguage) -> [String: String] {
        var out: [String: String] = [:]
        for l in world.levels where !l.milestone {
            if let t = content.commentary(l.book, l.chapter)?.title[language], !t.trimmingCharacters(in: .whitespaces).isEmpty { out[l.id] = t }
        }
        return out
    }

    /** The short summary of a level's chapter, shown when the level is done. */
    func summary(_ levelId: String, _ language: AppLanguage) -> String? {
        guard let p = parse(levelId), let c = content.commentary(p.0, p.1) else { return nil }
        let short = c.shortSummary?[language] ?? ""
        if !short.trimmingCharacters(in: .whitespaces).isEmpty { return short }
        let first = c.summary[language].components(separatedBy: ". ").first ?? ""
        return first.trimmingCharacters(in: .whitespaces).isEmpty ? nil : (first.hasSuffix(".") ? first : first + ".")
    }

    private func templates(_ language: AppLanguage) -> QuizGenerator.Templates {
        QuizGenerator.Templates(cloze: L("quiz_gen_cloze", language), whichChapter: L("quiz_gen_which_chapter", language),
                                chapterOption: L("quiz_gen_chapter_option", language))
    }

    /** The questions of a level (or a milestone) on the reader's path `worlds`. */
    func level(_ levelId: String, worlds: [World], _ language: AppLanguage) async -> [GameQuestion] {
        let labels = LevelBuilder.Labels.of(language)
        let stop = GamePath.find(worlds, levelId)
        if Milestones.isMilestone(levelId) {
            let covers = stop?.covers ?? []
            var chapters: [Puzzles.Chapter] = []
            var perLevel: [String: [GameQuestion]] = [:]
            for id in covers {
                guard let parsed = parse(id) else { continue }
                let b = parsed.0, ch = parsed.1
                let title = content.commentary(b, ch)?.title[language]
                chapters.append(Puzzles.Chapter(levelId: id, label: chapterLabel(b, ch, language),
                                                title: (title ?? "").trimmingCharacters(in: .whitespaces).isEmpty ? nil : title,
                                                summary: summary(id, language)))
                perLevel[id] = await chapterLevel(id, step: GamePath.find(worlds, id)?.step ?? 0, language, labels)
            }
            return Puzzles.milestone(levelId, chapters, perLevel, labels)
        }
        return await chapterLevel(levelId, step: stop?.step ?? 0, language, labels)
    }

    private func chapterLevel(_ levelId: String, step: Int, _ language: AppLanguage, _ labels: LevelBuilder.Labels) async -> [GameQuestion] {
        guard let parsed = parse(levelId) else { return [] }
        let book = parsed.0, chapter = parsed.1
        let tier = Difficulty.tier(step)
        var random = SeededRandom(seed: LevelBuilder.seed(levelId) &+ 7)
        let written = content.quiz("chapter:\(levelId)") ?? []
        let verses = await bible.chapter(book, chapter, language)
        let content = self.content
        let label = { (v: Verse) in content.passageLabel(Passage(v.book, v.chapter, v.verse), language) }
        let fill = QuizGenerator.chapterQuiz(verses, label: label, templates(language), count: written.isEmpty ? 5 : 1,
                                             seed: LevelBuilder.seed(levelId), hard: tier >= 3)
        let lines = verses.map { Puzzles.Line(label: label($0), text: $0.text) }
        var order: GameQuestion?
        switch tier {
        case 1: order = nil
        case 2: order = Puzzles.orderVerse(levelId, lines, labels.orderVerse, &random)
        default:
            order = Puzzles.orderChapter(levelId, lines, labels.orderChapter, &random)
                ?? Puzzles.orderVerse(levelId, lines, labels.orderVerse, &random)
        }
        var link: GameQuestion?
        if tier >= 3 {
            let own = content.commentary(book, chapter)?.patterns?[language]
            let count = content.book(book)?.chapterCount(language) ?? 0
            let others = Array((1...max(count, 1)).filter { $0 != chapter }.shuffled(using: &random).prefix(6))
                .compactMap { content.commentary(book, $0)?.patterns?[language] }
            link = Puzzles.link(levelId, own, others, String(format: labels.link, chapterLabel(book, chapter, language)), &random)
        }
        let pairs = tier >= 3 ? Puzzles.verseHalves(levelId, lines, labels.pairsVerse, &random) : nil
        return LevelBuilder.build(levelId, LevelBuilder.Material(written: written, fillIns: fill, order: order, link: link, pairs: pairs),
                                  tier: tier, language, labels)
    }

    /**
     * The due review questions, rebuilt from their levels, and the ids of questions that can no longer be built (their
     * quiz was rewritten), which leave the box so they cannot block the review.
     */
    func review(_ mistakes: [Mistake], today: Int, worlds: [World], _ language: AppLanguage) async -> (questions: [GameQuestion], gone: Set<String>) {
        let due = Review.due(mistakes, today)
        var byLevel: [String: Set<String>] = [:]
        var levelOrder: [String] = []
        for m in due {
            let levelId = String(m.questionId.prefix { $0 != "#" })
            if byLevel[levelId] == nil { levelOrder.append(levelId) }
            byLevel[levelId, default: []].insert(m.questionId)
        }
        var found: [GameQuestion] = []
        for levelId in levelOrder {
            let ids = byLevel[levelId] ?? []
            found += await level(levelId, worlds: worlds, language).filter { ids.contains($0.id) }
        }
        let gone = Set(due.map(\.questionId)).subtracting(found.map(\.id))
        return (found, gone)
    }
}
