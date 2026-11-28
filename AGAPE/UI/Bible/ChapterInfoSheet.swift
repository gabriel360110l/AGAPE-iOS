import SwiftUI

/**
 * Everything about a chapter that is not the text itself, opened from the reader's Info button so the Bible text
 * stays clean: the explanation, the Fathers and where else to read (ChapterInfo.kt). It opens at full height, as on
 * Android.
 */
struct ChapterInfoSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    let book: String
    let chapter: Int
    let openReference: (String, Int, Int) -> Void

    private enum InfoTab: CaseIterable { case explanation, fathers, references
        var key: String {
            switch self {
            case .explanation: "info_tab_explanation"
            case .fathers: "info_tab_fathers"
            case .references: "info_tab_refs"
            }
        }
    }

    private struct RefPreview: Hashable {
        let passage: Passage
        let text: String
    }

    @State private var tab: InfoTab = .explanation
    @State private var quotes: [FatherQuote] = []
    @State private var notes: [FatherNote] = []
    @State private var refs: [RefPreview] = []
    @State private var loaded = false
    @State private var longOpen = false

    private var lang: AppLanguage { theme.language }
    private var commentary: ChapterCommentary? { model.content.commentary(book, chapter) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 4) {
                    Kicker(theme.t("chapter_explanation"))
                    Text("\(model.content.bookName(book, lang)) \(chapter)").textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                    Ornament().padding(.vertical, 6)
                    Picker("", selection: $tab) {
                        ForEach(InfoTab.allCases, id: \.self) { Text(theme.t($0.key)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .frame(maxWidth: .infinity)

                switch tab {
                case .explanation: explanation
                case .fathers: fathers
                case .references: references
                }
            }
            .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 28)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
        .task(id: "\(book).\(chapter).\(lang.tag)") { await load() }
    }

    private func load() async {
        let bible = model.bible
        quotes = await bible.chapterQuotes(book, chapter)
        notes = await bible.fatherNotes(book, chapter, lang)
        var previews: [RefPreview] = []
        for r in await bible.chapterCrossRefs(book, chapter, limit: 10) {
            let p = Passage(r.book, r.chapter, r.verse, endVerse: r.verseEnd)
            let text = await bible.passageText(p, lang)
            if !text.isEmpty { previews.append(RefPreview(passage: p, text: text)) }
        }
        refs = previews
        loaded = true
    }

    private func go(_ b: String, _ ch: Int, _ v: Int) {
        dismiss()
        openReference(b, ch, v)
    }

    // MARK: Tabs

    @ViewBuilder private var explanation: some View {
        let c = theme.colors
        if let commentary {
            Text(commentary.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.primary)
            // The optional fields (short and long summary, patterns, liturgy) stay hidden when a chapter has none.
            if let short = commentary.shortSummary?[lang], !short.isEmpty {
                Text(short).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            blocks(commentary.summary[lang])
            if let long = commentary.longSummary?[lang], !long.isEmpty {
                if longOpen { section(theme.t("info_long_summary")) { blocks(long) } }
                Button { withAnimation(.easeInOut(duration: 0.2)) { longOpen.toggle() } } label: {
                    Text(theme.t(longOpen ? "info_read_less" : "info_read_more")).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            if let patterns = commentary.patterns?[lang], !patterns.isEmpty {
                section(theme.t("info_patterns")) { blocks(patterns, .patterns) }
            }
            if let meaning = commentary.meaning?[lang], !meaning.isEmpty {
                section(theme.t("info_meaning")) { blocks(meaning) }
            }
            themes(commentary.themes?[lang] ?? [])
            if let liturgy = commentary.liturgy?[model.tradition]?[lang], !liturgy.isEmpty {
                section(theme.t("info_liturgy")) { blocks(liturgy) }
            }
        } else if loaded {
            Text(theme.t("info_none")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
        }
        if let b = model.content.book(book), let intro = b.intro?[lang], !intro.isEmpty {
            section(theme.t("info_about_book", b.name[lang])) { blocks(intro) }
        }
    }

    @ViewBuilder private var fathers: some View {
        let c = theme.colors
        let reading = commentary?.fathers?[lang] ?? ""
        let shownQuotes = uniqueFathers(quotes).prefix(6)
        if reading.isEmpty && notes.isEmpty && shownQuotes.isEmpty {
            if loaded { Text(theme.t("info_no_fathers")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted) }
        } else {
            if !reading.isEmpty { section(theme.t("info_fathers_reading")) { blocks(reading) } }
            ForEach(notes, id: \.self) { n in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(n.father) · \(n.work)").textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                    blocks(n.note)
                }
            }
            if !shownQuotes.isEmpty {
                section(theme.t("chapter_fathers")) {
                    if lang == .dutch {
                        Text(theme.t("info_quotes_english")).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                    }
                    ForEach(Array(shownQuotes), id: \.self) { q in
                        Button { go(q.book, q.chapter, q.verse) } label: {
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
                }
            }
        }
    }

    @ViewBuilder private var references: some View {
        let c = theme.colors
        if refs.isEmpty {
            if loaded { Text(theme.t("info_no_refs")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted) }
        } else {
            ForEach(refs, id: \.self) { r in
                Button { go(r.passage.book, r.passage.chapter, r.passage.startVerse ?? 0) } label: {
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

    private func uniqueFathers(_ quotes: [FatherQuote]) -> [FatherQuote] {
        var seen = Set<String>()
        return quotes.filter { seen.insert($0.father).inserted }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
    }

    /** The tradition of a writer received by one Church, and a short status line where there is one (FatherStatus.kt). */
    @ViewBuilder private func fatherStatus(_ q: FatherQuote) -> some View {
        let church = Tradition(rawValue: q.tradition).map { theme.t($0.nameKey) }
        let status = q.status(lang)
        let line = [church, status.isEmpty ? nil : status].compactMap { $0 }.joined(separator: " · ")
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
        .padding(.top, 6)
    }

    @ViewBuilder private func themes(_ themes: [String]) -> some View {
        if !themes.isEmpty {
            Text(themes.joined(separator: " · ")).textRole(theme.type.labelMedium).foregroundStyle(theme.colors.accentText)
        }
    }
}
