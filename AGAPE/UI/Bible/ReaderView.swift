import SwiftUI
import UIKit

/**
 * The Bible reader. A chapter opens with its painted scene (unless the reader prefers plain text), a gold drop cap
 * on verse 1, and ends with "Meaning & Church Fathers": the explanation, the Fathers, the liturgy and where else to
 * read, in folding cards under the last verse. Tapping verses selects them, and a bar at the foot highlights, copies or shares them together,
 * makes a verse card or opens the first one with its commentary and note. The chapter can be read aloud, and the
 * title opens a quick book and chapter picker. A floating glass pill at the foot turns the chapters.
 */
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var book: String
    @State private var chapter: Int
    @State private var flash: Int
    @State private var verses: [Verse]?
    /** Verse numbers selected in this chapter. */
    @State private var selection: Set<Int> = []
    @State private var detail: Verse?
    @State private var meaning: ChapterMeaning?
    /** Bumped to scroll down to the Meaning section (from a verse without its own note). */
    @State private var meaningJump = 0
    @State private var showPicker = false
    @State private var showCard = false
    @State private var copied = false

    init(book: String, chapter: Int, focusVerse: Int = 0) {
        _book = State(initialValue: book)
        _chapter = State(initialValue: chapter)
        _flash = State(initialValue: focusVerse)
    }

    private var lang: AppLanguage { model.language }
    private var title: String { "\(model.content.bookName(book, lang)) \(chapter)" }
    private var chapterCount: Int { model.content.book(book)?.chapterCount(lang) ?? chapter }
    private var bookName: String { model.content.bookName(book, lang) }
    private var sortedSelection: [Int] { selection.sorted() }
    private var selectedVerses: [Verse] { (verses ?? []).filter { selection.contains($0.verse) } }
    private var selectionReference: String { VerseSelection.reference(bookName, chapter, sortedSelection) }

    var body: some View {
        let c = theme.colors
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    header.id("top")
                    if let verses {
                        let highlights = model.progress.highlightsIn(book, chapter)
                        ForEach(verses) { v in
                            VerseRow(verse: v, selected: selection.contains(v.verse),
                                     background: verseBackground(v.verse, highlights, nil), mark: mark(v)) { toggle(v.verse) }
                                .id(v.verse)
                        }
                        ChapterMeaningSection(book: book, chapter: chapter, meaning: meaning) { b, ch, v in open(b, ch, v) }
                            .id("meaning")
                        endCard.padding(.top, 28)
                    } else {
                        Spacer().frame(height: 200)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .onChange(of: meaningJump) { _, _ in withAnimation { proxy.scrollTo("meaning", anchor: .top) } }
            .task(id: "meaning.\(book).\(chapter).\(lang.tag).\(model.tradition.rawValue)") {
                // Start empty on every new key, so a switch of Church never shows the previous Church's reading meanwhile.
                meaning = nil
                let loaded = await ChapterMeaning.load(model, book: book, chapter: chapter, lang: lang, tradition: model.tradition)
                if !Task.isCancelled { meaning = loaded }
            }
            .task(id: "\(book).\(chapter).\(lang.tag)") {
                verses = await model.bible.chapter(book, chapter, lang)
                model.settings.lastPosition = ReadingPosition(book: book, chapter: chapter, verse: max(flash, 1))
                if flash > 0 {
                    try? await Task.sleep(for: .milliseconds(150))
                    withAnimation { proxy.scrollTo(flash, anchor: .center) }
                    try? await Task.sleep(for: .milliseconds(1600))
                    withAnimation(.easeOut(duration: 0.6)) { flash = 0 }
                } else {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
        }
        .background(c.background.ignoresSafeArea())
        .overlay(alignment: .bottom) { footer }
        .overlay(alignment: .top) {
            if copied {
                Text(lang == .dutch ? "Verzen gekopieerd" : "Verses copied")
                    .textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .agapeGlass(.surface, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: selection.isEmpty)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button { showPicker = true } label: {
                    HStack(spacing: 4) {
                        Text(title).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(c.inkMuted)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .agapeGlass(.clear, in: Capsule(), interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint(lang == .dutch ? "Kies boek en hoofdstuk" : "Select book & chapter")
            }
            ToolbarItem(placement: .topBarTrailing) { fontMenu }
        }
        .sheet(isPresented: $showPicker) {
            BookChapterPicker(currentBook: book, currentChapter: chapter) { b, ch in open(b, ch, 0) }
        }
        .sheet(isPresented: $showCard) {
            VerseCardSheet(verses: selectedVerses, reference: selectionReference)
        }
        .sheet(item: $detail) { v in
            VerseSheet(verse: v, openReference: { b, ch, verse in open(b, ch, verse) },
                       openMeaning: model.content.commentary(book, chapter) == nil ? nil : openMeaning)
        }
    }

    /** From a verse without its own note to what the chapter means: the verse sheet closes, the page goes to its Meaning section. */
    private func openMeaning() {
        detail = nil
        Task {
            // Let the verse sheet slide away before the page moves.
            try? await Task.sleep(for: .milliseconds(350))
            meaningJump += 1
        }
    }

    private func open(_ b: String, _ ch: Int, _ v: Int) {
        detail = nil
        selection = []
        flash = v
        book = b
        chapter = ch
        verses = nil
    }

    // MARK: Selection

    private func toggle(_ verse: Int) {
        if selection.contains(verse) { selection.remove(verse) } else { selection.insert(verse) }
    }

    /** Selection first, then the verse being read or just jumped to, then the verse's own highlight. */
    private func verseBackground(_ verse: Int, _ highlights: [Int: Int], _ spoken: Int?) -> Color {
        let c = theme.colors
        if selection.contains(verse) { return c.accent.opacity(0.22) }
        if spoken == verse || flash == verse { return c.primary.opacity(0.14) }
        if let i = highlights[verse], c.highlights.indices.contains(i) { return c.highlights[i] }
        return .clear
    }

    /** ◆ for a bookmark, ✎ for a note. */
    private func mark(_ v: Verse) -> String? {
        if model.progress.isBookmarked(v.ref) { return "◆" }
        if !model.progress.note(v.ref).isEmpty { return "✎" }
        return nil
    }

    /** The colour every selected verse already has, so tapping it again clears it. */
    private func sharedColor(_ highlights: [Int: Int]) -> Int? {
        guard let first = sortedSelection.first, let color = highlights[first] else { return nil }
        return sortedSelection.allSatisfy { highlights[$0] == color } ? color : nil
    }

    private func setHighlight(_ color: Int?) {
        for v in sortedSelection {
            let ref = VerseRef(book: book, chapter: chapter, verse: v)
            model.progress.setHighlight(ref, color, title: model.content.passageLabel(Passage(book, chapter, v), lang))
        }
        withAnimation(.snappy) { selection = [] }
    }

    private func copySelection() {
        UIPasteboard.general.string = VerseSelection.text(selectedVerses, selectionReference)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.snappy) { selection = []; copied = true }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeOut) { copied = false }
        }
    }

    /** The selection bar while verses are selected, otherwise the chapter pill. */
    @ViewBuilder private var footer: some View {
        if selection.isEmpty {
            chapterPill.padding(.bottom, 14)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            let highlights = model.progress.highlightsIn(book, chapter)
            let shared = sharedColor(highlights)
            VerseSelectionBar(
                reference: selectionReference,
                count: selection.count,
                activeColor: shared,
                shareText: VerseSelection.text(selectedVerses, selectionReference),
                onColor: { i in setHighlight(shared == i ? nil : i) },
                onClearHighlight: { setHighlight(nil) },
                onCopy: copySelection,
                onCard: { showCard = true },
                onDetails: { detail = selectedVerses.first },
                onClose: { withAnimation(.snappy) { selection = [] } }
            )
            .padding(.horizontal, 12).padding(.bottom, 10)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Parts

    /**
     * A title page for the chapter: the painted scene of this stretch of Scripture (unless the reader prefers plain
     * text), the large serif title, the tradition's cross and a quiet hint.
     */
    private var header: some View {
        let c = theme.colors
        let count = verses?.count ?? 0
        let dutch = lang == .dutch
        return VStack(alignment: .leading, spacing: 0) {
            if model.settings.readerIllustrations {
                ChapterBanner(book: book, chapter: chapter).padding(.leading, -4).padding(.bottom, 16)
            }
            Text(title).textRole(theme.type.displaySmall).foregroundStyle(c.ink).accessibilityAddTraits(.isHeader)
            CrossDivider(width: 96).padding(.vertical, 10)
            if count > 0 {
                let minutes = max(count / 12, 1)
                Label(dutch ? "\(count) verzen · ~\(minutes) min" : "\(count) verses · ~\(minutes) min", systemImage: "book")
                    .textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .overlay(Capsule().strokeBorder(c.line, lineWidth: 1))
                    .padding(.bottom, 8)
            }
            Text(theme.t("reader_select_hint"))
                .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
        }
        .padding(.leading, 4).padding(.top, 8).padding(.bottom, 18)
    }

    /** The end of the chapter: mark it read, and the book quiz after the last chapter. */
    private var endCard: some View {
        let c = theme.colors
        let isRead = model.progress.isRead(book, chapter)
        return AgapeCard {
            VStack(spacing: 0) {
                Ornament(width: 60)
                Text(theme.t("reader_end_of", title)).textRole(theme.type.titleLarge).foregroundStyle(c.ink).padding(.top, 8)
                Group {
                    if isRead {
                        Text(theme.t("reader_read_done")).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        Button {
                            withAnimation(.snappy) { model.progress.unmarkChapterRead(book, chapter) }
                        } label: {
                            Text(theme.t("reader_mark_unread")).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            withAnimation(.snappy) { model.progress.markChapterRead(book, chapter, title: title) }
                        } label: {
                            Text(theme.t("reader_mark_read")).textRole(theme.type.labelLarge).padding(.horizontal, 10).padding(.vertical, 4)
                        }
                        .agapeGlassButton(prominent: true)
                    }
                }
                .padding(.top, 14)
                // The book quiz after a book's last chapter. The chapter's own level lives on the Bible Journey (its tab
                // and Tobias on the book grid), so the page ends with the text and its meaning, not a game button.
                if chapter == chapterCount {
                    let name = model.content.bookName(book, lang)
                    quizChip(theme.t("book_end_quiz")) { nav.open(.quiz(key: "book:\(book)", title: name)) }
                        .padding(.top, 16)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func quizChip(_ text: String, icon: String = "questionmark.bubble", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(text, systemImage: icon)
                .textRole(theme.type.labelLarge)
                .foregroundStyle(theme.colors.ink)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .agapeGlass(.clear, in: Capsule(), interactive: true)
        }
        .buttonStyle(.plain)
    }

    private static let fontSizes: [(scale: Double, key: String)] = [
        (0.9, "font_small"), (1.0, "font_normal"), (1.15, "font_large"), (1.3, "font_xlarge"),
    ]

    private var fontMenu: some View {
        Menu {
            ForEach(Self.fontSizes, id: \.scale) { size in
                Button {
                    model.settings.fontScale = size.scale
                } label: {
                    if model.settings.fontScale == size.scale {
                        Label(theme.t(size.key), systemImage: "checkmark")
                    } else {
                        Text(theme.t(size.key))
                    }
                }
            }
        } label: {
            Image(systemName: "textformat.size")
        }
        .accessibilityLabel(theme.t("settings_font_size"))
    }

    /** A floating glass pill at the foot of the chapter: previous chapter, where you are, next chapter. */
    private var chapterPill: some View {
        let c = theme.colors
        let hasPrevious = chapter > 1
        let hasNext = chapter < chapterCount
        return HStack(spacing: 0) {
            Button { if hasPrevious { open(book, chapter - 1, 0) } } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .disabled(!hasPrevious)
            .accessibilityLabel(theme.t("reader_previous_chapter"))
            Button { showPicker = true } label: {
                Text(title).textRole(theme.type.labelLarge).foregroundStyle(c.ink).padding(.horizontal, 6)
                    .frame(height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { if hasNext { open(book, chapter + 1, 0) } } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .disabled(!hasNext)
            .accessibilityLabel(theme.t("reader_next_chapter"))
        }
        .foregroundStyle(c.ink)
        .padding(.horizontal, 4)
        .agapeGlass(.clear, in: Capsule(), interactive: true)
        .shadow(color: .black.opacity(c.isDark ? 0.3 : 0.12), radius: 14, y: 6)
    }
}

/**
 * One verse: a small gold number, then the text in the reading face, on its highlight colour. Selected verses are
 * underlined and outlined; a bookmark or a note shows as a small gold mark. Tapping selects or deselects.
 */
private struct VerseRow: View {
    @Environment(\.agape) private var theme
    let verse: Verse
    let selected: Bool
    let background: Color
    let mark: String?
    let onTap: () -> Void

    var body: some View {
        let c = theme.colors
        let number = Text("\(verse.verse)  ").font(theme.type.verseNumber.font).fontWeight(selected ? .bold : nil)
            .foregroundStyle(selected ? c.primary : c.accentText)
        let text = Text(verse.text).font(theme.type.scripture.font).foregroundStyle(c.ink).underline(selected, color: c.accent)
        let marker = Text(mark.map { "  \($0)" } ?? "").font(theme.type.scripture.font).foregroundStyle(c.accentText)
        Group {
            if verse.verse == 1 && !DropCapSplit.initial(verse.text).isEmpty {
                // The chapter opens with a gold drop cap in place of the verse number.
                DropCapText(text: verse.text, color: c.ink, capColor: c.accentText, underline: selected ? c.accent : nil,
                            suffix: mark == nil ? nil : marker)
            } else {
                Text("\(number)\(text)\(marker)")
                    .lineSpacing(theme.type.scripture.lineSpacing)
            }
        }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4).padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(background))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(selected ? c.accent.opacity(0.65) : .clear, lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .animation(.easeInOut(duration: 0.25), value: background)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(theme.t("reader_verse_a11y", verse.verse)). \(verse.text)")
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
