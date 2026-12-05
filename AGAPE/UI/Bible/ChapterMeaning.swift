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

    /**
     * Loads what `model.tradition` reads of the chapter (ChapterInfo.kt, Android #264): the commentary with the
     * sentences that Church does not receive left out, only the Fathers and notes that Church receives, and, apart,
     * what the other Churches read. A switch of Church never shows the previous Church's reading: the caller starts
     * from nil on every new key.
     */
    @MainActor
    static func load(_ model: AppModel, book: String, chapter: Int, lang: AppLanguage) async -> ChapterMeaning {
        let bible = model.bible
        let trad = model.tradition
        let filters = model.content.traditionFilters
        let key = "\(book).\(chapter)"
        let raw = model.content.commentary(book, chapter)
        let mine = model.content.commentary(book, chapter, trad)
        let all = await bible.chapterQuotes(book, chapter)
        var seen = Set<String>()
        let quotes = all.filter { TraditionView.sees(filters, $0, trad) }.filter { seen.insert($0.father).inserted }
        let allNotes = await bible.fatherNotes(book, chapter, lang)
        let notes = allNotes.filter { TraditionView.seesNote(filters, key, $0, trad) }
        var refs: [RefPreview] = []
        for r in await bible.chapterCrossRefs(book, chapter, limit: 10) {
            let p = Passage(r.book, r.chapter, r.verse, endVerse: r.verseEnd)
            let text = await bible.passageText(p, lang)
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { refs.append(RefPreview(passage: p, text: text)) }
        }
        let shown = Array(quotes.prefix(6))
        return ChapterMeaning(commentary: mine, book: model.content.book(book), notes: notes, quotes: shown, refs: refs,
                              others: TraditionView.others(filters, key, raw, all, trad, allNotes),
                              thin: TraditionView.thin(raw, mine, all, shown, notes: notes.count))
    }
}

/**
 * "Meaning & Church Fathers" (ChapterMeaningSection in ChapterInfo.kt): the explanation of a chapter right under its
 * last verse, in three folding parts. The short meaning is open; the full commentary with the Fathers, and the
 * liturgy, patterns and cross-references, open with a tap. A part with nothing in it for this chapter is left out.
 */
