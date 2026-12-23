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
                           symbol: "☩", art: "councils", height: 148) { nav.open(.councils) }
                ChurchTile(title: theme.t("church_fathers"), subtitle: theme.t("church_fathers_count", content.fathers(tradition).count),
                           symbol: "✠", art: "fathers", height: 148) { nav.open(.fathers) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 8)

            ChurchTile(title: theme.t("church_saints"), subtitle: theme.t("saints_count", content.sectionSaints.count),
                       symbol: "✧", art: "saints", height: 128) { nav.open(.saints) }
                .padding(.horizontal, 16).padding(.vertical, 4)

            card(badge: "☨", title: theme.t("leaders_title"), summary: theme.t("leaders_hint"), summaryRole: theme.type.bodySmall,
                 to: .leaders)
                .padding(.top, 6)

            Kicker(theme.t("church_your_tradition")).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 6)
            ForEach(content.articles(tradition, .TRADITION)) { a in
                card(badge: ArticleBadge.of(a.id, title: a.title[lang]), title: a.title[lang], summary: a.summary[lang],
                     summaryRole: theme.type.bodyMedium, to: .article(a.id))
            }

            Kicker(theme.t("church_history")).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 4)
            ForEach(content.articles(tradition, .HISTORY)) { a in
                Button { nav.open(.article(a.id)) } label: {
                    HStack(spacing: 14) {
                        Monogram(name: ArticleBadge.of(a.id, title: a.title[lang]), size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            Text(a.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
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

    /** A page of the Church: a golden round with its mark, the title and what it is about. */
    private func card(badge: String, title: String, summary: String, summaryRole: TextRole, to route: Route) -> some View {
        let c = theme.colors
        return AgapeCard(padding: 16, action: { nav.open(route) }, glow: true) {
            HStack(spacing: 14) {
                Monogram(name: badge)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Text(summary).textRole(summaryRole).foregroundStyle(c.inkMuted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 6)
    }
}

/** The mark in the golden round before an article, by what it is about (articleBadge in BibleChurchTab.kt). */
enum ArticleBadge {
    static func of(_ id: String, title: String) -> String {
        func names(_ words: String...) -> Bool { words.contains { id.contains($0) } }
        if names("sacrament", "mysteries") { return "7" }
        if names("mass", "liturgy") { return "☩" }
        if names("fasting") { return "☽" }
        if names("feast", "year") { return "✦" }
        if names("icon", "art") { return "✠" }
        if names("prayer", "agpeya") { return "✧" }
        if id.hasPrefix("tradition-") { return "✟" }
        return String(title.trimmingCharacters(in: .whitespaces).prefix(1))
    }
}

/** A tile with its own painting under a calm veil and a gold symbol: councils, Fathers, saints. */
private struct ChurchTile: View {
    @Environment(\.agape) private var theme
    let title: String
    let subtitle: String
    let symbol: String
    /** The painting in Content/church_art. */
    let art: String
    let height: CGFloat
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(symbol).textRole(theme.type.headlineMedium).foregroundStyle(Color(argb: 0xFFE7C98B)).accessibilityHidden(true)
                Spacer(minLength: 12)
                Text(title).textRole(theme.type.titleLarge).foregroundStyle(Color(argb: 0xFFFBF7EE))
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(Color(argb: 0xFFEAE0CE).opacity(0.9))
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity, alignment: .topLeading)
            .background { veil }
            .background { BundledImage(path: "church_art/\(art).jpg") }
            // The style's own colour until the painting is there.
            .background(LinearGradient(colors: [c.primary, c.primary.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(theme.cardShape)
            .overlay(theme.cardShape.strokeBorder(Gold.pale.opacity(0.22), lineWidth: 1))
            .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
    }

    private var veil: some View {
        LinearGradient(stops: [.init(color: .black.opacity(0.28), location: 0), .init(color: .black.opacity(0.22), location: 0.45),
                               .init(color: .black.opacity(0.76), location: 1)], startPoint: .top, endPoint: .bottom)
    }
}

/** A reading column with a title at its top, used by every Church page, the struggles and About AGAPE. */
struct ChurchPage<Content: View>: View {
    let title: String
    /** Whether the page itself has that title large at its top; the bar then only takes it over once it has scrolled away. */
    var large = true
    @ViewBuilder let content: Content

    var body: some View {
        if large {
            page.titleInBar(title)
        } else {
            page.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 40)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(LaunchArguments.pageAt)
        .toolbar(.visible, for: .navigationBar)
        .hidesTabBar()
    }
}

private struct Numbered: View {
    @Environment(\.agape) private var theme
    let number: Int?
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(number.map(String.init) ?? "✦").textRole(theme.type.titleMedium).foregroundStyle(theme.colors.accentText)
                .frame(width: 28, alignment: .leading).accessibilityHidden(number == nil)
            Text(boldMarks(text, theme.type.bodyLarge)).textRole(theme.type.bodyLarge).foregroundStyle(theme.colors.ink)
                .fixedSize(horizontal: false, vertical: true)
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
            ChurchPage(title: article.title[lang]) {
                Text(article.title[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
                Text(article.summary[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
                Ornament().padding(.vertical, 6)
                let opening = article.body?[lang] ?? []
                if !opening.isEmpty { AgapeCard(glow: true) { LessonTexts(opening) } }
                // One card for each heading of the article.
                ForEach(Array((article.parts ?? []).enumerated()), id: \.offset) { _, part in
                    TitledCard(title: part.title[lang]) { LessonTexts(part.body[lang]) }
                }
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
            Text(theme.t("church_councils")).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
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
                AgapeCard(padding: 16, tonal: !received, glow: true) {
                    Text(council.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(received ? c.ink : c.inkMuted)
                        .multilineTextAlignment(.leading)
                    if let place = council.place?[lang], !place.isEmpty {
                        Text(place).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                    }
                    // The question it answered, in one line.
                    Text(council.heresy?[lang] ?? council.summary[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .lineLimit(3).multilineTextAlignment(.leading).padding(.top, 6)
                    if council.local == true {
                        Text(theme.t("council_local_received", council.recognizedBy.map { theme.t($0.nameKey) }.joined(separator: ", ")))
                            .textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    }
                    if council.afterSchism == true {
                        Text(theme.t("council_after_schism")).textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    }
                    if !received {
                        Text(theme.t("council_not_received")).textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                    }
                }
                .padding(.bottom, 14)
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
                Kicker(council.kicker(theme), color: c.accentText)
                Text(council.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
                Facts(rows: [
                    Fact(label: theme.t("council_place"), value: council.place?[lang] ?? ""),
                    Fact(label: theme.t("council_convoked_label"), value: council.convokedBy?[lang] ?? ""),
                    Fact(label: theme.t("council_bishops"), value: council.participants ?? ""),
                    Fact(label: theme.t("council_figures"), value: council.figures(lang).joined(separator: ", ")),
                ])
                // Key figures who have a Father page open it.
                let fathers = model.content.fathers(of: council)
                if !fathers.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(fathers) { f in ChoicePill(text: f.name[lang], selected: false) { nav.open(.father(f.id)) } }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollClipDisabled()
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
                case .texts: documents(council, texts)
                }
            }
        }
    }

    @ViewBuilder
    private func story(_ council: Council) -> some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        CouncilInShort(council: council)
        lines(theme.t("council_why"), council.background)
        lines(theme.t("council_events"), council.events)
        lines(theme.t("council_outcome"), council.outcome)
        if let note = council.note(tradition) {
            TitledCard(title: theme.t("council_your_church"), tonal: true) { LessonText(note[lang]) }
        }
        ForEach(Tradition.allCases.filter { $0 != tradition }) { t in
            if let note = council.note(t) {
                AgapeCard(tonal: true) {
                    Kicker(theme.t(t.nameKey), color: c.inkMuted)
                    Text(boldMarks(note[lang], theme.type.bodyMedium)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                }
            }
        }
        Text(theme.t("council_recognized_by", council.recognizedBy.map { theme.t($0.nameKey) }.joined(separator: ", ")))
            .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
    }

    @ViewBuilder
    private func lines(_ title: String, _ text: L10nLines?) -> some View {
        LinesCard(title: title, lines: text?[theme.language] ?? [])
    }

    @ViewBuilder
    private func decisions(_ council: Council) -> some View {
        let lang = theme.language
        NumberedCard(title: theme.t("council_decided"), lines: (council.decisions ?? []).map { $0[lang] })
        CouncilScripture(council: council)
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
        let full = texts.canons ?? []
        NumberedCard(title: theme.t("council_canons_summary"), lines: (council.canons ?? []).map { $0[lang] }, starred: true)
        if full.isEmpty {
            if let key = noCanonsKey(council, texts) {
                Text(theme.t(key)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
            }
        } else {
            Kicker(theme.t("council_canons_full", full.count), color: c.inkMuted)
            if full.contains(where: { ($0.textNl ?? "").isEmpty }) { EnglishOnlyNote() }
            ForEach(full, id: \.number) { canon in ExpandableCanon(number: canon.number, text: canon.text(lang)) }
        }
    }

    /** The bundled full canons cover the first councils; for the later ones the key decrees are under Texts. */
    private func noCanonsKey(_ council: Council, _ texts: CouncilTexts) -> String? {
        if council.local != true && council.number <= 8 { return "council_no_canons" }
        return (texts.documents ?? []).isEmpty ? nil : "council_canons_in_texts"
    }

    @ViewBuilder
    private func documents(_ council: Council, _ texts: CouncilTexts) -> some View {
        let c = theme.colors
        let lang = theme.language
        let docs = texts.documents ?? []
        let provisional = texts.provisional == true
        if docs.isEmpty {
            Text(theme.t("council_texts_none")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
        } else if provisional || lang == .dutch {
            // Never let our own wording pass for the council's; the rest is under Settings, About AGAPE.
            Text(theme.t(provisional ? "council_texts_own" : "council_texts_own_translation"))
                .textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
        }
        ForEach(Array(docs.enumerated()), id: \.offset) { _, doc in
            TitledCard(title: doc.title(lang)) {
                if !doc.hasDutch { EnglishOnlyNote().padding(.bottom, 8) }
                LessonTexts(doc.paragraphs(lang))
            }
        }
    }
}

extension Council {
    /** "Council 4 · 451" for an ecumenical council; "Local council · 692" for the rest, which have no number. */
    func kicker(_ theme: AgapeTheme) -> String {
        local == true ? theme.t("council_local", year) : theme.t("council_number", number, year)
    }

    /** Who took part, in the reader's language. */
    func figures(_ language: AppLanguage) -> [String] {
        if language == .dutch, let nl = keyFiguresNl, !nl.isEmpty { return nl }
        return keyFigures ?? []
    }
}

/** Who met, the question, the answer and why it matters: what a council's page and its plan day open with. */
private struct CouncilInShort: View {
    @Environment(\.agape) private var theme
    let council: Council

    var body: some View {
        let lang = theme.language
        InShortCard(summary: council.summary[lang], points: [
            .init(label: theme.t("council_heresy"), text: council.heresy?[lang]),
            .init(label: theme.t("council_answer"), text: council.answer?[lang]),
            .init(label: theme.t("council_matters"), text: council.whyItMatters?[lang]),
        ])
    }
}

/** The passages a council leaned on, each opening the reader. */
private struct CouncilScripture: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let council: Council

    var body: some View {
        let passages = council.passages.compactMap(Passage.parse)
        if !passages.isEmpty {
            TitledCard(title: theme.t("council_scripture")) {
                ForEach(passages, id: \.self) { p in
                    Button(model.content.passageLabel(p, theme.language)) {
                        nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                    }
                    .buttonStyle(.borderless).tint(theme.colors.primary).textRole(theme.type.labelLarge).padding(.vertical, 6)
                }
            }
        }
    }
}

/** A council told on one page, for a day of the councils plan (CouncilBody in ChurchScreens.kt). */
struct CouncilBody: View {
    @Environment(\.agape) private var theme
    let council: Council

    var body: some View {
        let lang = theme.language
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Kicker(council.kicker(theme))
                Text(council.name[lang]).textRole(theme.type.headlineMedium).foregroundStyle(theme.colors.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CouncilInShort(council: council)
            CouncilScripture(council: council)
            LinesCard(title: theme.t("council_why"), lines: council.background?[lang] ?? [])
            NumberedCard(title: theme.t("council_decided"), lines: (council.decisions ?? []).map { $0[lang] })
            NumberedCard(title: theme.t("council_canons_summary"), lines: (council.canons ?? []).map { $0[lang] }, starred: true)
            LinesCard(title: theme.t("council_outcome"), lines: council.outcome?[lang] ?? [])
        }
    }
}

/** A titled card of paragraphs; nothing when there are none. */
private struct LinesCard: View {
    let title: String
    let lines: [String]

    var body: some View {
        if !lines.isEmpty { TitledCard(title: title) { LessonTexts(lines) } }
    }
}

/** A titled card of numbered lines, or of points with a gold star; nothing when there are none. */
private struct NumberedCard: View {
    let title: String
    let lines: [String]
    var starred = false

    var body: some View {
        if !lines.isEmpty {
            TitledCard(title: title) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in Numbered(number: starred ? nil : i + 1, text: line) }
            }
        }
    }
}

private struct Fact: Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

/** What is known of a council, a line for each fact; the names stand in a column as wide as the longest of them. */
private struct Facts: View {
    @Environment(\.agape) private var theme
    let rows: [Fact]

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(rows.filter { !$0.value.isEmpty }) { row in
                GridRow {
                    Text(row.label).textRole(theme.type.labelMedium).foregroundStyle(theme.colors.inkFaint).fixedSize()
                    Text(row.value).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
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
    FatherGroup(id: "ARMENIAN", key: "fathers_armenian"),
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
            Text(theme.t("church_fathers")).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
            Text(theme.t("fathers_intro")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
            ForEach(fatherGroups, id: \.self) { group in
                let list = fathers.filter { ($0.group ?? "BYZANTINE") == group.id }
                if !list.isEmpty {
                    Kicker(theme.t(group.key)).padding(.top, 14)
                    ForEach(list) { f in
                        AgapeCard(padding: 14, action: { nav.open(.father(f.id)) }, glow: true) {
                            HStack(spacing: 14) {
                                Monogram(name: f.name[lang])
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                                    Text(yearsLabel(f.era, lang)).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                                    Text(f.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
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
                    Text(father.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle().padding(.top, 10)
                    Text(yearsLabel(father.era, lang)).textRole(theme.type.titleMedium).foregroundStyle(c.accentText)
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
                        if let source = father.quoteSource?[lang], !source.isEmpty {
                            Text("— \(source)").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted).padding(.top, 8)
                        }
                    }
                }
                InShortCard(summary: father.summary[lang], points: [.init(label: theme.t("father_lesson"), text: father.lesson?[lang])])
                LinesCard(title: theme.t("father_life"), lines: father.life?[lang] ?? [])
                LinesCard(title: theme.t("father_teaching"), lines: father.teaching?[lang] ?? [])
                NumberedCard(title: theme.t("father_works"), lines: (father.works ?? []).map { $0[lang] }, starred: true)
                Text(theme.t("council_recognized_by", father.traditions.map { theme.t($0.nameKey) }.joined(separator: ", ")))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)

                if !quotes.isEmpty {
                    Kicker(theme.t("father_on_scripture")).padding(.top, 10)
                    EnglishOnlyNote()
                    ForEach(Array(quotes.prefix(shown).enumerated()), id: \.offset) { _, q in quoteCard(q) }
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

    /** What he wrote on a passage, under the chapter and verse of the reader's own Bible; a tap opens it there. */
    private func quoteCard(_ q: FatherQuote) -> some View {
        let c = theme.colors
        let at = VerseMap.toLanguage(CrossRef(book: q.book, chapter: q.chapter, verse: q.verse, verseEnd: q.verseEnd), theme.language)
        let passage = Passage(at.book, at.chapter, at.verse, endVerse: at.verseEnd > at.verse ? at.verseEnd : nil)
        return AgapeCard(action: { nav.open(.reader(book: at.book, chapter: at.chapter, verse: at.verse)) }, glow: true) {
            Text(model.content.passageLabel(passage, theme.language)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
            Text(q.text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).lineLimit(8)
                .multilineTextAlignment(.leading).padding(.top, 6)
            if !q.source.isEmpty {
                Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).padding(.top, 6)
            }
        }
    }
}

// MARK: Leaders

/** The heads of the churches of the user's tradition, today and in history (LeadersScreen.kt). */
struct LeadersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.openURL) private var openURL

    private var shortKey: String {
        switch model.tradition {
        case .easternOrthodox: "leaders_short_eo"
        case .orientalOrthodox: "leaders_short_oo"
        case .catholic: "leaders_short_ca"
        }
    }

    var body: some View {
        let c = theme.colors
        ChurchPage(title: theme.t("leaders_title")) {
            Kicker(theme.t(model.tradition.nameKey), color: c.inkMuted)
            Text(theme.t("leaders_title")).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
            InShortCard(summary: theme.t(shortKey))
            ForEach(Array(model.content.leaders(model.tradition).enumerated()), id: \.offset) { _, l in leader(l) }
        }
    }

    private func leader(_ l: ChurchLeader) -> some View {
        let c = theme.colors
        let lang = theme.language
        let current = l.current[lang]
        return AgapeCard(glow: true) {
            HStack(spacing: 14) {
                Monogram(name: l.church[lang])
                VStack(alignment: .leading, spacing: 2) {
                    Text(l.church[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Text(l.title[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if !current.isEmpty {
                Kicker(theme.t("leaders_current")).padding(.top, 14)
                Text(l.since.isEmpty ? current : theme.t("leaders_since", current, l.since))
                    .textRole(theme.type.headlineSmall).foregroundStyle(c.primary)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
            if let notable = l.notable, !notable.isEmpty {
                Kicker(theme.t("leaders_notable")).padding(.top, 14)
                ForEach(notable, id: \.self) { n in
                    Text("\(n.name[lang]) · \(yearsLabel(n.years, lang))").textRole(theme.type.titleSmall).foregroundStyle(c.ink).padding(.top, 8)
                    Text(n.note[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let url = URL(string: l.wiki[lang]) {
                Button(theme.t("leaders_full_list")) { openURL(url) }
                    .buttonStyle(.borderless).tint(c.primary).textRole(theme.type.labelLarge).padding(.top, 12)
            }
        }
    }
}
