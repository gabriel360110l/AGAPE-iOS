import SwiftUI

/**
 * The Bible tab: the books of the chosen Church's canon, Old and New Testament, each folding open to its chapters.
 * The Church section (councils, Fathers, patriarchs and popes) follows with its screens.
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
        let books = model.content.canon(model.tradition, model.language).filter { $0.testament == testament }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(theme.t(model.tradition.nameKey))
                    Text(theme.t("tab_bible")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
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
                    AgapeCard(action: { nav.open(.plans) }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.t("plans_title")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                Text(theme.t("bible_plans_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(c.inkMuted)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)

                    Picker("", selection: $testament.animation(.snappy)) {
                        Text(theme.t("bible_ot")).tag(Testament.OT)
                        Text(theme.t("bible_nt")).tag(Testament.NT)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16).padding(.vertical, 8)

                    ForEach(books) { book in
                        BookRow(book: book, expanded: expanded == book.id) {
                            withAnimation(.snappy) { expanded = expanded == book.id ? nil : book.id }
                        } onChapter: { chapter in
                            nav.open(.reader(book: book.id, chapter: chapter))
                        }
                    }

                    Text(theme.t("bible_translation_note"))
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).padding(20)
                case .church:
                    AgapeCard {
                        Kicker(theme.t("bible_church"))
                        Text(comingSoon).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.top, 6)
                    }
                    .padding(16)
                }
            }
            .padding(.bottom, 24)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var comingSoon: String {
        theme.language == .dutch
            ? "Concilies, kerkvaders en patriarchen en pausen komen hier, zoals in de Android-app."
            : "Councils, Church Fathers and patriarchs and popes come here, as in the Android app."
    }
}

private struct BookRow: View {
    @Environment(\.agape) private var theme
    let book: Book
    let expanded: Bool
    let onToggle: () -> Void
    let onChapter: (Int) -> Void

    var body: some View {
        let c = theme.colors
        let chapters = book.chapterCount(theme.language)
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.name[theme.language]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        if book.deuterocanonical {
                            Text(theme.t("bible_deutero")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        }
                    }
                    Spacer()
                    Text("\(chapters)").textRole(theme.type.labelMedium).foregroundStyle(c.inkFaint)
                    Image(systemName: "chevron.down").foregroundStyle(c.inkFaint).rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .padding(.horizontal, 20).padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    if let intro = book.intro?[theme.language], !intro.isEmpty {
                        Text(intro).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(4).padding(.horizontal, 4)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48, maximum: 56), spacing: 8)], spacing: 8) {
                        ForEach(1...max(chapters, 1), id: \.self) { ch in
                            Button { onChapter(ch) } label: {
                                Text("\(ch)").textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                                    .frame(width: 48, height: 48)
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .agapeGlass(.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous), interactive: true)
                            .accessibilityLabel("\(theme.t("bible_chapter")) \(ch)")
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
                .transition(.opacity)
            }
            Hairline().padding(.horizontal, 20)
        }
    }
}
