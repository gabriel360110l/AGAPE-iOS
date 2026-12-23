import SwiftUI

/** The way in from the Prayer tab (StrugglesCard in StrugglesScreen.kt). */
struct StrugglesCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        AgapeCard(padding: 24, action: { nav.open(.struggles) }, glow: true) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.t("struggles_title")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                    Text(theme.t("struggles_card_hint")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
        }
    }
}

/** "What are you struggling with?": the seven capital sins and other struggles, two cards beside each other. */
struct StrugglesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let all = model.content.struggles
        ChurchPage(title: theme.t("struggles_title")) {
            Text(theme.t("struggles_title")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
                .largeTitle()
            Text(theme.t("struggles_intro")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            Kicker(theme.t("struggles_sins")).padding(.top, 8)
            StruggleTiles(struggles: all.filter { $0.kind == .SIN })
            AgapeCard(tonal: true) {
                Kicker(theme.t("struggles_why_seven")).padding(.bottom, 12)
                LessonTexts([theme.t("struggles_why_seven_1"), theme.t("struggles_why_seven_2")])
            }
            Kicker(theme.t("struggles_others")).padding(.top, 8)
            StruggleTiles(struggles: all.filter { $0.kind == .STRUGGLE })
        }
    }
}

/** Cards two by two, each pair of one height; with very large letters they stand under each other. */
private struct StruggleTiles: View {
    @Environment(AppModel.self) private var model
    let struggles: [Struggle]

    var body: some View {
        if model.settings.fontScale > 1.25 {
            ForEach(struggles) { StruggleTile(struggle: $0) }
        } else {
            ForEach(Array(stride(from: 0, to: struggles.count, by: 2)), id: \.self) { i in
                HStack(alignment: .top, spacing: 16) {
                    StruggleTile(struggle: struggles[i])
                    if i + 1 < struggles.count {
                        StruggleTile(struggle: struggles[i + 1])
                    } else {
                        // The last one alone keeps the width of the others.
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct StruggleTile: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let struggle: Struggle

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        AgapeCard(padding: 16, action: { nav.open(.struggle(struggle.id)) }, glow: true, fillsHeight: true) {
            Text(struggle.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink).minimumScaleFactor(0.8)
            Text(struggle.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).padding(.top, 4)
        }
        .multilineTextAlignment(.leading)
    }
}

/** One sin or struggle, explained in cards: what it is, how it shows, what it costs, and the way out (StruggleScreen). */
struct StruggleView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.openURL) private var openURL
    let struggleId: String

    /** The passages of the page in the reader's own translation. */
    @State private var texts: [Passage: String] = [:]

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let struggle = model.content.struggle(struggleId) {
            ChurchPage(title: struggle.title[lang]) {
                VStack(alignment: .leading, spacing: 8) {
                    Kicker(theme.t(struggle.kind == .SIN ? "struggle_sin" : "struggle_other"))
                    Text(struggle.title[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).largeTitle()
                    Text(struggle.summary[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
                ForEach(struggle.parts, id: \.kind) { part in
                    TitledCard(title: theme.t(part.kind.titleKey)) {
                        LessonTexts(part.body[lang], italic: part.kind == .PRAYER)
                        switch part.kind {
                        case .BIBLE: passages(struggle, after: !part.body[lang].isEmpty)
                        case .HELP: links(struggle)
                        default: EmptyView()
                        }
                    }
                }
                Text(theme.t("struggle_no_medical_advice")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
            }
            .task(id: lang) {
                var read: [Passage: String] = [:]
                for p in struggle.verses.compactMap(Passage.parse) { read[p] = await model.bible.passageText(p, lang) }
                texts = read
            }
        }
    }

    /** Each passage in italics with its place under it, which opens the chapter there. */
    private func passages(_ struggle: Struggle, after text: Bool) -> some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(struggle.verses.compactMap(Passage.parse), id: \.self) { p in
                VStack(alignment: .leading, spacing: 4) {
                    if let words = texts[p], !words.isEmpty { LessonText(words, italic: true) }
                    Button { nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0)) } label: {
                        Text(model.content.passageLabel(p, theme.language)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, text ? 16 : 0)
    }

    /** The helplines of the reader's language: a number opens the phone, which asks before it calls; a page the browser. */
    @ViewBuilder
    private func links(_ struggle: Struggle) -> some View {
        let links = struggle.links?[theme.language] ?? []
        if !links.isEmpty {
            VStack(spacing: 10) {
                ForEach(links, id: \.self) { link in
                    Button {
                        if let url = URL(string: link.url) { openURL(url) }
                    } label: {
                        Label(link.label, systemImage: link.url.hasPrefix("tel:") ? "phone" : "safari")
                            .textRole(theme.type.labelLarge)
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .agapeGlassButton()
                }
            }
            .padding(.top, 16)
        }
    }
}
