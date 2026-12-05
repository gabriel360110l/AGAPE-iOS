import SwiftUI
import UIKit

/**
 * The first verse of a chapter with a classic drop cap (DropCap.kt): the first letter in gold, as tall as `lines`
 * lines of text, with the first lines set beside it and the rest running on at full width below. Without a letter to
 * raise (an empty verse, a number) it is plain text.
 */
struct DropCapText: View {
    @Environment(\.agape) private var theme
    let text: String
    var color: Color
    var capColor: Color
    var underline: Color? = nil
    /** Shown after the last word (a bookmark or note mark). */
    var suffix: Text? = nil
    var lines = 2

    @State private var width: CGFloat = 0

    var body: some View {
        let role = theme.type.scripture
        let cap = DropCapSplit.initial(text)
        if cap.isEmpty {
            styled(text, last: true).lineSpacing(role.lineSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let m = DropCapMetrics(role: role, display: theme.type.display, cap: cap, lines: lines)
            let rest = DropCapSplit.rest(text)
            let room = (width > 0 ? width : 320) - m.capWidth - m.gap
            let cut = DropCapMetrics.split(rest, font: role.uiFont, lineSpacing: role.lineSpacing, width: max(room - 2, 1), lines: lines)
            let head = String(rest[..<cut])
            let tail = String(rest[cut...]).trimmingCharacters(in: .whitespaces)
            VStack(alignment: .leading, spacing: role.lineSpacing) {
                HStack(alignment: .top, spacing: m.gap) {
                    Text(cap).font(Font(m.capFont)).foregroundStyle(capColor)
                        .fixedSize()
                        .offset(y: m.drop)
                        .frame(width: m.capWidth, height: m.blockHeight, alignment: .topLeading)
                    styled(head, last: tail.isEmpty).lineSpacing(role.lineSpacing)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !tail.isEmpty {
                    styled(tail, last: true).lineSpacing(role.lineSpacing)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
    }

    private func styled(_ s: String, last: Bool) -> Text {
        let base = Text(s).font(theme.type.scripture.font).foregroundStyle(color).underline(underline != nil, color: underline)
        if last, let suffix { return Text("\(base)\(suffix)") }
        return base
    }
}

/** Sizes for the drop cap, from the fonts themselves so the letter stands on the baseline of the last line beside it. */
struct DropCapMetrics {
    let capFont: UIFont
    let capWidth: CGFloat
    let gap: CGFloat = 6
    let blockHeight: CGFloat
    let drop: CGFloat

    init(role: TextRole, display: AgapeFont, cap: String, lines: Int) {
        let body = role.uiFont
        let lineHeight = body.lineHeight + role.lineSpacing
        let lead = CGFloat(max(lines, 1) - 1) * lineHeight
        // From the top of the capitals on the first line down to the baseline of the last line beside the letter.
        let reach = lead + body.capHeight
        let probe = display.uiFont(size: 100, weight: 500)
        let ratio = max(probe.capHeight / 100, 0.4)
        capFont = display.uiFont(size: reach / ratio, weight: 500)
        capWidth = ceil((cap as NSString).size(withAttributes: [.font: capFont]).width)
        blockHeight = body.lineHeight + lead
        drop = body.ascender + lead - capFont.ascender
    }

    /** Where the text beside the letter ends: after the last whole line that fits next to it. */
    static func split(_ text: String, font: UIFont, lineSpacing: CGFloat, width: CGFloat, lines: Int) -> String.Index {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.lineBreakMode = .byWordWrapping
        let storage = NSTextStorage(string: text, attributes: [.font: font, .paragraphStyle: paragraph])
        let manager = NSLayoutManager()
        storage.addLayoutManager(manager)
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        var count = 0
        var end = (text as NSString).length
        manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: manager.numberOfGlyphs)) { _, _, _, glyphs, stop in
            count += 1
            if count == lines {
                end = NSMaxRange(manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil))
                stop.pointee = true
            }
        }
        return Range(NSRange(location: 0, length: end), in: text)?.upperBound ?? text.endIndex
    }
}
