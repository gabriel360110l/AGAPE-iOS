import Foundation

/** One readable piece of a long text: an optional bold label ("Light before the sun") and its text. */
struct TextBlock: Hashable {
    let label: String?
    let text: String
}

/**
 * Splits the long commentary texts (stored as one line) into readable blocks at render time, as TextBlocks.kt does on
 * Android. The text itself is never changed: every block is a trimmed piece of the original.
 *
 * - Patterns come in two shapes. Labelled sections ("Form and fullness: ... Numbers: ...") split where a sentence starts
 *   with a short "Label: ". Lists of items ("Prayer for all (1 Tim 2:1-2). God wants all saved (...).") split into
 *   one item per sentence.
 * - Other long prose is grouped into paragraphs of a few sentences.
 */
enum TextBlocks {
    enum Kind { case prose, patterns }

    private static let abbreviations: Set<String> = [
        "st", "dr", "mr", "mrs", "vs", "ca", "cf", "nr", "bijv", "enz", "o.a", "d.w.z", "i.e", "e.g", "etc", "mgr", "ds", "prof",
        "vv", "blz", "ps",
    ]
    private static let speechVerbs: Set<String> = ["zegt", "zei", "zeggen", "says", "said", "schrijft", "schreef", "writes", "wrote"]
    private static let closers: Set<Character> = ["'", "’", "”", "\"", "»", ")", "]"]
    private static let openers: Set<Character> = ["'", "‘", "“", "\"", "«"]
    private static let labelPattern = try! NSRegularExpression(pattern: #"^(\p{Lu}[^.:;!?]{1,70}?): (?=\S)"#)
    private static let paragraphMin = 320
    private static let singleMax = 460

    static func split(_ text: String, _ kind: Kind = .prose) -> [TextBlock] {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return [] }
        // Text that already has paragraph breaks keeps them.
        if clean.contains("\n") {
            return clean.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }.map { TextBlock(label: nil, text: $0) }
        }
        let all = sentences(clean)
        if kind == .patterns {
            let closing = all.filter { s in
                var t = s
                while let last = t.last, last == "." || last == " " { t.removeLast() }
                return t.hasSuffix(")")
            }.count
            if all.count >= 3 && closing * 10 >= all.count * 6 { return all.map(withLabel) }
            let labelled = all.filter { labelOf($0) != nil }.count
            if labelled >= 2 || (labelled == 1 && labelOf(all[0]) != nil) { return sections(all) }
        }
        return paragraphs(all).map { TextBlock(label: nil, text: $0) }
    }

    static func labelOf(_ sentence: String) -> String? {
        let range = NSRange(sentence.startIndex..., in: sentence)
        guard let m = labelPattern.firstMatch(in: sentence, range: range), let r = Range(m.range(at: 1), in: sentence) else { return nil }
        let l = String(sentence[r])
        if l.filter({ $0 == "(" }).count != l.filter({ $0 == ")" }).count { return nil }
        let words = l.split(separator: " ", omittingEmptySubsequences: false)
        if words.count > 10 { return nil }
        // "Paul writes: '...'" introduces a quotation, it is not a section label.
        if let last = words.last, speechVerbs.contains(last.lowercased()) { return nil }
        return l
    }

    private static func withLabel(_ sentence: String) -> TextBlock {
        guard let l = labelOf(sentence) else { return TextBlock(label: nil, text: sentence) }
        let rest = sentence.dropFirst(l.count + 1).trimmingCharacters(in: .whitespaces)
        return TextBlock(label: l, text: rest)
    }

    /** A section starts at each labelled sentence; sentences without a label belong to the section before them. */
    private static func sections(_ sentences: [String]) -> [TextBlock] {
        var out: [String] = []
        for s in sentences {
            if out.isEmpty || labelOf(s) != nil { out.append(s) } else { out[out.count - 1] += " " + s }
        }
        return out.map(withLabel)
    }

    /** Groups sentences into paragraphs of roughly 320 to 500 characters; short texts stay in one piece. */
    static func paragraphs(_ sentences: [String]) -> [String] {
        let lengths = sentences.map { $0.count + 1 }
        let total = lengths.reduce(0, +)
        if total <= singleMax { return [sentences.joined(separator: " ")] }
        var out: [String] = []
        var cur = ""
        var rest = total
        for (i, s) in sentences.enumerated() {
            if !cur.isEmpty { cur += " " }
            cur += s
            rest -= lengths[i]
            if cur.count >= paragraphMin && rest >= 140 { out.append(cur); cur = "" }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    static func sentences(_ text: String) -> [String] {
        let chars = Array(text)
        var out: [String] = []
        var start = 0, depth = 0, i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == "(" { depth += 1 } else if ch == ")" && depth > 0 { depth -= 1 }
            if (ch == "." || ch == "!" || ch == "?") && depth == 0 {
                var end = i + 1
                while end < chars.count && closers.contains(chars[end]) { end += 1 }
                if end < chars.count - 1 && chars[end] == " " && startsSentence(chars, end + 1) && !isAbbreviation(chars, i, ch) {
                    out.append(String(chars[start..<end]).trimmingCharacters(in: .whitespaces))
                    start = end + 1
                    i = end
                }
            }
            i += 1
        }
        if start < chars.count { out.append(String(chars[start...]).trimmingCharacters(in: .whitespaces)) }
        return out.filter { !$0.isEmpty }
    }

    private static func startsSentence(_ chars: [Character], _ from: Int) -> Bool {
        var j = from
        while j < chars.count && openers.contains(chars[j]) { j += 1 }
        return j < chars.count && chars[j].isUppercase
    }

    private static func isAbbreviation(_ chars: [Character], _ dot: Int, _ ch: Character) -> Bool {
        guard ch == "." else { return false }
        var s = dot
        while s > 0 && (chars[s - 1].isLetter || chars[s - 1] == ".") { s -= 1 }
        let word = String(chars[s..<dot])
        if word.count == 1, word.first!.isUppercase { return true } // an initial
        return abbreviations.contains(word.lowercased())
    }
}
