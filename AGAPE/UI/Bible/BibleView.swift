import SwiftUI

/**
 * The Bible tab: the books of the chosen Church's canon, Old and New Testament, each folding open to its chapters.
 * Church: the councils, the Fathers, the heads of the churches and articles on the tradition and its history.
 */
struct BibleView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    private enum Section: Hashable { case books, church }

    @State private var section: Section = .books
    @State private var testament: Testament = .OT
    @State private var expanded: String?

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let canon = model.content.canon(model.tradition, model.language)
        let books = canon.filter { $0.testament == testament }
        let read = model.progress.readByBook
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(theme.t(model.tradition.nameKey))
                    Text(theme.t("tab_bible")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                    Text(summary(canon, read)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)

                Picker("", selection: $section) {
                    Text(theme.t("bible_books")).tag(Section.books)
                    Text(theme.t("bible_church")).tag(Section.church)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16).padding(.bottom, 8)

                switch section {
                case .books:
                    ContinueCard(canon: canon, read: read)
                        .padding(.horizontal, 16).padding(.vertical, 6)

                    JourneyBibleCard()
                        .padding(.horizontal, 16).padding(.vertical, 6)

                    AgapeCard(action: { nav.open(.plans) }, tonal: true) {
                        HStack(spacing: 14) {
                            Image(systemName: "list.bullet.rectangle.portrait")
                                .font(.system(size: 20)).foregroundStyle(c.accent).frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.t("plans_title")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                Text(theme.t("bible_plans_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 6)

                    Picker("", selection: $testament.animation(.snappy)) {
                        Text(theme.t("bible_ot")).tag(Testament.OT)
                        Text(theme.t("bible_nt")).tag(Testament.NT)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)

                    ForEach(BookGroup.groups(books), id: \.title.en) { group in
                        Kicker(group.title[lang]).padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 8)
                        AgapeCard(padding: 0) {
                            ForEach(Array(group.books.enumerated()), id: \.element.id) { index, book in
                                BookRow(book: book, read: read[book.id] ?? [], expanded: expanded == book.id) {
                                    withAnimation(.snappy) { expanded = expanded == book.id ? nil : book.id }
                                } onChapter: { chapter in
                                    nav.open(.reader(book: book.id, chapter: chapter))
                                }
                                if index < group.books.count - 1 { Hairline().padding(.leading, 66) }
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    Text(theme.t("bible_translation_note"))
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).padding(20)
                case .church:
                    ChurchSectionView()
                }
            }
            .padding(.bottom, 24)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func summary(_ canon: [Book], _ read: [String: Set<Int>]) -> String {
        let lang = theme.language
        let total = canon.reduce(0) { $0 + $1.chapterCount(lang) }
        let done = canon.reduce(0) { $0 + (read[$1.id]?.count ?? 0) }
        return lang == .dutch ? "\(canon.count) boeken · \(done) van \(total) hoofdstukken gelezen"
            : "\(canon.count) books · \(done) of \(total) chapters read"
    }
}

/** The books of one testament in their traditional groups: Law, History, Wisdom, Prophets; Gospels, Acts, Letters, Revelation. */
private struct BookGroup {
    let title: L10n
    let books: [Book]

    private static let order: [(L10n, Set<String>)] = [
        (L10n(en: "The Law", nl: "De Wet"), ["GEN", "EXO", "LEV", "NUM", "DEU"]),
        (L10n(en: "History", nl: "Geschiedenis"), ["JOS", "JDG", "RUT", "1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "1ES", "EZR", "NEH",
                                                   "TOB", "JDT", "EST", "ESG", "1MA", "2MA", "3MA", "4MA"]),
        (L10n(en: "Wisdom and Psalms", nl: "Wijsheid en Psalmen"), ["PSA", "PS2", "MAN", "JOB", "PRO", "ECC", "SNG", "WIS", "SIR"]),
        (L10n(en: "The Prophets", nl: "De Profeten"), ["ISA", "JER", "LAM", "BAR", "EZK", "DAN", "S3Y", "SUS", "BEL", "HOS", "JOL", "AMO",
                                                       "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL"]),
        (L10n(en: "The Gospels", nl: "De Evangeliën"), ["MAT", "MRK", "LUK", "JHN"]),
        (L10n(en: "Acts", nl: "Handelingen"), ["ACT"]),
        (L10n(en: "The Letters of Paul", nl: "De brieven van Paulus"), ["ROM", "1CO", "2CO", "GAL", "EPH", "PHP", "COL", "1TH", "2TH",
                                                                        "1TI", "2TI", "TIT", "PHM", "HEB"]),
        (L10n(en: "The Catholic Letters", nl: "De algemene brieven"), ["JAS", "1PE", "2PE", "1JN", "2JN", "3JN", "JUD"]),
        (L10n(en: "Revelation", nl: "Openbaring"), ["REV"]),
    ]

    /** Groups in canon order; a book no group knows still shows, under "Other books". */
    static func groups(_ books: [Book]) -> [BookGroup] {
        var out = order.map { title, ids in BookGroup(title: title, books: books.filter { ids.contains($0.id) }) }
        let known = order.reduce(into: Set<String>()) { $0.formUnion($1.1) }
        out.append(BookGroup(title: L10n(en: "Other books", nl: "Overige boeken"), books: books.filter { !known.contains($0.id) }))
        return out.filter { !$0.books.isEmpty }
    }
}

/** Where you left off, as a deep card in the primary colour; the Gospel of John for a first read. */
private struct ContinueCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let canon: [Book]
    let read: [String: Set<Int>]

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let pos = model.settings.lastPosition
        let bookId = pos?.book ?? "JHN"
        let chapter = pos?.chapter ?? 1
        let chapters = max(model.content.book(bookId)?.chapterCount(lang) ?? 1, 1)
        let done = read[bookId]?.count ?? 0
        Button {
            nav.open(.reader(book: bookId, chapter: chapter, verse: pos?.verse ?? 0))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Kicker(pos == nil ? (lang == .dutch ? "Begin hier" : "Start here") : theme.t("home_continue"), color: c.accent)
                    Spacer()
                    CrossMark(tradition: model.tradition, size: 22, color: c.accent.opacity(0.9))
                }
                Text("\(model.content.bookName(bookId, lang)) \(chapter)")
                    .textRole(theme.type.headlineMedium).foregroundStyle(c.onPrimary).padding(.top, 6)
                Text(pos == nil ? (lang == .dutch ? "Het Evangelie van Johannes: \"In het begin was het Woord.\"" : "The Gospel of John: \"In the beginning was the Word.\"")
                     : theme.t("home_continue_hint"))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.onPrimary.opacity(0.78)).padding(.top, 2)
                HStack(spacing: 10) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(c.onPrimary.opacity(0.18))
                            Capsule().fill(c.accent).frame(width: g.size.width * min(Double(done) / Double(chapters), 1))
                        }
                    }
                    .frame(height: 4)
                    Text("\(done)/\(chapters)").textRole(theme.type.labelSmall).foregroundStyle(c.onPrimary.opacity(0.78)).monospacedDigit()
                }
                .padding(.top, 14)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [c.primary, c.primary.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: theme.cardShape)
            .overlay(theme.cardShape.strokeBorder(c.accent.opacity(theme.goldEdge), lineWidth: 0.75))
            .shadow(color: c.primary.opacity(0.25), radius: 14, y: 6)
        }
        .buttonStyle(PressableStyle())
    }
}

