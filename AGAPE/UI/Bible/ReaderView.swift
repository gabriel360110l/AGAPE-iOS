import SwiftUI

/**
 * The Bible reader. The text stays clean: the Info button opens the chapter's explanation, how the Fathers read it and
 * where else to read; a verse opens its own sheet. A floating glass pill at the foot turns the chapters.
 */
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var book: String
    @State private var chapter: Int
    @State private var flash: Int
    @State private var verses: [Verse]?
    @State private var selected: Verse?
    @State private var showInfo = false

    init(book: String, chapter: Int, focusVerse: Int = 0) {
        _book = State(initialValue: book)
        _chapter = State(initialValue: chapter)
        _flash = State(initialValue: focusVerse)
    }

    private var lang: AppLanguage { model.language }
    private var title: String { "\(model.content.bookName(book, lang)) \(chapter)" }
    private var chapterCount: Int { model.content.book(book)?.chapterCount(lang) ?? chapter }

    var body: some View {
        let c = theme.colors
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    header.id("top")
                    if let verses {
                        ForEach(verses) { v in
                            VerseRow(verse: v, highlighted: flash == v.verse || selected?.verse == v.verse) { selected = v }
                                .id(v.verse)
                        }
                        endCard.padding(.top, 28)
                    } else {
                        Spacer().frame(height: 200)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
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
        .overlay(alignment: .bottom) { chapterPill.padding(.bottom, 14) }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showInfo = true } label: { Image(systemName: "info.circle") }
                    .accessibilityLabel(theme.t("reader_guide"))
            }
            ToolbarItem(placement: .topBarTrailing) { fontMenu }
        }
        .sheet(isPresented: $showInfo) {
            ChapterInfoSheet(book: book, chapter: chapter) { b, ch, v in open(b, ch, v) }
        }
        .sheet(item: $selected) { v in
            VerseSheet(verse: v) { b, ch, verse in open(b, ch, verse) }
        }
    }

    private func open(_ b: String, _ ch: Int, _ v: Int) {
        selected = nil
        showInfo = false
        flash = v
        book = b
        chapter = ch
        verses = nil
    }

    // MARK: Parts

    /** A title page for the chapter: large serif title, a gold rule and a quiet hint. */
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).textRole(theme.type.displaySmall).foregroundStyle(theme.colors.ink).accessibilityAddTraits(.isHeader)
            GoldRule().padding(.vertical, 10)
            Text(theme.t("reader_select_hint")).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.inkFaint)
        }
        .padding(.leading, 4).padding(.top, 8).padding(.bottom, 18)
    }

    /** The end of the chapter: mark it read, then the chapter quiz, and the book quiz after the last chapter. */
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
                    } else {
                        Button {
                            withAnimation(.snappy) { model.progress.markChapterRead(book, chapter) }
                        } label: {
                            Text(theme.t("reader_mark_read")).textRole(theme.type.labelLarge).padding(.horizontal, 10).padding(.vertical, 4)
                        }
                        .agapeGlassButton(prominent: true)
                    }
                }
                .padding(.top, 14)
                HStack(spacing: 10) {
                    quizChip(theme.t("chapter_quiz")) { nav.open(.quiz(key: "chapter:\(book).\(chapter)", title: title)) }
                    if chapter == chapterCount {
                        let name = model.content.bookName(book, lang)
                        quizChip(theme.t("book_end_quiz")) { nav.open(.quiz(key: "book:\(book)", title: name)) }
                    }
                }
                .padding(.top, 16)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func quizChip(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(text, systemImage: "questionmark.bubble")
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
            Text(title).textRole(theme.type.labelLarge).foregroundStyle(c.ink).padding(.horizontal, 6)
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

/** One verse: a small gold number, then the text in the reading face. Tapping opens the verse sheet. */
private struct VerseRow: View {
    @Environment(\.agape) private var theme
    let verse: Verse
    let highlighted: Bool
    let onTap: () -> Void

    var body: some View {
        let c = theme.colors
        let number = Text("\(verse.verse)  ").font(theme.type.verseNumber.font).foregroundStyle(c.accent)
        let text = Text(verse.text).font(theme.type.scripture.font).foregroundStyle(c.ink)
        Text("\(number)\(text)")
            .lineSpacing(theme.type.scripture.lineSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4).padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(highlighted ? c.accent.opacity(0.18) : .clear))
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .animation(.easeInOut(duration: 0.3), value: highlighted)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(theme.t("reader_verse_a11y", verse.verse)). \(verse.text)")
            .accessibilityAddTraits(.isButton)
    }
}
