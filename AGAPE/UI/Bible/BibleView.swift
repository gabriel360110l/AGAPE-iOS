import SwiftUI

/**
 * The Bible tab (BibleScreen.kt): the books of the chosen Church's canon as a grid of painted cards in reading order,
 * joined by a dashed path, with Tobias on the book of the reader's Bible Journey stop. A card opens a chapter picker.
 * Church: the councils, the Fathers, the heads of the churches and articles on the tradition and its history.
 * The title, the Books · Church choice and the testaments stay pinned under the status bar.
 */
struct BibleView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    private enum Tab: Hashable { case books, church }

    @State private var tab: Tab = .books
    @State private var section: BookSection = .ot
    @State private var query = ""
    @State private var searching = false
    @State private var picked: Book?
    @State private var info = false

    var body: some View {
        let c = theme.colors
        VStack(spacing: 0) {
            header
            switch tab {
            case .books: books
            case .church:
                ScrollView {
                    ChurchSectionView()
                        .padding(.top, 8).padding(.bottom, 120)
                        .frame(maxWidth: 720).frame(maxWidth: .infinity)
                }
            }
        }
        .background(c.background)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $picked) { book in
            ChapterPickerSheet(book: book, read: model.progress.readByBook[book.id] ?? [], journeyChapter: journeyMark?.book == book.id ? journeyMark?.chapter : nil) { ch in
                picked = nil
                nav.open(.reader(book: book.id, chapter: ch))
            }
        }
        .sheet(isPresented: $info) { BibleInfoSheet() }
    }

    // MARK: Header

    private var header: some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 2) {
                    Kicker(theme.t(model.tradition.nameKey), color: c.inkMuted)
                    Text(theme.t("tab_bible")).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer()
                if tab == .books {
                    Button {
                        searching.toggle()
                        if !searching { query = "" }
                    } label: {
                        Image(systemName: searching ? "xmark" : "magnifyingglass")
                            .font(.system(size: 17, weight: .medium)).foregroundStyle(c.inkMuted)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(theme.t(searching ? "search_clear" : "bible_search_open"))
                }
                InfoButton { info = true }
            }
            .padding(.leading, 20).padding(.trailing, 8)

            Picker("", selection: $tab) {
                Text(theme.t("bible_books")).tag(Tab.books)
                Text(theme.t("bible_church")).tag(Tab.church)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            if tab == .books && query.trimmingCharacters(in: .whitespaces).isEmpty {
                Picker("", selection: $section) {
                    ForEach(BookSection.allCases, id: \.self) { s in Text(theme.t(s.labelKey)).tag(s) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
            }
            if tab == .books && searching {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(c.inkMuted)
                    TextField(theme.t("bible_find_book"), text: $query)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .foregroundStyle(c.ink)
                }
                .padding(.horizontal, 14).frame(height: 44)
                .background(c.surface, in: theme.cardShape)
                .overlay(theme.cardShape.strokeBorder(c.line, lineWidth: 0.8))
                .padding(.horizontal, 16)
            }
        }
        .padding(.top, 8).padding(.bottom, 8)
        .frame(maxWidth: 720).frame(maxWidth: .infinity)
        .background(c.background)
    }

    // MARK: The grid

    private var journeyStop: Level? {
        let worlds = model.game.worlds(model.content, model.tradition, model.language)
        return GamePath.currentStop(worlds, model.game.state.stars)
    }

    private var journeyMark: BookGrid.Mark? { BookGrid.mark(journeyStop) }

    private var books: some View {
        let lang = theme.language
        let canon = model.content.canon(model.tradition, model.language)
        let read = model.progress.readByBook
        let shown = BookSection.filter(canon, query: query, section: section, lang: lang)
        let joined = query.trimmingCharacters(in: .whitespaces).isEmpty
        let stop = journeyStop
        let mark = BookGrid.mark(stop)
        let here = mark.flatMap { m in shown.firstIndex { $0.id == m.book } } ?? -1
        return GeometryReader { geo in
            let width = min(geo.size.width, 720)
            let columns = BookGrid.columns(width: width)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: BookCard.gap), count: columns), spacing: BookCard.gap) {
                    Section {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { i, book in
                            let chapters = book.chapterCount(lang)
                            BookCard(
                                book: book,
                                chapters: chapters,
                                progress: BookGrid.progress(read[book.id] ?? [], chapters: chapters),
                                link: joined ? BookGrid.link(i, count: shown.count, columns: columns) : .none,
                                columns: columns,
                                walked: here >= 0 && i < here,
                                journey: mark?.book == book.id ? mark : nil,
                                onOpen: { picked = book },
                                onJourney: { if let stop { nav.open(.journeyLevel(id: stop.id)) } else { nav.open(.journey) } }
                            )
                        }
                    } header: {
                        HStack(spacing: BookCard.gap) {
                            Shortcut(title: theme.t("plans_title"), action: { nav.open(.plans) }) {
                                Text("✠").font(.system(size: 20)).foregroundStyle(theme.colors.accentText)
                            }
                            Shortcut(title: theme.t("journey_title"), action: { nav.open(.journey) }) {
                                Tobias(size: 26)
                            }
                        }
                        .padding(.bottom, 4)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 120)
                .frame(width: width)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }
}

