import Foundation

/**
 * Builds quizzes from the Bible text itself, so every chapter and every book has one even before questions are
 * written by hand. Questions are fill-in-the-blank (preferring names of people and places) and, for books, "in
 * which chapter is this written?". Deterministic per seed (QuizGenerator.kt).
 */
enum QuizGenerator {
    /** Localised wording, so the generator stays free of the string tables. */
    struct Templates {
        /** "Which word is missing? (%1$@)" with the verse reference. */
        let cloze: String
        /** "In which chapter of %1$@ is this written?" with the book name. */
        let whichChapter: String
        /** "Chapter %1$d" */
        let chapterOption: String
    }

    private static let stopwords: Set<String> = [
        // English
        "god", "lord", "the", "and", "for", "that", "with", "this", "they", "them", "their", "there", "which", "when", "then",
        "have", "will", "shall", "said", "unto", "from", "your", "you", "his", "him", "her", "she", "who", "whom", "what",
        "because", "behold", "therefore", "against", "before", "after", "about", "among", "upon", "would", "should", "could",
        "every", "where", "these", "those", "into", "were", "been", "being", "also", "over", "under", "again", "even",
        // Dutch
        "heere", "heer", "here", "gods", "zijn", "hij", "haar", "hem", "die", "dat", "het", "een", "van", "voor", "met",
        "want", "maar", "niet", "ook", "zal", "zullen", "hebben", "heeft", "werd", "worden", "zeide", "tot", "uit", "door",
        "over", "naar", "alzo", "ende", "daarom", "wanneer", "zijne", "hare", "deze", "dezen", "welke", "welken", "zich",
    ]

    private static let word = try! NSRegularExpression(pattern: #"\p{L}[\p{L}'’-]*"#)

    private struct Candidate: Hashable {
        let word: String
        let isName: Bool
    }

    private static func candidates(_ text: String) -> [Candidate] {
        let words = word.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            Range(m.range, in: text).map { String(text[$0]).trimmingCharacters(in: CharacterSet(charactersIn: "'’-")) }
        }
        return words.enumerated().compactMap { i, w in
            guard w.count >= 4, !stopwords.contains(w.lowercased()), let first = w.first else { return nil }
            // A capitalised word that does not open the verse is very likely a name of a person or place.
            let isName = i > 0 && first.isUppercase && w.dropFirst().contains { $0.isLowercase }
            if isName { return Candidate(word: w, isName: true) }
            if w.count >= 7 && first.isLowercase { return Candidate(word: w, isName: false) }
            return nil
        }
    }

    private static func pool(_ verses: [Verse]) -> [Bool: [String]] {
        Dictionary(grouping: verses.flatMap { candidates($0.text) }, by: \.isName).mapValues { $0.map(\.word) }
    }

    private static func cloze(_ verse: Verse, _ pool: [Bool: [String]], _ label: (Verse) -> String, _ t: Templates,
                              _ random: inout SeededRandom, hard: Bool = false) -> QuizQuestion? {
        let options = candidates(verse.text)
        // Easy: a name. Hard (later Bible Journey levels): a long key word, with look-alike words of about the same
        // length from the chapter.
        let names = options.filter(\.isName)
        let words = options.filter { !$0.isName }
        let from = hard ? (words.isEmpty ? options : words) : (names.isEmpty ? options : names)
        guard let pick = from.randomElement(using: &random) else { return nil }
        var seen = Set<String>()
        let same = (pool[pick.isName] ?? [])
            .filter { seen.insert($0.lowercased()).inserted && $0.caseInsensitiveCompare(pick.word) != .orderedSame }
        let close = hard ? same.filter { abs($0.count - pick.word.count) <= 2 } : []
        var taken = Set<String>()
        let distractors = (close.shuffled(using: &random) + same.shuffled(using: &random))
            .filter { taken.insert($0).inserted }
            .prefix(3)
        guard distractors.count == 3, let range = verse.text.range(of: pick.word) else { return nil }
        let blanked = verse.text.replacingCharacters(in: range, with: "_____")
        let shown = blanked.count > 260 ? shorten(blanked) : blanked
        let all = (Array(distractors) + [pick.word]).shuffled(using: &random)
        let q = String(format: t.cloze, label(verse)) + "\n“\(shown)”"
        let explanation = "\(label(verse)): “\(verse.text)”"
        return QuizQuestion(q: L10n(en: q, nl: q), options: all.map { L10n(en: $0, nl: $0) },
                            answer: all.firstIndex(of: pick.word) ?? 0, explanation: L10n(en: explanation, nl: explanation))
    }

