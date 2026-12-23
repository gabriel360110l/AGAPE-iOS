import SwiftUI

/**
 * The subjects of "About AGAPE": where texts and pictures come from, and what is provisional or not finished. The other
 * screens stay free of these explanations (About.kt). The raw value names the text, `Content/about/<id>_<lang>.md`.
 */
enum AboutPage: String, CaseIterable, Identifiable {
    case app, bible, prayers, calendar, saints, councils, pictures

    var id: String { rawValue }
    var titleKey: String { "about_\(rawValue)" }
    var hintKey: String { "about_\(rawValue)_hint" }

    var symbol: String {
        switch self {
        case .app: "info.circle"
        case .bible: "book"
        case .prayers: "flame"
        case .calendar: "calendar"
        case .saints: "person.2"
        case .councils: "building.columns"
        case .pictures: "photo"
        }
    }

    func parts(_ language: AppLanguage) -> [AboutPart] {
        AboutPart.read(ContentFiles.data("about/\(rawValue)_\(language.tag).md").map { String(decoding: $0, as: UTF8.self) } ?? "")
    }
}

/** One card of a page: a heading and its paragraphs, in the marks of LessonText. */
struct AboutPart: Equatable {
    let title: String
    var body: [String] = []

    /** Reads a page: "# " is the title (the screen has its own), every "## " starts a card, and each line is a paragraph. */
    static func read(_ text: String) -> [AboutPart] {
        var parts: [AboutPart] = []
        for line in text.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("## ") {
                parts.append(AboutPart(title: String(line.dropFirst(3))))
            } else if !line.isEmpty, !line.hasPrefix("# "), !parts.isEmpty {
                parts[parts.count - 1].body.append(line)
            }
        }
        return parts
    }
}

/** The buttons of "About AGAPE": a subject each, then privacy, terms and fonts. Opened from Settings and Help. */
struct AboutView: View {
    @Environment(\.agape) private var theme
    @State private var page: AboutPage? = LaunchArguments.about.flatMap(AboutPage.init(rawValue:))
    @State private var legal: LegalDoc?

    private struct LegalDoc: Identifiable, Hashable { let id: String }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    LogoBadge(size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AGAPE").textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                        Text(Support.version).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(8)
                AgapeCard(padding: 0) {
                    ForEach(AboutPage.allCases) { p in
                        if p != AboutPage.allCases.first { Hairline().padding(.horizontal, 20) }
                        row(p.symbol, theme.t(p.titleKey), theme.t(p.hintKey)) { page = p }
                    }
                }
                Kicker(theme.t("about_legal")).padding(.leading, 8).padding(.top, 4)
                AgapeCard(padding: 0) {
                    row("lock", theme.t("legal_privacy")) { legal = LegalDoc(id: "privacy") }
                    Hairline().padding(.horizontal, 20)
                    row("doc.text", theme.t("legal_terms")) { legal = LegalDoc(id: "terms") }
                    Hairline().padding(.horizontal, 20)
                    row("textformat", theme.t("legal_fonts")) { legal = LegalDoc(id: "fonts") }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 40)
        }
        .background(AmbientBackground())
        .navigationTitle(theme.t("about_title"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $page) { AboutPageView(page: $0) }
        .navigationDestination(item: $legal) { LegalView(doc: $0.id).background(AmbientBackground()) }
    }

    private func row(_ symbol: String, _ title: String, _ hint: String? = nil, action: @escaping () -> Void) -> some View {
        let c = theme.colors
        return Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(c.primary).frame(width: 26)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    if let hint { Text(hint).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(c.inkFaint)
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/** One subject: its cards, and for the pictures and the councils the list of makers or sources. */
struct AboutPageView: View {
    @Environment(\.agape) private var theme
    let page: AboutPage

    var body: some View {
        ChurchPage(title: theme.t(page.titleKey)) {
            VStack(alignment: .leading, spacing: 8) {
                Kicker(theme.t("about_title"))
                Text(theme.t(page.titleKey)).textRole(theme.type.displaySmall).foregroundStyle(theme.colors.ink).largeTitle()
            }
            ForEach(Array(page.parts(theme.language).enumerated()), id: \.offset) { _, part in
                TitledCard(title: part.title) { LessonTexts(part.body) }
            }
            switch page {
            case .pictures: PictureCredits()
            case .councils: CouncilSources()
            default: EmptyView()
            }
        }
        .background(AmbientBackground())
    }
}

/** Every bundled photograph, painting and icon with its maker and licence, as CC BY and CC BY-SA ask. */
private struct PictureCredits: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        CreditList(title: theme.t("about_photos"),
                   credits: model.content.backgrounds.map { Credit(title: $0.title, text: Credit.text($0.artist, $0.licence), url: $0.source) })
        CreditList(title: theme.t("about_icons"),
                   credits: model.content.icons.map { Credit(title: $0.title, text: Credit.text($0.artist, $0.licence), url: $0.source) })
    }
}

private struct CouncilSources: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let content = model.content
        let credits = (content.everyCouncil + content.localCouncils).compactMap { council -> Credit? in
            guard let source = content.councilTexts(council.id).source, !source.isEmpty else { return nil }
            return Credit(title: council.name[theme.language], text: source)
        }
        CreditList(title: theme.t("about_council_sources"), credits: credits)
    }
}

/** A picture or text of others: its title, who made it and the licence, and where it comes from. */
struct Credit {
    let title: String
    let text: String
    var url: String? = nil

    var link: URL? { url.flatMap { $0.isEmpty ? nil : URL(string: $0) } }

    /** "Petar Milošević · CC BY-SA 4.0"; the icons' makers are mostly not known, and then only the licence is given. */
    static func text(_ artist: String?, _ licence: String) -> String {
        let maker = artist ?? ""
        return [maker.lowercased().hasPrefix("unknown") ? "" : maker, licence].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/** A long list, folded to its number; a tap on a line opens the source. */
private struct CreditList: View {
    @Environment(\.agape) private var theme
    @Environment(\.openURL) private var openURL
    let title: String
    let credits: [Credit]
    @State private var open = false

    var body: some View {
        CollapsibleCard(title: title, summary: theme.t("about_count", credits.count), open: $open) {
            ForEach(Array(credits.enumerated()), id: \.offset) { _, credit in
                if let link = credit.link {
                    Button { openURL(link) } label: { line(credit, theme.colors.primary) }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint(theme.t("about_open_source"))
                } else {
                    line(credit, theme.colors.ink)
                }
            }
        }
    }

    private func line(_ credit: Credit, _ ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(credit.title).textRole(theme.type.titleSmall).foregroundStyle(ink)
            Text(credit.text).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.inkMuted)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18).padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
