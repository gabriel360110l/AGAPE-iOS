import SwiftUI

/**
 * Search through everything, offline: a reference such as John 3:16, books, verses, hours and prayers, councils,
 * Fathers and articles, the Fathers' commentary and the saints. Filters narrow the results; the searches that led somewhere are kept (SearchScreen.kt).
 */
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var query = LaunchArguments.search
    @State private var kind: SearchKind = .all
    @State private var hits: [SearchHit] = []
    /** The words `hits` were found for; while a new search runs they are still those of the last one. */
    @State private var found = ""
    @State private var searching = false
    @State private var scope: BibleScope = .whole
    @State private var wholeWord = false

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                filters
                if searching {
                    ProgressView().progressViewStyle(.linear).tint(c.accent)
                        .padding(.horizontal, 20).padding(.bottom, 4)
                }
                if trimmed.count < 2 {
                    idle
                } else {
                    results
                }
            }
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(theme.t("tab_search"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { TabHeading(title: theme.t("tab_search")) }
        // Always shown, not only after pulling the list down.
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: theme.t("search_hint"))
        .autocorrectionDisabled()
        .task(id: "\(trimmed)|\(theme.language.rawValue)|\(model.tradition.rawValue)|\(scope)|\(wholeWord)") {
            let q = trimmed
            guard q.count >= 2 else { hits = []; found = ""; searching = false; return }
            searching = true
            // Let the user finish typing; a newer query cancels this one and takes over the progress bar.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let result = await SearchEngine.run(model.content, model.bible, query: q, language: theme.language,
                                                tradition: model.tradition, scope: scope, wholeWord: wholeWord)
            guard !Task.isCancelled else { return }
            hits = result
            found = q
            searching = false
        }
    }

    private var filters: some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(SearchKind.allCases.filter { k in
                            k == .all || hits.isEmpty || kind == k || hits.contains { $0.kind == k }
                        }, id: \.self) { k in
                            let selected = kind == k
                            let n = k == .all ? hits.count : hits.filter { $0.kind == k }.count
                            Button { withAnimation(.snappy) { kind = k } } label: {
                                Text(theme.t(k.labelKey) + (hits.isEmpty ? "" : " · \(n)")).textRole(theme.type.labelMedium)
                                    .foregroundStyle(selected ? c.onPrimary : c.ink)
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .agapeGlass(selected ? .prominent : .surface, in: Capsule(), interactive: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            .scrollClipDisabled()
            // Where in the Bible to look, and whether to match whole words only.
            if kind == .all || kind == .bible {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(BibleScope.allCases, id: \.self) { s in
                            ScopeChip(text: theme.t(s.labelKey), selected: scope == s) { scope = s }
                        }
                        ScopeChip(text: theme.t("search_whole_word"), selected: wholeWord) { wholeWord.toggle() }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 10)
                }
                .scrollClipDisabled()
            }
        }
    }

    @ViewBuilder
    private var idle: some View {
        let c = theme.colors
        let recent = model.settings.recentSearches
        if recent.isEmpty {
            Text(theme.t("search_empty_hint")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(24)
        } else {
            Kicker(theme.t("search_recent")).padding(.leading, 20).padding(.top, 8).padding(.bottom, 4)
            ForEach(recent, id: \.self) { r in
                SearchRow(title: r, subtitle: "", query: "", leading: "clock.arrow.circlepath") { query = r }
            }
        }
    }

    @ViewBuilder
    private var results: some View {
        let c = theme.colors
        let shown = hits.filter { kind == .all || $0.kind == kind }
        if shown.isEmpty && !searching && found == trimmed {
            Text(theme.t("search_none", trimmed)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(24)
        }
        ForEach(SearchKind.allCases.filter { k in k != .all && shown.contains { $0.kind == k } }, id: \.self) { k in
            let list = shown.filter { $0.kind == k }
            let limit = kind != .all ? list.count : k == .bible ? 12 : 6
            Kicker(theme.t(k.labelKey) + " · \(list.count)").padding(.leading, 20).padding(.top, 16).padding(.bottom, 2)
            ForEach(list.prefix(limit)) { hit in
                SearchRow(title: hit.title, subtitle: hit.subtitle, query: found, leading: nil) { go(hit.target) }
            }
            if list.count > limit {
                Button(theme.t("search_show_all", list.count)) { withAnimation(.snappy) { kind = k } }
                    .quietButton()
                    .padding(.horizontal, 20).padding(.vertical, 8)
            }
        }
    }

    private func go(_ target: SearchTarget) {
        model.settings.addRecentSearch(trimmed)
        switch target {
        case let .verse(book, chapter, verse): nav.open(.reader(book: book, chapter: chapter, verse: verse))
        case let .hour(id): nav.open(.hour(id))
        case let .prayer(id): nav.open(.prayerText(id))
        case .calendar: nav.tab = .calendar
        case let .plan(id): nav.open(.plan(id))
        case let .council(id): nav.open(.council(id))
        case let .father(id): nav.open(.father(id))
        case let .article(id): nav.open(.article(id))
        case let .struggle(id): nav.open(.struggle(id))
        }
    }
}

/** Where in the Bible to look: a quiet outlined chip (ScopeChip in SearchScreen.kt). */
private struct ScopeChip: View {
    @Environment(\.agape) private var theme
    let text: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            Text(text).textRole(theme.type.labelMedium).foregroundStyle(selected ? c.primary : c.inkMuted)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .overlay(Capsule().strokeBorder(selected ? c.primary : c.line, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/** A result: its title and a few lines of context, with the words searched for picked out in the app's own colour. */
private struct SearchRow: View {
    @Environment(\.agape) private var theme
    let title: String
    let subtitle: String
    let query: String
    let leading: String?
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            HStack(spacing: 12) {
                if let leading {
                    Image(systemName: leading).foregroundStyle(c.inkFaint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(marked(title, theme.type.titleSmall)).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                    if !subtitle.isEmpty {
                        Text(marked(subtitle, theme.type.bodySmall)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(3)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(c.inkFaint)
            }
            .padding(.horizontal, 20).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    private func marked(_ text: String, _ role: TextRole) -> AttributedString {
        var out = AttributedString(text)
        guard !query.isEmpty else { return out }
        var from = text.startIndex
        while let r = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
            if let a = Range(r, in: out) {
                out[a].foregroundColor = theme.colors.primary
                out[a].font = role.weight(600).font
            }
            from = r.upperBound
        }
        return out
    }
}
