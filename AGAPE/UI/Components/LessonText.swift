import SwiftUI

/** The words of `text` in bold where the source writes them between double asterisks (boldMarks in Blocks.kt). */
func boldMarks(_ text: String, _ role: TextRole) -> AttributedString {
    var out = AttributedString()
    for run in BoldMarks.split(text) {
        var piece = AttributedString(run.words)
        if run.bold { piece.font = role.weight(600).font }
        out += piece
    }
    return out
}

/** `**words**` in the texts of the Church pages and the struggles. Pure, so it is unit-tested. */
enum BoldMarks {
    struct Run: Equatable {
        let words: String
        let bold: Bool
    }

    static func split(_ text: String) -> [Run] {
        var runs: [Run] = []
        var rest = text[...]
        while let open = rest.range(of: "**"),
              let close = rest.range(of: "**", range: open.upperBound..<rest.endIndex), close.lowerBound > open.upperBound {
            if open.lowerBound > rest.startIndex { runs.append(Run(words: String(rest[..<open.lowerBound]), bold: false)) }
            runs.append(Run(words: String(rest[open.upperBound..<close.lowerBound]), bold: true))
            rest = rest[close.upperBound...]
        }
        if !rest.isEmpty { runs.append(Run(words: String(rest), bold: false)) }
        return runs
    }

    /** The text without the marks, for search. */
    static func plain(_ text: String) -> String { text.replacingOccurrences(of: "**", with: "") }
}

/** What stands before a paragraph of an explaining page: "- " makes it a point, "1. " a numbered step. */
enum LessonMark: Equatable {
    case point
    case step(Int)

    static func split(_ text: String) -> (mark: LessonMark?, words: String) {
        if text.hasPrefix("- ") { return (.point, String(text.dropFirst(2))) }
        let digits = text.prefix { ("0"..."9").contains($0) }
        if let n = Int(digits), text.dropFirst(digits.count).hasPrefix(". ") {
            return (.step(n), String(text.dropFirst(digits.count + 2)))
        }
        return (nil, text)
    }
}

/**
 * A paragraph of an explaining page (articles, councils, Fathers, struggles): "- " or "1. " at the start makes it a
 * point with a gold mark or number before it; **words** are bold.
 */
struct LessonText: View {
    @Environment(\.agape) private var theme
    let text: String
    var italic = false

    init(_ text: String, italic: Bool = false) {
        self.text = text
        self.italic = italic
    }

    var body: some View {
        let c = theme.colors
        let base = theme.type.scripture.scaled(0.9)
        let role = italic ? base.italic : base
        let (mark, words) = LessonMark.split(text)
        if let mark {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                switch mark {
                case .point:
                    // The star is an ornament; a number is read out before its step.
                    Text("✦").font(role.family.font(size: role.size * 0.7, weight: role.weight)).foregroundStyle(c.accentText)
                        .frame(width: 26, alignment: .leading).accessibilityHidden(true)
                case let .step(n):
                    Text("\(n)").textRole(role.weight(600)).foregroundStyle(c.accentText)
                        .frame(width: 26, alignment: .leading)
                }
                paragraph(words, role)
            }
            .accessibilityElement(children: .combine)
        } else {
            paragraph(words, role)
        }
    }

    private func paragraph(_ words: String, _ role: TextRole) -> some View {
        Text(boldMarks(words, role)).textRole(role).foregroundStyle(theme.colors.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/** The paragraphs of a card under each other, points a little closer together than paragraphs. */
struct LessonTexts: View {
    let lines: [String]
    var italic = false

    init(_ lines: [String], italic: Bool = false) {
        self.lines = lines
        self.italic = italic
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                let last = i == lines.count - 1
                LessonText(line, italic: italic)
                    .padding(.bottom, last ? 0 : LessonMark.split(line).mark == nil ? 16 : 12)
            }
        }
    }
}

/** A card with a small title over it. It has the soft gold light of the explaining pages, unless it is tonal. */
struct TitledCard<Content: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    var tonal = false
    @ViewBuilder let content: Content

    var body: some View {
        AgapeCard(tonal: tonal, glow: true) {
            Kicker(title).padding(.bottom, 12)
            content
        }
    }
}

/** The card a page of the Church section opens with: what it is about in a few plain sentences, before the longer story. */
struct InShortCard: View {
    @Environment(\.agape) private var theme
    let summary: String
    var points: [Point] = []

    /** A short label with its answer: "The question: …". */
    struct Point {
        let label: String
        let text: String?
    }

    var body: some View {
        TitledCard(title: theme.t("in_short")) {
            LessonTexts([summary] + points.compactMap { point in
                guard let text = point.text, !text.isEmpty else { return nil }
                return "- **\(point.label)** \(text)"
            })
        }
    }
}
