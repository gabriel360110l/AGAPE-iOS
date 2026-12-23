import SwiftUI
import UIKit

/**
 * The Bible reader. A chapter opens with its painted scene (unless the reader prefers plain text) and a gold drop cap
 * on verse 1. Tapping verses selects them, and a bar at the foot highlights, copies or shares them together, makes a
 * verse card or opens the first one with its commentary and note. The title opens a quick book and chapter picker.
 * The "i" in the top bar opens "Meaning & Church Fathers". At the foot (ReaderBars.swift) stand the app's tabs with the
 * chapter pill above them; all bars fold together while reading on and open again on scrolling back a little. At the
 * end of the chapter the pill turns into "Mark as read", ready only after real reading (see `ReadGate`).
 */
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    /** The chapter this page was opened with; the reader turns to other chapters on the same page. */
    private let opened: (book: String, chapter: Int)
    @State private var book: String
    @State private var chapter: Int
    @State private var flash: Int
    /** The verse to open at without lighting it: where the page stood when the app closed. */
    @State private var at: Int
    @State private var verses: [Verse]?
    /** The chapter and language that stand on the page; coming back from a quiz or a prayer does not open it anew. */
    @State private var shown = ""
    /** Counts the chapters opened from this page, so opening the same one again (a verse in this very chapter) is seen too. */
    @State private var turn = 0
    @State private var track = ReaderTrack()
    /** Verse numbers selected in this chapter. */
    @State private var selection: Set<Int> = []
    @State private var detail: Verse?
    @State private var showPicker = false
    @State private var showCard = false
    @State private var copied = false

    // All bars fold as one while reading on (ScrollFold) and open at the top, at the end, or on scrolling back.
    @State private var folded = false
    /** The chapter is being brought to its verse: that scrolling does not fold the bars. */
    @State private var placing = true
    @State private var fold = ScrollFold()
    @State private var lastOffset: CGFloat = 0
    @State private var atTop = true
    /** The chapter has been read to its end: the card under the last verse is on screen, clear of the bars. */
    @State private var atEnd = false
    // "Mark as read" waits for real reading: time on the chapter while the app is in front and a stay at its end.
    @State private var readMs = 0
    @State private var endMs = 0
    @State private var gate: Double = 0
    @State private var justMarked = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(book: String, chapter: Int, focusVerse: Int = 0, at: Int = 0) {
        opened = (book, chapter)
        _book = State(initialValue: book)
        _chapter = State(initialValue: chapter)
        _flash = State(initialValue: focusVerse)
        _at = State(initialValue: at)
    }

    private var lang: AppLanguage { model.language }
    private var title: String { "\(model.content.bookName(book, lang)) \(chapter)" }
    private var chapterCount: Int { model.content.book(book)?.chapterCount(lang, model.tradition) ?? chapter }
    private var bookName: String { model.content.bookName(book, lang) }
    private var sortedSelection: [Int] { selection.sorted() }
    private var selectedVerses: [Verse] { (verses ?? []).filter { selection.contains($0.verse) } }
    private var selectionReference: String { VerseSelection.reference(bookName, chapter, sortedSelection) }

    var body: some View {
        let c = theme.colors
        ScrollViewReader { proxy in
            ScrollView {
                // Not a lazy stack: that only guesses where the verses further on stand, and since iOS 27 it no longer
                // scrolls to them. Here each verse has its place at once, so the page can open at any of them.
                VStack(alignment: .leading, spacing: 2) {
                    header.id("top")
                    if let verses {
                        let highlights = model.progress.highlightsIn(book, chapter)
                        ForEach(verses) { v in
                            VerseRow(verse: v, selected: selection.contains(v.verse),
                                     background: verseBackground(v.verse, highlights), mark: mark(v)) { toggle(v.verse) }
                                .equatable()
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[v.verse] = $0 }
                                // On the outside: a modifier around it would hide the id from the page.
                                .id(v.verse)
                        }
                        // Once most of it is on screen, the last verse stands clear of the bars: the chapter is read.
                        endCard.padding(.top, 28)
                            .onScrollVisibilityChange(threshold: 0.6) { visible in atEnd = visible }
                    } else {
                        Spacer().frame(height: 200)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, BarGeometry.openHeight + 40)
                .coordinateSpace(.named("chapter"))
            }
            .onScrollGeometryChange(for: CGFloat.self) { geo in geo.contentOffset.y + geo.contentInsets.top } action: { _, y in
                onScroll(y)
            }
            .task(id: "\(pageKey).\(turn)") { await show(proxy) }
        }
        .background(c.background.ignoresSafeArea())
        .overlay {
            BottomVeil(reach: (folded ? BarGeometry.tabBar : BarGeometry.openHeight) + 24,
                       half: theme.glass ? 0.81 : 0.86, foot: theme.glass ? 0.90 : 0.96)
        }
        .overlay(alignment: .bottom) { footer }
        .task(id: "gate.\(book).\(chapter).\(scenePhase == .active)") { await runGate() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { savePlace() } }
        .onDisappear { ReaderProbe.log("disappears"); savePlace() }
        .onChange(of: atEnd) { _, end in if end { openBars() } }
        .onChange(of: nav.tab) { openBars() }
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
        .hidesTabBar()
        .toolbar {
            ToolbarItem(placement: .principal) {
                // Folded it is only the chapter's name, small; a tap then opens the bars.
                Button { if folded { openBars() } else { showPicker = true } } label: {
                    HStack(spacing: 4) {
                        Text(title).textRole(folded ? theme.type.labelMedium : theme.type.titleSmall)
                            .foregroundStyle(folded ? c.inkMuted : c.ink).lineLimit(1)
                        if !folded {
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(c.inkMuted)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, folded ? 3 : 5)
                    .agapeGlass(.clear, in: Capsule(), interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint(folded ? theme.t("reader_bars_show") : (lang == .dutch ? "Kies boek en hoofdstuk" : "Select book & chapter"))
            }
            if !folded {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if model.content.commentary(book, chapter) != nil {
                        Button(action: openMeaning) { Image(systemName: "info.circle") }
                            .tint(c.accentText)
                            .accessibilityLabel(theme.t("meaning_title"))
                            .accessibilityHint(theme.t("meaning_open"))
                    }
                    fontMenu
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            BookChapterPicker(currentBook: book, currentChapter: chapter) { b, ch in open(b, ch, 0) }
        }
        .sheet(isPresented: $showCard) {
            VerseCardSheet(verses: selectedVerses, reference: selectionReference)
        }
        .sheet(item: $detail) { v in
            VerseSheet(verse: v, openReference: { b, ch, verse in follow(b, ch, verse) },
                       openMeaning: model.content.commentary(book, chapter) == nil ? nil : openMeaning)
        }
    }

    /** What the chapter means has its own page; from a verse, its sheet closes first. */
    private func openMeaning() {
        detail = nil
        nav.open(.meaning(book: book, chapter: chapter))
    }

    /** A cross-reference opens on top of this chapter, so going back comes out at the same verse. */
    private func follow(_ b: String, _ ch: Int, _ v: Int) {
        detail = nil
        selection = []
        nav.open(.reader(book: b, chapter: ch, verse: v))
    }

    // MARK: The chapter on the page

    private var pageKey: String { "\(book).\(chapter).\(lang.tag)" }

    /** Reads the chapter and brings it to its verse: the one asked for, the one it was left at, or the title. */
    private func show(_ proxy: ScrollViewProxy) async {
        let key = pageKey
        ReaderProbe.log("show \(key), shown \(shown), flash \(flash), at \(at), track \(ObjectIdentifier(track).hashValue % 9973)")
        guard shown != key else { return }
        // Another language of the same chapter opens at the verse being read.
        if shown.hasPrefix("\(book).\(chapter).") { at = track.topVerse }
        readMs = 0; endMs = 0; gate = 0; justMarked = false; atEnd = false; placing = true
        openBars()
        let read = await model.bible.chapter(book, chapter, lang)
        guard !Task.isCancelled else { return }
        verses = read
        // The same chapter can be shorter in another language (the Psalms).
        let last = read.last?.verse ?? 0
        track.tops = track.tops.filter { $0.key <= last }
        model.settings.lastPosition = ReadingPosition(book: book, chapter: chapter, verse: max(flash, 1))
        let lit = flash
        await laidOut(lit > 0 ? lit : at, after: lit > 0 ? 150 : 30)
        ReaderProbe.log("laid out: \(verses?.count ?? 0) verses, \(track.tops.count) tops, \(track.tops[max(lit, at)] ?? -1), cancelled \(Task.isCancelled)")
        // Left before it stood at its verse: it starts again when it comes back.
        guard !Task.isCancelled else { return }
        shown = key
        if lit > 0 {
            withAnimation { proxy.scrollTo(lit, anchor: .center) }
            try? await Task.sleep(for: .milliseconds(600))
            placing = false
            ReaderProbe.log("placed at \(track.offset), cancelled \(Task.isCancelled)")
            try? await Task.sleep(for: .milliseconds(1000))
            withAnimation(.easeOut(duration: 0.6)) { flash = 0 }
        } else {
            if at > 0 { proxy.scrollTo(at, anchor: .top) } else { proxy.scrollTo("top", anchor: .top) }
            await arrived(at)
            ReaderProbe.log("arrived at \(track.offset), cancelled \(Task.isCancelled)")
            at = 0
            placing = false
        }
        model.placed = true
        if LaunchArguments.readerFolded { folded = true }
        if ReaderProbe.on {
            let verse = max(lit, 16)
            proxy.scrollTo(verse, anchor: .top)
            try? await Task.sleep(for: .milliseconds(500))
            ReaderProbe.log("once more by its own id: \(track.offset)")
            proxy.scrollTo(chapter * 1000 + verse, anchor: .top)
            try? await Task.sleep(for: .milliseconds(500))
            ReaderProbe.log("once more by the id of ForEach: \(track.offset)")
        }
        ReaderProbe.log("done at \(track.offset)")
    }

    /** Waits a moment, and then until that verse has its place on the page (half a second at most; 0 is the title). */
    private func laidOut(_ verse: Int, after ms: Int) async {
        try? await Task.sleep(for: .milliseconds(ms))
        for _ in 0..<50 where verse > 0 && track.tops[verse] == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /**
     * The page only moves a moment after it was told to. Until it stands at that verse (half a second at most; a verse near
     * the end cannot come all the way up), the jump neither folds the bars nor counts as the place that was read.
     */
    private func arrived(_ verse: Int) async {
        try? await Task.sleep(for: .milliseconds(50))
        for _ in 0..<45 where track.topVerse != verse { try? await Task.sleep(for: .milliseconds(10)) }
    }

    /** Written down once the page stands still and when it is left, so the next launch opens the chapter at this verse. */
    private func savePlace() {
        guard shown == pageKey, !placing else { return }
        model.places.save(ReaderPlace(openedBook: opened.book, openedChapter: opened.chapter, book: book, chapter: chapter, verse: track.topVerse))
    }

    // MARK: Folding and the read gate

    private func onScroll(_ y: CGFloat) {
        let dy = y - lastOffset
        ReaderProbe.log("offset \(y)")
        lastOffset = y
        track.offset = y
        track.movedAt = Date()
        atTop = y < 40
        if placing || LaunchArguments.readerFolded { return }
        if atTop || atEnd {
            if folded { openBars() }
            return
        }
        if let f = fold.onScroll(dy), f != folded { setFolded(f) }
    }

    private func openBars() {
        fold.reset()
        if folded { setFolded(false) }
    }

    /** One spring for every bar, so they can never disagree. */
    private func setFolded(_ value: Bool) {
        ReaderProbe.log("folded \(value)")
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82)) { folded = value }
    }

    /** Another tab, or (on the tab the reader is in) back to that tab's own page. */
    private func select(_ tab: AppTab) {
        if tab == nav.tab { nav.popToRoot() } else { nav.tab = tab }
    }

    /** Counts the time on the chapter while the app is in front, and the stay at its end, every tenth of a second. */
    private func runGate() async {
        guard scenePhase == .active else { return }
        var last = Date()
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            guard verses != nil else { last = Date(); continue }
            let now = Date()
            let dt = min(max(Int(now.timeIntervalSince(last) * 1000), 0), 500)
            last = now
            if now.timeIntervalSince(track.movedAt) > 0.4 { savePlace() }
            readMs += dt
            let read = model.progress.isRead(book, chapter)
            endMs = atEnd && !read ? endMs + dt : 0
            let words = ReadGate.words((verses ?? []).map(\.text))
            gate = endMs > 0 ? ReadGate.progress(readMs: readMs, endMs: endMs, words: words) : 0
        }
    }

    private func markRead() {
        guard gate >= 1, !model.progress.isRead(book, chapter) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.snappy) { model.progress.markChapterRead(book, chapter, title: title) }
        justMarked = true
        Task {
            try? await Task.sleep(for: .milliseconds(1400))
            justMarked = false
        }
    }

    private func open(_ b: String, _ ch: Int, _ v: Int) {
        detail = nil
        selection = []
        flash = v
        at = 0
        book = b
        chapter = ch
        verses = nil
        shown = ""
        track.tops = [:]
        turn += 1
    }

    // MARK: Selection

    private func toggle(_ verse: Int) {
        if selection.contains(verse) { selection.remove(verse) } else { selection.insert(verse) }
    }

    /** Selection first, then the verse just jumped to, then the verse's own highlight. */
    private func verseBackground(_ verse: Int, _ highlights: [Int: Int]) -> Color {
        let c = theme.colors
        if selection.contains(verse) { return c.accent.opacity(0.22) }
        if flash == verse { return c.primary.opacity(0.14) }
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
            let isRead = model.progress.isRead(book, chapter)
            ReaderBottomBar(
                fold: folded ? 1 : 0,
                title: title,
                mode: pillMode(atEnd: atEnd, isRead: isRead, gateOpen: gate >= 1, justMarked: justMarked),
                gate: gate,
                isRead: isRead,
                current: nav.tab,
                previous: chapter > 1 ? { open(book, chapter - 1, 0) } : nil,
                next: chapter < chapterCount ? { open(book, chapter + 1, 0) } : nil,
                pick: { showPicker = true },
                markRead: markRead,
                onExpand: openBars,
                onSelect: select
            )
            .transition(.opacity)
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
                onDetails: {
                    detail = selectedVerses.first
                    if let v = detail { model.settings.lastPosition = ReadingPosition(book: book, chapter: chapter, verse: v.verse) }
                },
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

    /**
     * The end of the chapter, in one quiet card. Marking it read is done in the pill below, which turns into "Mark as
     * read" here; the card says when it is read (with a way back) and offers the chapter's quiz, and after a book's last
     * chapter the book quiz.
     */
    private var endCard: some View {
        let c = theme.colors
        let isRead = model.progress.isRead(book, chapter)
        return AgapeCard {
            VStack(spacing: 0) {
                Ornament(width: 60)
                Text(theme.t("reader_end_of", title)).textRole(theme.type.titleLarge).foregroundStyle(c.ink).padding(.top, 8)
                if isRead {
                    VStack(spacing: 0) {
                        Text(theme.t("reader_read_done")).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        Button {
                            withAnimation(.snappy) { model.progress.unmarkChapterRead(book, chapter) }
                        } label: {
                            Text(theme.t("reader_mark_unread")).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 14)
                }
                quizChip(theme.t("reader_take_quiz")) { nav.open(.quiz(key: "chapter:\(book).\(chapter)", title: title)) }
                    .padding(.top, 16)
                // The book quiz after a book's last chapter.
                if chapter == chapterCount {
                    let name = model.content.bookName(book, lang)
                    quizChip(theme.t("book_end_quiz")) { nav.open(.quiz(key: "book:\(book)", title: name)) }
                        .padding(.top, 10)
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
}

/** Temporary: what the reader does, for the probe of scrolling on iOS 27. */
@MainActor enum ReaderProbe {
    static var on = false
    static var lines: [String] = []
    private static let start = Date()
    static func log(_ what: String) {
        guard lines.count < 200 else { return }
        lines.append("\(Int(Date().timeIntervalSince(start) * 1000)) \(what)")
    }
}

/** Where the page and its verses stand, to know which verse is at the top. Not observed: it changes with every scroll. */
private final class ReaderTrack {
    /** The top of every verse, measured from the top of the chapter. */
    var tops: [Int: CGFloat] = [:]
    var offset: CGFloat = 0
    var movedAt = Date.distantPast

    /** The verse at the top of the page; 0 while the title still stands above the first. */
    var topVerse: Int { tops.filter { $0.value <= offset + 12 }.keys.max() ?? 0 }
}

/**
 * One verse: a small gold number, then the text in the reading face, on its highlight colour. Selected verses are
 * underlined and outlined; a bookmark or a note shows as a small gold mark. Tapping selects or deselects.
 */
private struct VerseRow: View, Equatable {
    @Environment(\.agape) private var theme
    let verse: Verse
    let selected: Bool
    let background: Color
    let mark: String?
    let onTap: () -> Void

    /** The same verse in the same state is not drawn again when something else on the page changes. */
    nonisolated static func == (a: VerseRow, b: VerseRow) -> Bool {
        a.verse == b.verse && a.selected == b.selected && a.background == b.background && a.mark == b.mark
    }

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
