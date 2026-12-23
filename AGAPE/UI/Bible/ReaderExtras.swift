import SwiftUI
import UIKit

// The reader's tools around the text: the bar for selected verses, the quick book and chapter picker, and the verse
// card to share as an image (ReaderScreen.kt and ReaderExtras.kt).

enum VerseSelection {
    /** Sorted verse numbers as compact ranges: "John 1:1–3, 5". */
    static func reference(_ bookName: String, _ chapter: Int, _ sorted: [Int]) -> String {
        guard var start = sorted.first else { return "\(bookName) \(chapter)" }
        var ranges: [String] = []
        var previous = start
        for v in sorted.dropFirst() {
            if v == previous + 1 { previous = v; continue }
            ranges.append(start == previous ? "\(start)" : "\(start)–\(previous)")
            start = v
            previous = v
        }
        ranges.append(start == previous ? "\(start)" : "\(start)–\(previous)")
        return "\(bookName) \(chapter):\(ranges.joined(separator: ", "))"
    }

    /** One verse in quotes, or several numbered, then the reference. */
    static func text(_ verses: [Verse], _ reference: String) -> String {
        let body = verses.count == 1
            ? "“\(verses[0].text.trimmingCharacters(in: .whitespaces))”"
            : verses.map { "[\($0.verse)] \($0.text.trimmingCharacters(in: .whitespaces))" }.joined(separator: "\n")
        return "\(body)\n— \(reference)"
    }

    static let colorKeys = ["color_gold", "color_blue", "color_green", "color_rose"]
}

/** Floats at the foot of the reader while verses are selected: highlight them together, copy, share, make a card. */
struct VerseSelectionBar: View {
    @Environment(\.agape) private var theme
    let reference: String
    let count: Int
    /** The colour every selected verse already shares, if any. */
    let activeColor: Int?
    let shareText: String
    let onColor: (Int) -> Void
    let onClearHighlight: () -> Void
    let onCopy: () -> Void
    let onCard: () -> Void
    let onDetails: () -> Void
    let onClose: () -> Void