struct ChapterMeaningSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let book: String
    let chapter: Int
    let meaning: ChapterMeaning?
    let openReference: (String, Int, Int) -> Void

    @State private var shortOpen = true
    @State private var fullOpen = false
    @State private var moreOpen = false
    @State private var othersOpen = false

    private var lang: AppLanguage { theme.language }

    var body: some View {
        let c = theme.colors
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 2) {
                CrossDivider()
                Text(theme.t("meaning_title")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                    .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader).padding(.top, 12)
                Text(theme.t("meaning_subtitle")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 28).padding(.bottom, 4)

            if let meaning { parts(meaning) }
        }
        .onChange(of: "\(book).\(chapter)") { _, _ in
            shortOpen = true; fullOpen = false; moreOpen = false; othersOpen = false
        }
    }

    @ViewBuilder private func parts(_ meaning: ChapterMeaning) -> some View {
        let com = meaning.commentary
        let shortSummary = com?.shortSummary?[lang] ?? ""
        CollapsibleCard(title: theme.t("meaning_short"), summary: shortSummary.isEmpty ? com?.title[lang] : shortSummary, open: $shortOpen) {
            VStack(alignment: .leading, spacing: 12) { shortMeaning(com) }.padding(.horizontal, 18)
        }

        let fathersText = com?.fathers?[lang] ?? ""
        let hasCommentary = !(com?.longSummary?[lang] ?? "").isEmpty || !(com?.meaning?[lang] ?? "").isEmpty
        if hasCommentary || !fathersText.isEmpty || !meaning.notes.isEmpty || !meaning.quotes.isEmpty || meaning.thin {
            let names = uniqueNames(meaning.notes.map(\.father) + meaning.quotes.map(\.father)).prefix(4)
            let summary = names.isEmpty ? com?.meaning?[lang] : names.joined(separator: " · ")
            CollapsibleCard(title: theme.t("meaning_full"), summary: summary, open: $fullOpen) {
                VStack(alignment: .leading, spacing: 12) {
                    fullMeaning(com, meaning)
                    // Nothing from the Fathers for this Church here yet: a plain line, never a stand-in text.
                    if meaning.thin {
                        Text(theme.t("meaning_no_fathers_yet")).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
                    }
                }.padding(.horizontal, 18)
            }
        }

        if !meaning.others.isEmpty {
            let names = Set(meaning.others.flatMap(\.traditions)).sorted { Tradition.allCases.firstIndex(of: $0)! < Tradition.allCases.firstIndex(of: $1)! }
                .map { theme.t($0.nameKey) }
            CollapsibleCard(title: theme.t("meaning_other_churches"), summary: names.joined(separator: " · "), open: $othersOpen,
                            actionHint: theme.t(othersOpen ? "meaning_other_churches_hide" : "meaning_other_churches_show")) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(meaning.others.enumerated()), id: \.offset) { _, view in otherChurch(view) }
                }.padding(.horizontal, 18)
            }
        }

        let liturgy = com?.liturgy?[model.tradition]?[lang] ?? ""
        let patterns = com?.patterns?[lang] ?? ""
        let intro = meaning.book?.intro?[lang] ?? ""
        if !liturgy.isEmpty || !patterns.isEmpty || !meaning.refs.isEmpty || !intro.isEmpty {
            let labels = [
                liturgy.isEmpty ? nil : theme.t("info_liturgy"),
                patterns.isEmpty ? nil : theme.t("info_patterns"),
                meaning.refs.isEmpty ? nil : theme.t("info_tab_refs"),
            ].compactMap { $0 }
            CollapsibleCard(title: theme.t("meaning_more"), summary: labels.isEmpty ? nil : labels.joined(separator: " · "), open: $moreOpen) {
                VStack(alignment: .leading, spacing: 12) {
                    if !liturgy.isEmpty { section(theme.t("info_liturgy")) { blocks(liturgy) } }
                    if !patterns.isEmpty { section(theme.t("info_patterns")) { blocks(patterns, .patterns) } }
                    if !meaning.refs.isEmpty { section(theme.t("info_tab_refs")) { references(meaning.refs) } }
                    if let b = meaning.book, !intro.isEmpty {
                        section(theme.t("info_about_book", b.name[lang])) { blocks(intro) }
                    }
                }
                .padding(.horizontal, 18)
            }
        }
    }

    // MARK: Parts

    @ViewBuilder private func shortMeaning(_ commentary: ChapterCommentary?) -> some View {
        let c = theme.colors
        if let commentary {
            Text(commentary.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.primary)
            // The optional short summary leads; the summary follows, then the chapter's themes.
            if let short = commentary.shortSummary?[lang], !short.isEmpty {
                Text(short).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            blocks(commentary.summary[lang])
            let themes = commentary.themes?[lang] ?? []
            if !themes.isEmpty {
                Text(themes.joined(separator: " · ")).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
            }
        } else {
            Text(theme.t("info_none")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
        }
    }

    @ViewBuilder private func fullMeaning(_ commentary: ChapterCommentary?, _ meaning: ChapterMeaning) -> some View {
        let c = theme.colors
        if let long = commentary?.longSummary?[lang], !long.isEmpty { section(theme.t("info_long_summary")) { blocks(long) } }
        if let text = commentary?.meaning?[lang], !text.isEmpty { section(theme.t("info_meaning")) { blocks(text) } }
        if let reading = commentary?.fathers?[lang], !reading.isEmpty {
            section(theme.t("info_fathers_reading")) { blocks(reading) }.padding(.top, 4)
        }
        ForEach(meaning.notes, id: \.self) { n in
            VStack(alignment: .leading, spacing: 4) {
                Text("\(n.father) · \(n.work)").textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                blocks(n.note)
            }
        }
        if !meaning.quotes.isEmpty {
            section(theme.t("chapter_fathers")) {
                if lang == .dutch {
                    Text(theme.t("info_quotes_english")).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                }
                ForEach(meaning.quotes, id: \.self) { q in quote(q) }
            }
            .padding(.top, 4)
        }
    }

    /**
     * What one or two other Churches read here, under their names: content both of them see is shown once under a
     * combined header ("Eastern Orthodox · Catholic"). Their own sentences, Fathers' notes, liturgy and quotes.
     */
    @ViewBuilder private func otherChurch(_ view: OtherView) -> some View {
        let c = theme.colors
        let names = view.traditions.map { theme.t($0.nameKey) }
        let full = view.traditions.map { theme.t(Self.churchFullKey($0)) }.joined(separator: theme.t("meaning_and"))
        let plural = view.traditions.count > 1 || view.traditions[0] == .orientalOrthodox
        VStack(alignment: .leading, spacing: 8) {
            Text(names.joined(separator: " · ")).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                .accessibilityAddTraits(.isHeader)
            Text(theme.t(plural ? "meaning_other_churches_label" : "meaning_other_church_label", full))
                .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
            // A sentence that exists in one language only is shown only in that language.
            ForEach(Array(view.sentences.map { lang == .dutch ? $0.nl : $0.en }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.enumerated()), id: \.offset) { _, s in
                blocks(s)
            }
            ForEach(view.notes, id: \.self) { n in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(n.father) · \(n.work)").textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                    blocks(n.note)
                }
            }
            let liturgy = view.liturgy[lang]
            if !liturgy.trimmingCharacters(in: .whitespaces).isEmpty { section(theme.t("info_liturgy")) { blocks(liturgy) } }
            ForEach(view.quotes, id: \.self) { q in quote(q) }
        }
    }

    /** The full name of a Church, for running text ("the Catholic Church"). */
    private static func churchFullKey(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: "church_full_eo"
        case .orientalOrthodox: "church_full_oo"
        case .catholic: "church_full_ca"
        }
    }

    private func quote(_ q: FatherQuote) -> some View {
        let c = theme.colors
        return Button { openReference(q.book, q.chapter, q.verse) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(q.father) · \(model.content.passageLabel(Passage(q.book, q.chapter, q.verse), lang))")
                    .textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                fatherStatus(q)
                Text(q.text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).lineLimit(8)
                if !q.source.isEmpty {
                    Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    private func references(_ refs: [RefPreview]) -> some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(refs, id: \.self) { r in
                Button { openReference(r.passage.book, r.passage.chapter, r.passage.startVerse ?? 0) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.content.passageLabel(r.passage, lang)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        Text(r.text).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(c.surfaceSunken.opacity(0.5), in: theme.cardShape)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    // MARK: Building blocks

    private func uniqueNames(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
    }

    /** The tradition of a writer received by one Church, and a short status line where there is one (FatherStatus.kt). */
    @ViewBuilder private func fatherStatus(_ q: FatherQuote) -> some View {
        let church = Tradition(rawValue: q.tradition).map { theme.t($0.nameKey) }
        let status = q.status(lang)
        let catena = q.viaCatena ? theme.t("father_via_catena") : nil
        let line = [church, status.isEmpty ? nil : status, catena].compactMap { $0 }.joined(separator: " · ")
        if !line.isEmpty {
            Text(line).textRole(theme.type.labelSmall).foregroundStyle(theme.colors.accentText).fixedSize(horizontal: false, vertical: true)
        }
    }

    /**
     * A long commentary text as readable blocks: paragraphs with room between them, and the section labels of the
     * patterns as small headings, or bold inline for lists of short items (Body in ChapterInfo.kt).
     */
    private func blocks(_ text: String, _ kind: TextBlocks.Kind = .prose) -> some View {
        let parts = TextBlocks.split(text, kind)
        let listLike = parts.count > 3 && parts.filter { $0.text.count < 260 }.count * 10 >= parts.count * 7
        return VStack(alignment: .leading, spacing: listLike ? 8 : 14) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, block in
                if let label = block.label {
                    if listLike {
                        Text("\(Text(label + ": ").fontWeight(.semibold))\(block.text)")
                            .textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(label).textRole(theme.type.titleSmall).fontWeight(.semibold).foregroundStyle(theme.colors.ink)
                            paragraph(block.text)
                        }
                    }
                } else {
                    paragraph(block.text)
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker(title)
            content()
        }
    }
}