/** Old Testament, New Testament or the Gospels; a search query looks through every book. */
enum BookSection: CaseIterable, Hashable {
    case ot, nt, gospels

    var labelKey: String {
        switch self {
        case .ot: "bible_ot"
        case .nt: "bible_nt"
        case .gospels: "bible_gospels"
        }
    }

    static let gospelBooks: Set<String> = ["MAT", "MRK", "LUK", "JHN"]

    /** The books a query or a section asks for, in canon order. */
    static func filter(_ books: [Book], query: String, section: BookSection, lang: AppLanguage) -> [Book] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            let fold: (String) -> String = { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
            let needle = fold(q)
            return books.filter { b in
                fold(b.name[lang]).contains(needle) || fold(b.name.en).contains(needle) || fold(b.id).hasPrefix(needle)
            }
        }
        switch section {
        case .gospels: return books.filter { gospelBooks.contains($0.id) }
        case .ot: return books.filter { $0.testament == .OT }
        case .nt: return books.filter { $0.testament == .NT }
        }
    }
}

/** A small card above the books for reading plans and the Journey: a name and a sign, the explanation is behind i. */
private struct Shortcut<Sign: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    let action: () -> Void
    @ViewBuilder let sign: () -> Sign

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            HStack(spacing: 8) {
                sign()
                Text(title).textRole(theme.type.titleSmall).foregroundStyle(c.ink).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(c.inkFaint)
            }
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(c.surfaceSunken.opacity(0.55), in: theme.cardShape)
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
    }
}

/**
 * One book on the grid: its painting, its name, a quiet chapter count and, once begun, a thin bar of how much is read.
 * A dashed line leads on to the next book in reading order (gold where the Journey has already passed); Tobias sits on
 * the book of the reader's Journey stop with the chapter below him.
 */
private struct BookCard: View {
    static let gap: CGFloat = 12

    @Environment(\.agape) private var theme
    let book: Book
    let chapters: Int
    let progress: Double
    let link: BookGrid.Link
    let columns: Int
    let walked: Bool
    let journey: BookGrid.Mark?
    let onOpen: () -> Void
    let onJourney: () -> Void

    var body: some View {
        let c = theme.colors
        let done = progress >= 1
        Button(action: onOpen) {
            ZStack(alignment: .bottomLeading) {
                BookArtView(book: book.id)
                VStack(alignment: .leading, spacing: 0) {
                    if book.deuterocanonical {
                        Text(theme.t("bible_deutero")).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted).lineLimit(1)
                            .padding(.horizontal, 8).padding(.vertical, 1)
                            .background(c.surface.opacity(0.85), in: Capsule())
                            .padding(8)
                    }
                    Spacer(minLength: 0)
                    // The name, chapter count and progress sit on a flat veil of the card's own colour, so they stay
                    // crisp over any scene in light and dark mode (BookArtTests keeps them at 4.5:1).
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.name[theme.language]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            .lineLimit(2).minimumScaleFactor(0.85)
                            .padding(.trailing, journey != nil ? 30 : 0)
                        HStack {
                            Text(theme.plural("bible_chapters", chapters)).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted).lineLimit(1)
                            Spacer(minLength: 0)
                            if done { Text("✓").textRole(theme.type.labelLarge).foregroundStyle(c.accentText) }
                        }
                        Capsule().fill(progress > 0 ? c.line.opacity(0.6) : .clear).frame(height: 3)
                            .overlay(alignment: .leading) {
                                if progress > 0 {
                                    GeometryReader { g in
                                        Capsule().fill(done ? c.accent : c.primary.opacity(0.8))
                                            .frame(width: g.size.width * min(max(progress, 0.04), 1))
                                    }
                                }
                            }
                    }
                    .padding(EdgeInsets(top: 8, leading: 12, bottom: 12, trailing: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BookCardVeil.color(c.surface))
                }
            }
            .aspectRatio(1.18, contentMode: .fit)
            .clipShape(theme.cardShape)
            .overlay(theme.cardShape.strokeBorder(journey != nil ? c.accent : c.line, lineWidth: journey != nil ? 1.5 : 0.8))
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText(done))
        .accessibilityHint(theme.t("bible_pick_chapter"))
        .background(alignment: .topLeading) { PathLink(link: link, columns: columns, walked: walked) }
        .overlay(alignment: .topTrailing) {
            if let journey { JourneyMarker(mark: journey, action: onJourney).offset(x: 4, y: -14) }
        }
    }

    private func accessibilityText(_ done: Bool) -> String {
        var parts = [book.name[theme.language], theme.plural("bible_chapters", chapters)]
        if done { parts.append(theme.t("bible_book_done")) }
        else if progress > 0 { parts.append(theme.t("bible_book_started", Int(progress * 100))) }
        if book.deuterocanonical { parts.append(theme.t("bible_deutero")) }
        return parts.joined(separator: ", ")
    }
}