    /** Keeps the part of a long verse around the blank. */
    private static func shorten(_ text: String) -> String {
        let chars = Array(text)
        let at = text.range(of: "_____").map { text.distance(from: text.startIndex, to: $0.lowerBound) } ?? 0
        let start = max(at - 120, 0)
        let end = min(at + 140, chars.count)
        return (start > 0 ? "… " : "") + String(chars[start..<end]).trimmingCharacters(in: .whitespaces) + (end < chars.count ? " …" : "")
    }

    /** Up to `need` fill-in-the-blank questions spread over `verses`: one verse from each slice, then topped up. */
    private static func clozes(_ verses: [Verse], _ need: Int, _ pool: [Bool: [String]], _ label: (Verse) -> String,
                               _ t: Templates, _ random: inout SeededRandom, hard: Bool = false) -> [QuizQuestion] {
        guard need > 0, !verses.isEmpty else { return [] }
        var used = Set<Verse>()
        var out: [QuizQuestion] = []
        let size = (verses.count + need - 1) / need
        for start in stride(from: 0, to: verses.count, by: size) {
            for v in verses[start..<min(start + size, verses.count)].shuffled(using: &random) {
                if let q = cloze(v, pool, label, t, &random, hard: hard) { out.append(q); used.insert(v); break }
            }
        }
        // Short books and chapters have fewer usable slices than questions: fill up from the verses not used yet.
        for v in verses.filter({ !used.contains($0) }).shuffled(using: &random) where out.count < need {
            if let q = cloze(v, pool, label, t, &random, hard: hard) { out.append(q) }
        }
        return Array(out.prefix(need))
    }

    static func chapterQuiz(_ verses: [Verse], label: (Verse) -> String, _ t: Templates, count: Int = 5, seed: UInt64,
                            hard: Bool = false) -> [QuizQuestion] {
        guard !verses.isEmpty else { return [] }
        var random = SeededRandom(seed: seed)
        return clozes(verses, count, pool(verses), label, t, &random, hard: hard)
    }

    static func bookQuiz(_ verses: [Verse], bookName: String, label: (Verse) -> String, _ t: Templates, count: Int = 20, seed: UInt64) -> [QuizQuestion] {
        guard !verses.isEmpty else { return [] }
        var random = SeededRandom(seed: seed)
        let pool = pool(verses)
        var chapterSet = Set<Int>()
        let chapters = verses.map(\.chapter).filter { chapterSet.insert($0).inserted }
        let whichCount = chapters.count >= 4 ? count * 2 / 5 : 0
        // One verse per chapter first, so the questions cover the whole book; more from the same chapters if needed.
        let fitting = verses.filter { (60...240).contains($0.text.count) }.shuffled(using: &random)
        var perChapter = Set<Int>()
        var picked = Set<Verse>()
        let spread = fitting.filter { perChapter.insert($0.chapter).inserted } + fitting
        let which: [QuizQuestion] = spread.filter { picked.insert($0).inserted }.prefix(whichCount).map { v in
            let others = chapters.filter { $0 != v.chapter }.shuffled(using: &random).prefix(3)
            let all = (Array(others) + [v.chapter]).shuffled(using: &random)
            let q = String(format: t.whichChapter, bookName) + "\n“\(v.text)”"
            return QuizQuestion(q: L10n(en: q, nl: q),
                                options: all.map { let s = String(format: t.chapterOption, $0); return L10n(en: s, nl: s) },
                                answer: all.firstIndex(of: v.chapter) ?? 0, explanation: L10n(en: label(v), nl: label(v)))
        }
        return (clozes(verses, count - which.count, pool, label, t, &random) + which).shuffled(using: &random)
    }

    /** A seed that stays the same between launches (Swift's own hash values do not). */
    static func seed(_ key: String) -> UInt64 {
        key.utf8.reduce(14_695_981_039_346_656_037 as UInt64) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
    }
}

/** SplitMix64: small, fast and the same sequence for the same seed. */
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