    var body: some View {
        let c = theme.colors
        let dutch = theme.language == .dutch
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(reference).textRole(theme.type.titleSmall).foregroundStyle(c.ink).lineLimit(1)
                    Text(dutch ? "\(count) \(count == 1 ? "vers" : "verzen") geselecteerd" : "\(count) \(count == 1 ? "verse" : "verses") selected")
                        .textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Array(c.highlights.enumerated()), id: \.offset) { i, color in
                    let chosen = activeColor == i
                    Button { onColor(i) } label: {
                        Circle().fill(color.opacity(0.92))
                            .overlay(Circle().strokeBorder(chosen ? c.primary : c.line, lineWidth: chosen ? 2.5 : 1))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(theme.t(VerseSelection.colorKeys[min(i, 3)]))
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
                Button(action: onClearHighlight) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(c.inkMuted)
                        .frame(width: 28, height: 28)
                        .overlay(Circle().strokeBorder(c.line, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(theme.t("verse_clear_highlight"))
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(c.inkMuted)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.t("close"))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("doc.on.doc", dutch ? "Kopieer" : "Copy", action: onCopy)
                    ShareLink(item: shareText) { chipLabel("square.and.arrow.up", dutch ? "Deel tekst" : "Share text") }
                        .buttonStyle(PressableStyle())
                    chip("photo", dutch ? "Vers-kaart" : "Verse card", action: onCard)
                    chip("book", dutch ? "Uitleg & Notitie" : "Commentary & Note", action: onDetails)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .agapeGlass(.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(c.accent.opacity(0.45), lineWidth: 1))
        .shadow(color: .black.opacity(c.isDark ? 0.3 : 0.12), radius: 14, y: 6)
    }

    private func chip(_ symbol: String, _ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { chipLabel(symbol, text) }.buttonStyle(PressableStyle())
    }

    private func chipLabel(_ symbol: String, _ text: String) -> some View {
        let c = theme.colors
        return HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(c.primary)
            Text(text).textRole(theme.type.labelMedium).foregroundStyle(c.ink)
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .background(c.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(c.line, lineWidth: 1))
    }
}

// MARK: Quick book and chapter picker

/**
 * Jump anywhere (BookPickerSheet on Android): find a book by name or pick a part of the Bible, open the book, tap a
 * chapter. The field and the parts stay in place while the books scroll.
 */
struct BookChapterPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let currentBook: String
    let currentChapter: Int
    let onSelect: (String, Int) -> Void

    @State private var query = ""
    /** The part of the Bible picked; until then the Testament of the book that is open. */
    @State private var picked: BookSection?
    @State private var expanded: String?

    var body: some View {
        let books = model.content.canon(model.tradition, theme.language)
        let section = picked ?? (books.first { $0.id == currentBook }?.testament == .NT ? .nt : .ot)
        NavigationStack {
            VStack(spacing: 0) {
                header(section)
                ScrollViewReader { proxy in
                    ScrollView {
                        // Not lazy, so the page can be brought to any book at once (see ReaderView).
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(BookSection.filter(books, query: query, section: section, lang: theme.language)) { book in
                                row(book).id(book.id)
                            }
                        }
                        .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 20)
                    }
                    .scrollDismissesKeyboard(.immediately)
                    .onAppear {
                        if expanded == nil { expanded = currentBook }
                        proxy.scrollTo(currentBook, anchor: .top)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(theme.t("close")) { dismiss() } }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
    }

    private func header(_ section: BookSection) -> some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 10) {
            Kicker(theme.t("reader_jump"))
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(c.inkMuted)
                TextField(theme.t("bible_find_book"), text: $query)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .foregroundStyle(c.ink)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(c.inkMuted) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(theme.t("search_clear"))
                }
            }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(c.background, in: Capsule())
            .overlay(Capsule().strokeBorder(c.line, lineWidth: 1))
            // A name is looked for in the whole Bible.
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                SectionPicker(titles: BookSection.allCases.map { theme.t($0.labelKey) },
                              section: Binding(get: { section }, set: { picked = $0 }))
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 10)
    }

    private func row(_ book: Book) -> some View {
        let c = theme.colors
        let lang = theme.language
        let isOpen = expanded == book.id
        let isCurrent = book.id == currentBook
        let count = book.chapterCount(lang)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { expanded = isOpen ? nil : book.id }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.name[lang]).textRole(theme.type.titleMedium).fontWeight(isCurrent ? .bold : .medium)
                            .foregroundStyle(isCurrent ? c.primary : c.ink)
                        if book.deuterocanonical {
                            Text(theme.t("bible_deutero")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer()
                    Text("\(count)").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(c.inkMuted)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                if let intro = book.intro?[lang], !intro.isEmpty {
                    Text(intro).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(4)
                        .padding(.horizontal, 16).padding(.bottom, 12)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 44, maximum: 52), spacing: 8)], spacing: 8) {
                    ForEach(1...max(count, 1), id: \.self) { ch in
                        let here = isCurrent && ch == currentChapter
                        Button {
                            dismiss()
                            onSelect(book.id, ch)
                        } label: {
                            Text("\(ch)").textRole(theme.type.labelLarge).fontWeight(here ? .bold : .medium)
                                .foregroundStyle(here ? c.onPrimary : c.ink)
                                .frame(width: 44, height: 44)
                                .background(here ? c.primary : c.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(here ? c.primary : c.line, lineWidth: 1))
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("\(book.name[lang]) \(ch)")
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 14)
                .transition(.opacity)
            }
        }
        .background(isOpen ? c.background.opacity(0.7) : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(isCurrent ? c.accent.opacity(0.7) : c.line.opacity(0.5), lineWidth: isCurrent ? 1 : 0.5))
    }
}

// MARK: Verse card

enum VerseCardStyle: CaseIterable, Hashable {
    case midnightGold, parchment, sacredOlive

    var title: L10n {
        switch self {
        case .midnightGold: L10n(en: L("card_style_night", .english), nl: L("card_style_night", .dutch))
        case .parchment: L10n(en: L("card_style_parchment", .english), nl: L("card_style_parchment", .dutch))
        case .sacredOlive: L10n(en: L("card_style_olive", .english), nl: L("card_style_olive", .dutch))
        }
    }

