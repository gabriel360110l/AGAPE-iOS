import Foundation

/**
 * The harder kinds of question, made from the chapter text, the commentary and the chapters a milestone covers.
 * Pure and deterministic per level, so the same id always gives the same puzzle. (Puzzles.kt)
 */
enum Puzzles {
    /** A verse with its reference ("Genesis 1:3"). */
    struct Line: Hashable {
        let label: String
        let text: String
    }

    /** One chapter on a milestone's stretch: "Genesis 6", "Noah and the ark", and its short summary. */
    struct Chapter: Hashable {
        let levelId: String
        let label: String
        let title: String?
        let summary: String?
    }

    /** The words of a text, split on white space. */
    static func words(_ text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /** A shuffle of `items` that never leaves them all in place, so there is always something to do. */
    static func shuffleAway<T: Hashable>(_ items: [T], _ random: inout SeededRandom) -> [T] {
        if items.count < 2 || Set(items).count < 2 { return items }
        for _ in 0..<8 {
            let s = items.shuffled(using: &random)
            if s != items { return s }
        }
        return Array(items.dropFirst()) + [items[0]]
    }

    /**
     * The words of one verse (10 to 28 words) in four pieces, to put back in order. Taken from the middle of the
     * chapter's suitable verses, so it is not always verse 1.
     */
    static func orderVerse(_ levelId: String, _ verses: [Line], _ prompt: String, _ random: inout SeededRandom) -> GameQuestion? {
        let fit = verses.filter { (10...28).contains(words($0.text).count) }
        guard !fit.isEmpty else { return nil }
        let v = fit[Int.random(in: 0..<fit.count, using: &random)]
        let w = words(v.text)
        let size = (w.count + 3) / 4
        let pieces = stride(from: 0, to: w.count, by: size).map { w[$0..<min($0 + size, w.count)].joined(separator: " ") }
        if pieces.count < 3 { return nil }
        return order("\(levelId)#o0", String(format: prompt, v.label), pieces, "\(v.label): “\(v.text)”", &random)
    }

    /**
     * Four verses from across the chapter, shortened, to put in the order of the chapter: the course of the story,
     * or of the prayer or the letter. Needs a chapter of eight verses or more.
     */
    static func orderChapter(_ levelId: String, _ verses: [Line], _ prompt: String, _ random: inout SeededRandom) -> GameQuestion? {
        if verses.count < 8 { return nil }
        let quarter = verses.count / 4
        var picked: [Line] = []
        for q in 0..<4 {
            let slice = verses[(q * quarter)..<(q == 3 ? verses.count : (q + 1) * quarter)]
            let f = slice.filter { (30...240).contains($0.text.count) }
            let i = Int.random(in: 0..<max(f.count, 1), using: &random)
            if f.indices.contains(i) { picked.append(f[i]) }
        }
        if picked.count < 4 { return nil }
        let pieces = picked.map { short($0.text) }
        if Set(pieces).count < 4 { return nil }
        return order("\(levelId)#o0", prompt, pieces, picked.map { "\($0.label): \(short($0.text))" }.joined(separator: "\n"), &random)
    }

    /**
     * Three verses cut in two, to match each start with its end: a way to pair when the written answers are long.
     * Verses of 8 to 24 words, with starts and ends that differ.
     */
    static func verseHalves(_ levelId: String, _ verses: [Line], _ prompt: String, _ random: inout SeededRandom) -> GameQuestion? {
        let fit = verses.filter { (8...24).contains(words($0.text).count) }.shuffled(using: &random)
        var starts = Set<String>(), ends = Set<String>()
        var halves: [(String, String)] = []
        for v in fit {
            let w = words(v.text)
            let cut = w.count / 2
            let pair = (w.prefix(cut).joined(separator: " ") + " …", "… " + w.dropFirst(cut).joined(separator: " "))
            guard !starts.contains(pair.0.lowercased()) else { continue }
            starts.insert(pair.0.lowercased())
            guard !ends.contains(pair.1.lowercased()) else { continue }
            ends.insert(pair.1.lowercased())
            halves.append(pair)
            if halves.count == 3 { break }
        }
        if halves.count < 3 { return nil }
        let shown = shuffleAway(Array(halves.indices), &random)
        return GameQuestion(id: "\(levelId)#p1", kind: .pairs, prompt: prompt, options: halves.map(\.0),
                            matches: shown.map { halves[$0].1 }, pairs: halves.indices.map { shown.firstIndex(of: $0) ?? 0 })
    }

    /** The first words of a verse, up to about twelve. */
    static func short(_ text: String) -> String {
        let w = words(text)
        if w.count <= 12 { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        var head = w.prefix(12).joined(separator: " ")
        while let last = head.last, ",;:.".contains(last) { head.removeLast() }
        return head + " …"
    }

    private static func order(_ id: String, _ prompt: String, _ pieces: [String], _ explanation: String,
                              _ random: inout SeededRandom) -> GameQuestion {
        let shown = shuffleAway(Array(pieces.indices), &random)
        return GameQuestion(id: id, kind: .order, prompt: prompt, options: shown.map { pieces[$0] }, explanation: explanation,
                            order: pieces.indices.map { shown.firstIndex(of: $0) ?? 0 })
    }

    /**
     * The first link of a chapter's "patterns" (typology and connections with the rest of Scripture) among those of
     * three other chapters of the book. The options are the links' heads, without references; the explanation gives
     * the whole sentence with its references.
     */
    static func link(_ levelId: String, _ own: String?, _ others: [String], _ prompt: String, _ random: inout SeededRandom) -> GameQuestion? {
        guard let own, let mine = firstLink(own) else { return nil }
        var seen = Set<String>()
        let rest = others.compactMap { firstLink($0)?.head }
            .filter { $0.caseInsensitiveCompare(mine.head) != .orderedSame && seen.insert($0).inserted }
        if rest.count < 3 { return nil }
        let options = (Array(rest.shuffled(using: &random).prefix(3)) + [mine.head]).shuffled(using: &random)
        return GameQuestion(id: "\(levelId)#l0", kind: .link, prompt: prompt, options: options,
                            answer: options.firstIndex(of: mine.head) ?? 0, explanation: mine.sentence)
    }

    private static let brackets = try! NSRegularExpression(pattern: #"\s*\([^)]*\)"#)

    /** The head of the first link in a patterns text (before its colon, or its first sentence, without references), and the whole first sentence. */
    static func firstLink(_ patterns: String) -> (head: String, sentence: String)? {
        if patterns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
        let sentence = firstSentence(patterns)
        let chars = Array(sentence)
        // The colon that ends the head, not one inside a reference ("Genesis 3:15").
        var depth = 0
        var colon = -1
        for i in chars.indices {
            switch chars[i] {
            case "(": depth += 1
            case ")": depth = max(depth - 1, 0)
            default: break
            }
            if chars[i] == ":" && depth == 0 && !(i > 0 && chars[i - 1].isNumber) { colon = i; break }
        }
        let raw = (8...90).contains(colon) ? String(chars[0..<colon]) : sentence
        var head = brackets.stringByReplacingMatches(in: raw, range: NSRange(raw.startIndex..., in: raw), withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = head.last, last == "." || last == ";" { head.removeLast() }
        if !(8...140).contains(head.count) { return nil }
        return (head, sentence)
    }

    /** The first sentence, not cut inside brackets (where "1:3. " or "e.g. " may stand). */
    private static func firstSentence(_ text: String) -> String {
        let chars = Array(text)
        var depth = 0
        for i in chars.indices {
            switch chars[i] {
            case "(": depth += 1
            case ")": depth = max(depth - 1, 0)
            case ".":
                if depth == 0 && i > 20 && (i + 1 >= chars.count || chars[i + 1] == " ") && !chars[i - 1].isNumber {
                    return String(chars[0...i])
                }
            default: break
            }
        }
        return text
    }

    /**
     * A milestone: three questions on the stretch as a whole (match chapters to what happens in them, put events in
     * order, say which chapter a summary is about), then one question from each chapter, taken so that the kinds
     * vary. Wrong answers keep their chapter's id, so they come back in the review as usual.
     */
    static func milestone(_ milestoneId: String, _ chapters: [Chapter], _ perLevel: [String: [GameQuestion]],
                          _ labels: LevelBuilder.Labels) -> [GameQuestion] {
        var random = SeededRandom(seed: LevelBuilder.seed(milestoneId))
        var seenTitles = Set<String>()
        let titled = chapters.filter { c in
            guard let t = c.title, !t.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
            return seenTitles.insert(t.lowercased()).inserted
        }
        var whole: [GameQuestion] = []
        if titled.count >= 4 {
            let four = Array(titled.shuffled(using: &random).prefix(4))
            let shown = shuffleAway(Array(four.indices), &random)
            whole.append(GameQuestion(id: "\(milestoneId)#m0", kind: .pairs, prompt: labels.milestonePairs, options: four.map(\.label),
                                      matches: shown.map { four[$0].title ?? "" }, pairs: four.indices.map { shown.firstIndex(of: $0) ?? 0 }))
            let inOrder = titled.shuffled(using: &random).prefix(4)
                .sorted { (chapters.firstIndex(of: $0) ?? 0) < (chapters.firstIndex(of: $1) ?? 0) }
            whole.append(order("\(milestoneId)#m1", labels.milestoneOrder, inOrder.map { $0.title ?? "" },
                               inOrder.map { "\($0.label): \($0.title ?? "")" }.joined(separator: "\n"), &random))
        }
        let summarised = chapters.filter { !($0.summary ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
        if let c = summarised.randomElement(using: &random) {
            let others = chapters.filter { $0 != c }.shuffled(using: &random).prefix(3).map(\.label)
            if others.count == 3 {
                let options = (others + [c.label]).shuffled(using: &random)
                whole.append(GameQuestion(id: "\(milestoneId)#m2", kind: .choice, prompt: labels.milestoneWhich, claim: c.summary ?? "",
                                          options: options, answer: options.firstIndex(of: c.label) ?? 0,
                                          explanation: c.title.map { "\(c.label): \($0)" }))
            }
        }
        // One from each chapter, turning through the kinds so the milestone mixes them all.
        let turn: [QuestionKind] = [.order, .choice, .trueFalse, .fillIn, .pairs, .link, .choice]
        var fromChapters: [GameQuestion] = []
        for (i, c) in chapters.enumerated() {
            let qs = perLevel[c.levelId] ?? []
            let want = turn[i % turn.count]
            if let q = qs.first(where: { $0.kind == want }) {
                fromChapters.append(q)
            } else {
                let k = Int.random(in: 0..<max(qs.count, 1), using: &random)
                if qs.indices.contains(k) { fromChapters.append(qs[k]) }
            }
        }
        let take = max(Milestones.questions - whole.count, 0)
        // Easier questions first, the stretch questions spread through, the last chapter's question last.
        var out = Array(fromChapters.prefix(take))
        for (i, q) in whole.enumerated() { out.insert(q, at: min(out.count, 2 + i * 4)) }
        return out
    }
}
