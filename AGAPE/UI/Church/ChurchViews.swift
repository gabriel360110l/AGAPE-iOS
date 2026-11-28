import SwiftUI

/**
 * The Church half of the Bible tab: councils and Fathers as two tiles, the heads of the churches, then articles on
 * the tradition and on Church history (churchSection in BibleScreen.kt).
 */
struct ChurchSectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let content = model.content
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ChurchTile(title: theme.t("church_councils"), subtitle: theme.t("church_councils_count", content.councils(tradition).count),
                           symbol: "☩") { nav.open(.councils) }
                ChurchTile(title: theme.t("church_fathers"), subtitle: theme.t("church_fathers_count", content.fathers(tradition).count),
                           symbol: "✠") { nav.open(.fathers) }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)

            ChurchTile(title: theme.t("church_saints"), subtitle: theme.t("saints_count", content.sectionSaints.count), symbol: "✧") {
                nav.open(.saints)
            }
            .padding(.horizontal, 16).padding(.vertical, 4)

            AgapeCard(action: { nav.open(.leaders) }) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.t("leaders_title")).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        Text(String(content.leaders(tradition).map(\.current).joined(separator: " · ").prefix(80)))
                            .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4)

            Kicker(theme.t("church_your_tradition")).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 4)
            ForEach(content.articles(tradition, .TRADITION)) { a in
                AgapeCard(action: { nav.open(.article(a.id)) }) {
                    Text(a.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Text(a.summary[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.top, 4)
                }
                .padding(.horizontal, 16).padding(.vertical, 5)
            }

            Kicker(theme.t("church_history")).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 4)
            ForEach(content.articles(tradition, .HISTORY)) { a in
                Button { nav.open(.article(a.id)) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            Text(a.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                Hairline().padding(.horizontal, 20)
            }
        }
    }
}

/** A tile in the primary colour with a gold symbol: councils, Fathers. */
private struct ChurchTile: View {
    @Environment(\.agape) private var theme
    let title: String
    let subtitle: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(symbol).textRole(theme.type.headlineMedium).foregroundStyle(c.accentText)
                Spacer(minLength: 18)
                Text(title).textRole(theme.type.titleLarge).foregroundStyle(c.onPrimary).multilineTextAlignment(.leading)
                Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(c.onPrimary.opacity(0.75))
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(LinearGradient(colors: [c.primary, c.primary.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: theme.cardShape)
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
    }
}

/** A reading column with a title, used by every Church page. */
struct ChurchPage<Content: View>: View {
    @Environment(\.agape) private var theme
    var title: String = ""
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 40)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}

struct Paragraph: View {
    @Environment(\.agape) private var theme
    let text: String
    var italic = false

    var body: some View {
        let s = theme.type.scripture
        Text(text)
            .font(s.family.font(size: s.size * 0.9, weight: s.weight))
            .italic(italic)
            .lineSpacing(s.lineSpacing * 0.9)
            .foregroundStyle(theme.colors.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 4)
    }
}

/** A card with a small title over it. */
struct TitledCard<Content: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    var tonal = false
    @ViewBuilder let content: Content

    var body: some View {
        AgapeCard(tonal: tonal) {
            Kicker(title).padding(.bottom, 10)
            content
        }
    }
}

private struct Numbered: View {
    @Environment(\.agape) private var theme
    let number: Int?
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(number.map(String.init) ?? "✦").textRole(theme.type.titleMedium).foregroundStyle(theme.colors.accentText).frame(width: 28, alignment: .leading)
            Text(text).textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }
}

private struct EnglishOnlyNote: View {
    @Environment(\.agape) private var theme
    var body: some View {
        if theme.language == .dutch {
            Text(theme.t("english_only_note")).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.inkFaint)
        }
    }
}

// MARK: Articles