    var top: Color {
        switch self {
        case .midnightGold: Color(argb: 0xFF0E1726)
        case .parchment: Color(argb: 0xFFF7F0E2)
        case .sacredOlive: Color(argb: 0xFF1A2922)
        }
    }

    var bottom: Color {
        switch self {
        case .midnightGold: Color(argb: 0xFF1C2D48)
        case .parchment: Color(argb: 0xFFE6D9BF)
        case .sacredOlive: Color(argb: 0xFF2B4136)
        }
    }

    var text: Color {
        switch self {
        case .midnightGold: Color(argb: 0xFFF9F5EB)
        case .parchment: Color(argb: 0xFF281E15)
        case .sacredOlive: Color(argb: 0xFFF4F1EA)
        }
    }

    var accent: Color {
        switch self {
        case .midnightGold: Color(argb: 0xFFD4AF37)
        case .parchment: Color(argb: 0xFF8C5E32)
        case .sacredOlive: Color(argb: 0xFFC8A96A)
        }
    }
}

/** The card itself, used for the preview and, rendered larger, for the shared image. */
private struct VerseCard: View {
    @Environment(\.agape) private var theme
    let style: VerseCardStyle
    let text: String
    let reference: String
    let tradition: Tradition

    var body: some View {
        let long = text.count > 260
        let scripture = theme.type.scripture
        VStack(spacing: 14) {
            CrossMark(tradition: tradition, size: 30, color: style.accent)
            Text(text)
                .font(scripture.family.font(size: long ? 17 : 20, weight: scripture.weight, slanted: true))
                .lineSpacing(long ? 6 : 8)
                .foregroundStyle(style.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(style.accent.opacity(0.7)).frame(width: 42, height: 1)
            Text(reference.uppercased()).textRole(theme.type.labelLarge).tracking(1.8).foregroundStyle(style.accent)
                .multilineTextAlignment(.center)
            Text("A G A P E").font(.system(size: 10)).tracking(3).foregroundStyle(style.text.opacity(0.55))
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [style.top, style.bottom], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(style.accent.opacity(0.55), lineWidth: 1.5))
    }
}

/** Choose one of three styles and share the selected verses as an image. */
struct VerseCardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let verses: [Verse]
    let reference: String

    @State private var style = VerseCardStyle.midnightGold
    @State private var image: UIImage?

    private var cardText: String {
        verses.count == 1
            ? "“\(verses[0].text.trimmingCharacters(in: .whitespaces))”"
            : verses.map { "[\($0.verse)] \($0.text.trimmingCharacters(in: .whitespaces))" }.joined(separator: " ")
    }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 0) {
                Kicker(theme.t("verse_image_title"))
                Text(reference).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).multilineTextAlignment(.center)
                    .padding(.top, 4)
                VerseCard(style: style, text: cardText, reference: reference, tradition: model.tradition).padding(.top, 16)
                    .animation(.easeInOut(duration: 0.25), value: style)
                FlowLayout(spacing: 8, centred: true) {
                    ForEach(VerseCardStyle.allCases, id: \.self) { s in
                        ChoicePill(text: s.title[theme.language], selected: style == s) { style = s }
                    }
                }
                .padding(.top, 18)
                Group {
                    if let image {
                        let picture = Image(uiImage: image)
                        ShareLink(item: picture, message: Text("\(cardText)\n— \(reference)"),
                                  preview: SharePreview(reference, image: picture)) {
                            Text(theme.t("verse_image_share")).textRole(theme.type.labelLarge).foregroundStyle(c.onPrimary)
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .agapeGlassButton(prominent: true)
                    } else {
                        ProgressView()
                    }
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 22).padding(.vertical, 20)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
        .task(id: style) { render() }
    }

    /** A 1080 pixel wide picture of the card, for messages and social media. */
    private func render() {
        let renderer = ImageRenderer(content:
            VerseCard(style: style, text: cardText, reference: reference, tradition: model.tradition)
                .frame(width: 360)
                .padding(20)
                .background(style.bottom)
                .environment(\.agape, theme))
        renderer.scale = 3
        image = renderer.uiImage
    }
}
