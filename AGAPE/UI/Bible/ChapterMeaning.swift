import SwiftUI

/** A cross-reference with the start of its text. */
struct RefPreview: Hashable {
    let passage: Passage
    let text: String
}

/** Everything the bottom of a chapter shows besides the text, loaded once per chapter off the main thread. */
struct ChapterMeaning {
    let commentary: ChapterCommentary?
    let book: Book?
    let notes: [FatherNote]
    let quotes: [FatherQuote]
    let refs: [RefPreview]
    /** How the other two Churches read this chapter, beyond this reader's view; empty when nothing differs. */
    var others: [OtherView] = []
    /** This Church's view came out without any Fathers' content where the shared commentary had some. */
    var thin = false

    @MainActor
    static func load(_ model: AppModel, book: String, chapter: Int, lang: AppLanguage, tradition: Tradition) async -> ChapterMeaning {
        let bible = model.bible
        let filters = model.content.traditionFilters
        let ref = "\(book).\(chapter)"
        let raw = model.content.commentary(book, chapter)
        let mine = model.content.commentary(book, chapter, tradition)
        let allNotes = await bible.fatherNotes(book, chapter, lang)
        let notes = allNotes.filter { TraditionView.seesNote(filters, ref, $0, tradition) }
        let all = await bible.chapterQuotes(book, chapter)
        var seen = Set<String>()
        let quotes = Array(all.filter { TraditionView.sees(filters, $0, tradition) }.filter { seen.insert($0.father).inserted }.prefix(6))
        var refs: [RefPreview] = []
        for r in await bible.chapterCrossRefs(book, chapter, lang) {
            let p = Passage(r.book, r.chapter, r.verse, endVerse: r.verseEnd)
            let text = await bible.passageText(p, lang)
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { refs.append(RefPreview(passage: p, text: text)) }
        }
        return ChapterMeaning(commentary: mine, book: model.content.book(book), notes: notes, quotes: quotes, refs: refs,
                              others: TraditionView.others(filters, ref, raw: raw, quotes: all, tradition, notes: allNotes),
                              thin: TraditionView.thin(raw: raw, mine: mine, allQuotes: all, myQuotes: quotes, notes: notes.count))
    }
}

/** The three parts of a chapter's meaning, chosen at the top of its page. */
enum MeaningPart: Int, Codable, CaseIterable {
    case short, full, more

    var tabKey: String {
        switch self {
        case .short: "meaning_tab_short"
        case .full: "meaning_tab_full"
        case .more: "meaning_tab_more"
        }
    }

    var titleKey: String {
        switch self {
        case .short: "meaning_short"
        case .full: "meaning_full"
        case .more: "meaning_more"
        }
    }
}

/**
 * "Meaning & Church Fathers" on its own page (ChapterMeaningScreen in ChapterInfo.kt): the chapter's name, then a choice
 * between the short meaning, the Fathers, and the liturgy, patterns and cross-references. Only the reader's own
 * tradition's liturgy is shown; a part with nothing for this chapter says so. A cross-reference opens on top, so going
 * back comes out here again.
 */