struct ArticleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let articleId: String

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let article = model.content.article(articleId) {
            ChurchPage {
                Text(article.title[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                Text(article.summary[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
                HStack { SpeakerPill(text: ([article.title[lang]] + article.body[lang]).joined(separator: "\n")); Spacer() }
                Ornament().padding(.vertical, 6)
                ForEach(Array(article.body[lang].enumerated()), id: \.offset) { _, p in Paragraph(text: p) }
            }
        }
    }
}

// MARK: Councils

/** All councils as a timeline; those the user's Church does not receive are shown, quieter, for context. */
struct CouncilsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let tradition = model.tradition
        ChurchPage(title: theme.t("church_councils")) {
            Kicker(theme.t(tradition.nameKey), color: c.inkMuted)
            Text(theme.t("church_councils")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
            Text(theme.t("councils_intro")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted).padding(.bottom, 8)
            VStack(spacing: 0) {
                ForEach(model.content.everyCouncil) { council in row(council) }
            }
            // Local councils and synods are kept apart and never numbered with the ecumenical councils.
            let local = model.content.localCouncils
            if !local.isEmpty {
                Ornament().padding(.top, 12)
                Text(theme.t("councils_local_header")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 8)
                Text(theme.t("councils_local_intro")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.bottom, 8)
                VStack(spacing: 0) {
                    ForEach(local) { council in row(council) }
                }
            }
        }
    }

    private func row(_ council: Council) -> some View {
        let c = theme.colors
        let lang = theme.language
        let received = council.recognizedBy.contains(model.tradition)
        return Button { nav.open(.council(council.id)) } label: {
            HStack(alignment: .top, spacing: 8) {
                VStack(spacing: 6) {
                    Text(council.year.components(separatedBy: "–").first ?? council.year)
                        .textRole(theme.type.titleMedium).foregroundStyle(received ? c.primary : c.inkFaint)
                    Circle().fill(received ? c.accent : c.line).frame(width: 10, height: 10)
                    Rectangle().fill(c.line).frame(width: 1).frame(maxHeight: .infinity)
                }
                .frame(width: 56)
                AgapeCard(padding: 16, tonal: !received) {
                    Text(council.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(received ? c.ink : c.inkMuted)
                        .multilineTextAlignment(.leading)
                    if let place = council.place?[lang], !place.isEmpty {
                        Text(place).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                    }
                    Text(council.heresy?[lang] ?? council.summary[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .lineLimit(3).multilineTextAlignment(.leading).padding(.top, 6)
                    if council.local == true {
                        Text(theme.t("council_local_received", council.recognizedBy.map { theme.t($0.nameKey) }.joined(separator: ", ")))
                            .textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    } else if council.afterSchism == true {
                        Text(theme.t("council_after_schism")).textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    }
                    if !received && council.local != true {
                        Text(theme.t("council_not_received")).textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    }
                }
                .padding(.bottom, 8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

private enum CouncilTab: CaseIterable {
    case story, decisions, canons, texts

    var labelKey: String {
        switch self {
        case .story: "council_tab_story"
        case .decisions: "council_tab_decisions"
        case .canons: "council_tab_canons"
        case .texts: "council_tab_texts"
        }
    }
}

/** One council: what it answered and why, what happened and was decided, its canons and texts, and its quiz. */
struct CouncilView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let councilId: String

    @State private var tab: CouncilTab = .story

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let council = model.content.council(councilId) {
            let texts = model.content.councilTexts(councilId)
            ChurchPage(title: council.name[lang]) {
                Kicker(theme.t("council_number", council.number, council.year), color: c.accent)
                Text(council.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Fact(label: theme.t("council_place"), value: council.place?[lang] ?? "")
                    Fact(label: theme.t("council_convoked_label"), value: council.convokedBy?[lang] ?? "")
                    Fact(label: theme.t("council_bishops"), value: council.participants ?? "")
                    Fact(label: theme.t("council_figures"), value: (council.keyFigures ?? []).joined(separator: ", "))
                }
                Picker("", selection: $tab) {
                    ForEach(CouncilTab.allCases, id: \.self) { Text(theme.t($0.labelKey)).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 8)

                switch tab {
                case .story: story(council)
                case .decisions: decisions(council)
                case .canons: canons(council, texts)
                case .texts: documents(texts)
                }
            }
        }
    }

    @ViewBuilder
    private func story(_ council: Council) -> some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        if let heresy = council.heresy?[lang], !heresy.isEmpty {
            TitledCard(title: theme.t("council_heresy")) { Paragraph(text: heresy, italic: true) }
        }
        lines(theme.t("council_why"), council.background)
        lines(theme.t("council_events"), council.events)
        lines(theme.t("council_outcome"), council.outcome)
        if let note = council.note(tradition) {
            TitledCard(title: theme.t("council_your_church"), tonal: true) { Paragraph(text: note[lang]) }
        }
        ForEach(Tradition.allCases.filter { $0 != tradition }) { t in
            if let note = council.note(t) {
                AgapeCard(tonal: true) {
                    Kicker(theme.t(t.nameKey), color: c.inkMuted)
                    Text(note[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.top, 6)
                }
            }
        }
        Text(theme.t("council_recognized_by", council.recognizedBy.map { theme.t($0.nameKey) }.joined(separator: ", ")))
            .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
    }

    @ViewBuilder
    private func lines(_ title: String, _ text: L10nLines?) -> some View {
        let paragraphs = text?[theme.language] ?? []
        if !paragraphs.isEmpty {
            TitledCard(title: title) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, p in Paragraph(text: p) }
            }
        }
    }

    @ViewBuilder
    private func decisions(_ council: Council) -> some View {
        let lang = theme.language
        let decided = council.decisions ?? []
        if !decided.isEmpty {
            TitledCard(title: theme.t("council_decided")) {
                ForEach(Array(decided.enumerated()), id: \.offset) { i, d in Numbered(number: i + 1, text: d[lang]) }
            }
        }
        let passages = council.passages.compactMap(Passage.parse)
        if !passages.isEmpty {
            TitledCard(title: theme.t("council_scripture")) {
                ForEach(passages, id: \.self) { p in
                    Button(model.content.passageLabel(p, lang)) {
                        nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                    }
                    .buttonStyle(.borderless).tint(theme.colors.primary).padding(.vertical, 4)
                }
            }
        }
        if !(council.quiz ?? []).isEmpty {
            PrimaryButton(title: theme.t("reader_take_quiz")) {
                nav.open(.quiz(key: "council:\(council.id)", title: council.name[lang]))
            }
        }
    }

    @ViewBuilder
    private func canons(_ council: Council, _ texts: CouncilTexts) -> some View {
        let c = theme.colors
        let lang = theme.language
        let summary = council.canons ?? []
        let full = texts.canons ?? []
        if !summary.isEmpty {
            TitledCard(title: theme.t("council_canons_summary")) {
                ForEach(Array(summary.enumerated()), id: \.offset) { _, s in Numbered(number: nil, text: s[lang]) }
            }
        }
        if full.isEmpty {
            // The bundled full canons cover the first councils; for later ones the key decrees are under Texts.
            let note = council.number <= 8 ? "council_no_canons"
                : !(texts.documents ?? []).isEmpty ? "council_canons_in_texts" : "council_texts_later"
            Text(theme.t(note)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
        } else {
            Kicker(theme.t("council_canons_full", full.count), color: c.inkMuted)
            if full.contains(where: { ($0.textNl ?? "").isEmpty }) { EnglishOnlyNote() }
            ForEach(full, id: \.number) { canon in ExpandableCanon(number: canon.number, text: canon.text(lang)) }
        }
    }

    @ViewBuilder
    private func documents(_ texts: CouncilTexts) -> some View {
        let c = theme.colors
        let lang = theme.language
        let docs = texts.documents ?? []
        if docs.isEmpty {
            Text(theme.t("council_texts_later")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
        }
        if texts.provisional == true {
            Text(theme.t("council_texts_provisional")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
        }
        ForEach(Array(docs.enumerated()), id: \.offset) { _, doc in
            AgapeCard {
                Kicker(doc.title(lang)).padding(.bottom, 10)
                if !doc.hasDutch { EnglishOnlyNote().padding(.bottom, 6) }
                ForEach(Array(doc.paragraphs(lang).enumerated()), id: \.offset) { _, p in Paragraph(text: p) }
            }
        }
        if let source = texts.source, !source.isEmpty {
            Text(source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
        }
    }
}

private struct Fact: View {
    @Environment(\.agape) private var theme
    let label: String
    let value: String

    var body: some View {
        if !value.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(label).textRole(theme.type.labelMedium).foregroundStyle(theme.colors.inkFaint).frame(width: 96, alignment: .leading)
                Text(value).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.ink)
            }
            .padding(.vertical, 2)
        }
    }
}

private struct ExpandableCanon: View {
    @Environment(\.agape) private var theme
    let number: Int
    let text: String
    @State private var open = false

    var body: some View {
        let c = theme.colors
        Button { withAnimation(.snappy) { open.toggle() } } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(theme.t("council_canon_n", number)).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                    Spacer()
                    Image(systemName: open ? "chevron.up" : "chevron.down").foregroundStyle(c.inkFaint)
                }
                Text(text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).multilineTextAlignment(.leading)
                    .lineLimit(open ? nil : 3)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .agapeGlass(.surface, in: theme.cardShape)
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: Fathers

private struct FatherGroup: Hashable {
    let id: String
    let key: String
}

private let fatherGroups = [
    FatherGroup(id: "APOSTOLIC", key: "fathers_apostolic"), FatherGroup(id: "EARLY", key: "fathers_early"),
    FatherGroup(id: "NICENE", key: "fathers_nicene"), FatherGroup(id: "DESERT", key: "fathers_desert"),
    FatherGroup(id: "CAPPADOCIAN", key: "fathers_cappadocian"), FatherGroup(id: "ALEXANDRIAN", key: "fathers_alexandrian"),
    FatherGroup(id: "ANTIOCHENE", key: "fathers_antiochene"), FatherGroup(id: "SYRIAC", key: "fathers_syriac"),
    FatherGroup(id: "LATIN", key: "fathers_latin"), FatherGroup(id: "BYZANTINE", key: "fathers_byzantine"),
]

struct FathersView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let fathers = model.content.fathers(model.tradition)
        ChurchPage(title: theme.t("church_fathers")) {
            Kicker(theme.t(model.tradition.nameKey), color: c.inkMuted)
            Text(theme.t("church_fathers")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
            Text(theme.t("fathers_intro")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
            ForEach(fatherGroups, id: \.self) { group in
                let list = fathers.filter { ($0.group ?? "BYZANTINE") == group.id }
                if !list.isEmpty {
                    Kicker(theme.t(group.key)).padding(.top, 14)
                    ForEach(list) { f in
                        AgapeCard(padding: 14, action: { nav.open(.father(f.id)) }) {
                            HStack(spacing: 14) {
                                Monogram(name: f.name[lang])
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                                    Text(f.era).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                                    Text(f.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                                }
                                .multilineTextAlignment(.leading)
                            }
                        }
                    }
                }
            }
        }
    }
}

/** One Father: his life, teaching and works, and everything he wrote on Scripture that the app holds. */
struct FatherView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let fatherId: String

    @State private var quotes: [FatherQuote] = []
    @State private var shown = 6

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let father = model.content.father(fatherId) {
            ChurchPage(title: father.name[lang]) {
                VStack(spacing: 4) {
                    Monogram(name: father.name[lang], size: 84)
                    Text(father.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).padding(.top, 10)
                    Text(father.era).textRole(theme.type.titleMedium).foregroundStyle(c.accentText)
                    if let place = father.place?[lang], !place.isEmpty {
                        Text(place).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    if let feast = father.feast?[lang], !feast.isEmpty {
                        Text(theme.t("father_feast", feast)).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 8)

                if let quote = father.quote?[lang], !quote.isEmpty {
                    AgapeCard(tonal: true) {
                        Text("“\(quote)”").textRole(theme.type.scripture).foregroundStyle(c.ink)
                        if let source = father.quoteSource {
                            Text("— \(source)").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted).padding(.top, 8)
                        }
                    }
                }
                section(theme.t("father_life"), father.life?[lang] ?? [])
                section(theme.t("father_teaching"), father.teaching?[lang] ?? [])
                if let works = father.works, !works.isEmpty {
                    TitledCard(title: theme.t("father_works")) {
                        ForEach(Array(works.enumerated()), id: \.offset) { _, w in Numbered(number: nil, text: w[lang]) }
                    }
                }
                Text(theme.t("council_recognized_by", father.traditions.map { theme.t($0.nameKey) }.joined(separator: ", ")))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)

                if !quotes.isEmpty {
                    Kicker(theme.t("father_on_scripture")).padding(.top, 10)
                    EnglishOnlyNote()
                    ForEach(Array(quotes.prefix(shown).enumerated()), id: \.offset) { _, q in
                        AgapeCard(action: { nav.open(.reader(book: q.book, chapter: q.chapter, verse: q.verse)) }) {
                            Text(model.content.passageLabel(Passage(q.book, q.chapter, q.verse, endVerse: q.verseEnd > q.verse ? q.verseEnd : nil), lang))
                                .textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            Text(q.text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).lineLimit(8)
                                .multilineTextAlignment(.leading).padding(.top, 6)
                            if !q.source.isEmpty {
                                Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).padding(.top, 6)
                            }
                        }
                    }
                    if quotes.count > shown {
                        Button(theme.t("show_more")) { shown += 10 }.buttonStyle(.borderless).tint(c.primary)
                    }
                }
            }
            .task(id: father.dbName) {
                guard let name = father.dbName else { return }
                quotes = await model.bible.quotes(by: name)
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ paragraphs: [String]) -> some View {
        if !paragraphs.isEmpty {
            TitledCard(title: title) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, p in Paragraph(text: p) }
            }
        }
    }
}

// MARK: Leaders

/** The heads of the churches of the user's tradition, today and in history. */
struct LeadersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        ChurchPage(title: theme.t("leaders_title")) {
            Kicker(theme.t(model.tradition.nameKey), color: c.inkMuted)
            Text(theme.t("leaders_title")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
            ForEach(Array(model.content.leaders(model.tradition).enumerated()), id: \.offset) { _, l in
                AgapeCard {
                    Text(l.church[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Text(l.title[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    if !l.current.isEmpty {
                        Kicker(theme.t("leaders_current")).padding(.top, 12)
                        Text(l.current + (l.since.isEmpty ? "" : " · \(l.since)")).textRole(theme.type.headlineSmall).foregroundStyle(c.primary)
                    }
                    if let notable = l.notable, !notable.isEmpty {
                        Kicker(theme.t("leaders_notable")).padding(.top, 12)
                        ForEach(notable, id: \.self) { n in
                            Text("\(n.name) · \(n.years)").textRole(theme.type.titleSmall).foregroundStyle(c.ink).padding(.top, 8)
                            Text(n.note[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        }
                    }
                    if let url = URL(string: l.wiki) {
                        Button(theme.t("leaders_full_list")) { openURL(url) }
                            .buttonStyle(.borderless).tint(c.primary).padding(.top, 10)
                    }
                }
            }
        }
    }
}