private struct BookRow: View {
    @Environment(\.agape) private var theme
    let book: Book
    let read: Set<Int>
    let expanded: Bool
    let onToggle: () -> Void
    let onChapter: (Int) -> Void

    var body: some View {
        let c = theme.colors
        let chapters = book.chapterCount(theme.language)
        let fraction = chapters > 0 ? Double(read.count) / Double(chapters) : 0
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 14) {
                    BookProgress(fraction: fraction, done: chapters > 0 && read.count >= chapters)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.name[theme.language]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        Text(subtitle(chapters)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(c.inkFaint)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    if let intro = book.intro?[theme.language], !intro.isEmpty {
                        Text(intro).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 46, maximum: 56), spacing: 8)], spacing: 8) {
                        ForEach(1...max(chapters, 1), id: \.self) { ch in
                            let isRead = read.contains(ch)
                            Button { onChapter(ch) } label: {
                                Text("\(ch)").textRole(theme.type.labelLarge)
                                    .foregroundStyle(isRead ? c.onPrimary : c.ink)
                                    .frame(maxWidth: .infinity).frame(height: 46)
                                    .background(isRead ? c.primary : c.surfaceSunken.opacity(0.6),
                                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("\(theme.t("bible_chapter")) \(ch)")
                            .accessibilityAddTraits(isRead ? .isSelected : [])
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 14)
                .transition(.opacity)
            }
        }
    }

    private func subtitle(_ chapters: Int) -> String {
        let dutch = theme.language == .dutch
        var parts = [dutch ? "\(chapters) hoofdstukken" : "\(chapters) chapters"]
        if !read.isEmpty { parts.append(dutch ? "\(read.count) gelezen" : "\(read.count) read") }
        if book.deuterocanonical { parts.append(theme.t("bible_deutero")) }
        return parts.joined(separator: " · ")
    }
}

/** A small ring that fills as the chapters of a book are read; a check when the book is done. */
private struct BookProgress: View {
    @Environment(\.agape) private var theme
    let fraction: Double
    let done: Bool

    var body: some View {
        let c = theme.colors
        ZStack {
            Circle().stroke(c.line, lineWidth: 3)
            Circle().trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(c.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if done {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(c.accent)
            } else {
                Image(systemName: "book.closed").font(.system(size: 13)).foregroundStyle(c.inkFaint)
            }
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }
}