struct ChapterMeaningView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let book: String
    let chapter: Int

    @State private var part: MeaningPart
    @State private var meaning: ChapterMeaning?
    @State private var longOpen = false
    @State private var othersOpen = false

    init(book: String, chapter: Int, start: MeaningPart = .short) {
        self.book = book
        self.chapter = chapter
        _part = State(initialValue: start)
    }

    private var lang: AppLanguage { theme.language }

    var body: some View {
        let c = theme.colors
        ScrollViewReader { proxy in
            ChurchPage(title: theme.t("meaning_title")) {
                VStack(spacing: 0) {
                    Text("\(model.content.bookName(book, lang)) \(chapter)").textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                        .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                    CrossDivider().padding(.vertical, 8)
                    Picker(theme.t("meaning_parts"), selection: $part) {
                        ForEach(MeaningPart.allCases, id: \.self) { Text(theme.t($0.tabKey)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(theme.t("meaning_parts"))
                }
                .frame(maxWidth: .infinity)
                .id("top")

                VStack(alignment: .leading, spacing: 12) {
                    Text(theme.t(part.titleKey)).textRole(theme.type.titleMedium).foregroundStyle(c.accentText)
                        .accessibilityAddTraits(.isHeader)
                    if let meaning { shown(meaning) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Below the parts, never inside one: how the other Churches read this chapter, folded shut and under
                // their own names, so the three parts above stay the reader's own Church only.
                if let meaning, !meaning.others.isEmpty { otherChurches(meaning.others) }
            }
            // A new part starts at its top; coming back to this page from a cross-reference keeps the place.
            .onChange(of: part) { _, _ in proxy.scrollTo("top", anchor: .top) }
            // The colour of the chapter it belongs to.
            .background(c.background.ignoresSafeArea())
        }
        .task(id: "\(book).\(chapter).\(lang.tag).\(model.tradition.rawValue)") {
            // Start empty on every new key, so a switch of Church never shows the previous Church's reading meanwhile.
            meaning = nil
            let loaded = await ChapterMeaning.load(model, book: book, chapter: chapter, lang: lang, tradition: model.tradition)
            if !Task.isCancelled { meaning = loaded }
        }
    }

    @ViewBuilder private func shown(_ meaning: ChapterMeaning) -> some View {
        switch part {
        case .short: shortMeaning(meaning.commentary)
        case .full: fathers(meaning)
        case .more: more(meaning)
        }
    }

    /** The page of a chapter or verse opens on top of this one. */
    private func go(_ book: String, _ chapter: Int, _ verse: Int) {
        nav.open(.reader(book: book, chapter: chapter, verse: verse))
    }

    // MARK: The explanation

    @ViewBuilder private func shortMeaning(_ commentary: ChapterCommentary?) -> some View {
        let c = theme.colors
        if let commentary {
            Text(commentary.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.primary)
            // The short summary leads, the summary follows, and the long retelling waits behind "Read more".
            if let short = commentary.shortSummary?[lang], !short.isEmpty {
                Text(short).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            blocks(commentary.summary[lang])
            if let long = commentary.longSummary?[lang], !long.isEmpty {
                if longOpen { section(theme.t("info_long_summary")) { blocks(long) }.padding(.top, 8) }
                Button { withAnimation(.snappy) { longOpen.toggle() } } label: {
                    Text(theme.t(longOpen ? "info_read_less" : "info_read_more")).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let text = commentary.meaning?[lang], !text.isEmpty {
                section(theme.t("info_meaning")) { blocks(text) }.padding(.top, 8)
            }
            let themes = commentary.themes?[lang] ?? []
            if !themes.isEmpty {
                Text(themes.joined(separator: " · ")).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            empty("info_none")
        }
    }

    // MARK: The Fathers

    @ViewBuilder private func fathers(_ meaning: ChapterMeaning) -> some View {
        let reading = meaning.commentary?.fathers?[lang] ?? ""
        if !reading.isEmpty { section(theme.t("info_fathers_reading")) { blocks(reading) }.padding(.top, 8) }
        ForEach(meaning.notes, id: \.self) { fatherNote($0) }
        if !meaning.quotes.isEmpty {
            section(theme.t("chapter_fathers")) {
                if lang == .dutch {
                    Text(theme.t("info_quotes_english")).textRole(theme.type.labelSmall).foregroundStyle(theme.colors.inkFaint)
                }
                ForEach(meaning.quotes, id: \.self) { quote($0, lines: 8) }
            }
            .padding(.top, 8)
        }
        // Nothing from the Fathers of this Church here (where another Church has some): say exactly that.
        if meaning.thin {
            empty("meaning_no_fathers_yet")
        } else if reading.isEmpty && meaning.notes.isEmpty && meaning.quotes.isEmpty {
            empty("meaning_empty")
        }
    }

    private func fatherNote(_ n: FatherNote) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(n.father) · \(n.work)").textRole(theme.type.titleSmall).foregroundStyle(theme.colors.primary)
                .fixedSize(horizontal: false, vertical: true)
            blocks(n.note)
        }
    }

    private func quote(_ q: FatherQuote, lines: Int) -> some View {
        let c = theme.colors
        let at = q.place(lang)
        let label = model.content.passageLabel(Passage(at.book, at.chapter, at.verse), lang)
        return Button { go(at.book, at.chapter, at.verse) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(q.father) · \(label)").textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                FatherStatus(quote: q)
                Text(q.text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).lineLimit(lines)
                if !q.source.isEmpty {
                    Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Liturgy, patterns and cross-references

    @ViewBuilder private func more(_ meaning: ChapterMeaning) -> some View {
        let liturgy = meaning.commentary?.liturgy?[model.tradition]?[lang] ?? ""
        let patterns = meaning.commentary?.patterns?[lang] ?? ""
        let intro = meaning.book?.intro?[lang] ?? ""
        if liturgy.isEmpty && patterns.isEmpty && meaning.refs.isEmpty && intro.isEmpty { empty("meaning_empty") }
        if !liturgy.isEmpty { section(theme.t("info_liturgy")) { blocks(liturgy) } }
        if !patterns.isEmpty { section(theme.t("info_patterns")) { blocks(patterns, .patterns) } }
        if !meaning.refs.isEmpty { section(theme.t("info_tab_refs")) { references(meaning.refs) } }
        if let b = meaning.book, !intro.isEmpty {
            section(theme.t("info_about_book", b.name[lang])) { blocks(intro) }
        }
    }

    private func references(_ refs: [RefPreview]) -> some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(refs, id: \.self) { r in
                Button { go(r.passage.book, r.passage.chapter, r.passage.startVerse ?? 0) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.content.passageLabel(r.passage, lang)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        Text(r.text).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).lineLimit(3)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(c.surfaceSunken.opacity(0.5), in: theme.cardShape)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    // MARK: The other Churches

    @ViewBuilder private func otherChurches(_ others: [OtherView]) -> some View {
        let names = Set(others.flatMap(\.traditions)).sorted { $0.ordinal < $1.ordinal }.map { theme.t($0.nameKey) }
        CrossDivider().frame(maxWidth: .infinity).padding(.top, 8)
        CollapsibleCard(title: theme.t("meaning_other_churches"), summary: names.joined(separator: " · "), open: $othersOpen,
                        hint: sentenceCase(theme.t(othersOpen ? "meaning_other_churches_hide" : "meaning_other_churches_show"))) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(others, id: \.self) { otherChurch($0) }
            }
            .padding(.horizontal, 18)
        }
    }

    /**
     * What one or two other Churches read here, under their names: content both of them see is shown once under a
     * combined header ("Eastern Orthodox · Catholic"). Their own sentences, Fathers' notes, liturgy and quotes.
     */
    @ViewBuilder private func otherChurch(_ view: OtherView) -> some View {
        let c = theme.colors
        let names = view.traditions.map { theme.t($0.nameKey) }
        let full = view.traditions.map { theme.t(Self.churchFullName($0)) }.joined(separator: theme.t("meaning_and"))
        let plural = view.traditions.count > 1 || view.traditions.first == .orientalOrthodox
        VStack(alignment: .leading, spacing: 8) {
            Text(names.joined(separator: " · ")).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                .accessibilityAddTraits(.isHeader)
            Text(theme.t(plural ? "meaning_other_churches_label" : "meaning_other_church_label", full))
                .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
            // A sentence that exists in one language only is shown only in that language.
            let sentences = view.sentences.map { lang == .dutch ? $0.nl : $0.en }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            ForEach(Array(sentences.enumerated()), id: \.offset) { _, s in blocks(s) }
            ForEach(view.notes, id: \.self) { fatherNote($0) }
            let liturgy = view.liturgy[lang]
            if !liturgy.isEmpty { section(theme.t("info_liturgy")) { blocks(liturgy) } }
            ForEach(view.quotes, id: \.self) { quote($0, lines: 6) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /** The full name of a Church, for running text ("the Catholic Church"). */
    private static func churchFullName(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: "church_full_eo"
        case .orientalOrthodox: "church_full_oo"
        case .catholic: "church_full_ca"
        }
    }

    // MARK: Building blocks

    /** Android's click labels are lower case to follow "Double-tap to"; a VoiceOver hint is read on its own. */
    private func sentenceCase(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    private func empty(_ key: String) -> some View {
        Text(theme.t(key)).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted).fixedSize(horizontal: false, vertical: true)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Kicker(title).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
    }

    /**
     * A long commentary text as readable blocks: paragraphs with room between them, and the section labels of the
     * patterns as small headings, or bold inline for lists of short items (Body in ChapterInfo.kt).
     */
    private func blocks(_ text: String, _ kind: TextBlocks.Kind = .prose) -> some View {
        let parts = TextBlocks.split(text, kind)
        let listLike = parts.count > 3 && parts.filter { $0.text.count < 260 }.count * 10 >= parts.count * 7
        return VStack(alignment: .leading, spacing: listLike ? 8 : 12) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, block in
                if let label = block.label {
                    if listLike {
                        Text("\(Text(label + ": ").fontWeight(.semibold))\(block.text)")
                            .textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(label).textRole(theme.type.titleSmall).fontWeight(.semibold).foregroundStyle(theme.colors.ink)
                            paragraph(sentenceCase(block.text))
                        }
                    }
                } else {
                    paragraph(block.text)
                }
            }
        }
    }
}