/** The dashed path from a card to the next book: right across the gap, or down, back and into the next row. */
private struct PathLink: View {
    @Environment(\.agape) private var theme
    let link: BookGrid.Link
    let columns: Int
    let walked: Bool

    var body: some View {
        let color = walked ? theme.colors.accent.opacity(0.7) : theme.colors.line
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, gap = BookCard.gap
            Path { p in
                switch link {
                case .right:
                    p.move(to: CGPoint(x: w, y: h / 2)); p.addLine(to: CGPoint(x: w + gap, y: h / 2))
                case .wrap:
                    let midY = h + gap / 2
                    let startX = w / 2
                    let endX = startX - CGFloat(columns - 1) * (w + gap)
                    p.move(to: CGPoint(x: startX, y: h)); p.addLine(to: CGPoint(x: startX, y: midY))
                    p.addLine(to: CGPoint(x: endX, y: midY)); p.addLine(to: CGPoint(x: endX, y: h + gap))
                case .none: break
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/** Tobias standing on the card's corner, gently bobbing (still with Reduce Motion), with the chapter below him. */
private struct JourneyMarker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mark: BookGrid.Mark
    let action: () -> Void
    @State private var up = false

    var body: some View {
        let c = theme.colors
        let name = model.content.book(mark.book)?.name[theme.language] ?? mark.book
        Button(action: action) {
            VStack(spacing: 0) {
                Tobias(size: 30).offset(y: up && !reduceMotion ? -3 : 0)
                Text(mark.milestone ? "★" : theme.t("bible_journey_badge", mark.chapter))
                    .textRole(theme.type.labelSmall).foregroundStyle(c.onAccent)
                    .padding(.horizontal, 8).padding(.vertical, 1)
                    .background(c.accent, in: Capsule())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.t("bible_journey_here", name, mark.chapter))
        .accessibilityHint(theme.t("bible_journey_continue"))
        .accessibilityAddTraits(.isButton)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { up = true }
        }
        .onChange(of: reduceMotion) { _, still in
            if still { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { up = false } }
        }
    }
}

/** The chapters of one book as a grid of numbers: read chapters tinted, the Journey's chapter ringed in gold. */
private struct ChapterPickerSheet: View {
    @Environment(\.agape) private var theme
    let book: Book
    let read: Set<Int>
    let journeyChapter: Int?
    let onPick: (Int) -> Void

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let chapters = book.chapterCount(lang)
        let readCount = read.filter { (1...max(chapters, 1)).contains($0) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Kicker(theme.t("bible_pick_chapter"))
                Text(book.name[lang]).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                Text(readCount > 0 ? theme.t("bible_progress_read", readCount, chapters) : theme.plural("bible_chapters", chapters))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                if let intro = book.intro?[lang], !intro.isEmpty {
                    Text(intro).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(3)
                        .padding(.vertical, 6)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], spacing: 8) {
                    ForEach(1...max(chapters, 1), id: \.self) { ch in
                        let isRead = read.contains(ch)
                        let isJourney = ch == journeyChapter
                        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                        Button { onPick(ch) } label: {
                            Text("\(ch)").textRole(theme.type.labelLarge)
                                .foregroundStyle(isRead ? c.primary : c.ink)
                                .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                                .background(isRead ? c.primary.opacity(0.14) : c.surfaceSunken.opacity(0.5), in: shape)
                                .overlay(shape.strokeBorder(isJourney ? c.accent : c.line, lineWidth: isJourney ? 2 : 0.8))
                                .contentShape(shape)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("\(theme.t("bible_chapter")) \(ch)" + (isRead ? ", \(theme.t("bible_chapter_read"))" : ""))
                    }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
    }
}

/** What used to stand on the page itself: plans, the Journey and its path, and the translations used. */
private struct BibleInfoSheet: View {
    @Environment(\.agape) private var theme

    var body: some View {
        InfoSheet(title: theme.t("bible_info_title")) {
            InfoSection(theme.t("bible_info_grid_heading"), theme.t("bible_info_grid"))
            InfoSection(theme.t("journey_title"), theme.t("bible_info_journey"))
            InfoSection(theme.t("plans_title"), theme.t("bible_plans_hint"))
            InfoSection(theme.t("bible_info_sources"), theme.t("bible_translation_note"))
        }
    }
}
