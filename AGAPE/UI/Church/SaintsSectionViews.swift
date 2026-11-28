import SwiftUI

/** All saints of the Saints section by group, filterable by tradition; opens on the reader's own (SaintsScreens.kt). */
struct SaintsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    /** nil = all traditions. */
    @State private var filter: Tradition?
    @State private var chosen = false

    var body: some View {
        let c = theme.colors
        let shownFilter = chosen ? filter : model.tradition
        let saints = shownFilter.map { model.content.sectionSaints($0) } ?? model.content.sectionSaints
        let groups = Dictionary(grouping: saints, by: \.group)
        ChurchPage(title: theme.t("church_saints")) {
            Text(theme.t("church_saints")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
            Text(theme.t("saints_intro")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ChoicePill(text: theme.t("saints_filter_all"), selected: shownFilter == nil) { choose(nil) }
                    ForEach(Tradition.allCases) { t in
                        ChoicePill(text: theme.t(Self.shortKey(t)), selected: shownFilter == t) { choose(t) }
                    }
                }
                .padding(.vertical, 4)
            }
            Text(theme.t("saints_count_shown", saints.count)).textRole(theme.type.labelMedium).foregroundStyle(c.inkFaint)
            ForEach(SectionSaint.groupOrder.filter { groups[$0] != nil }, id: \.self) { group in
                let members = groups[group] ?? []
                Kicker(theme.t(members[0].groupKey)).padding(.top, 14)
                LazyVStack(spacing: 8) {
                    ForEach(members) { saint in row(saint, shownFilter) }
                }
            }
        }
    }

    private func choose(_ t: Tradition?) {
        withAnimation(.easeInOut(duration: 0.2)) { filter = t; chosen = true }
    }

    static func shortKey(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: "saints_filter_eo"
        case .orientalOrthodox: "saints_filter_oo"
        case .catholic: "saints_filter_ca"
        }
    }

    private func row(_ saint: SectionSaint, _ filter: Tradition?) -> some View {
        let c = theme.colors
        let lang = theme.language
        let feast = saint.feasts.first { $0.tradition == filter } ?? saint.feasts.first
        let names = saint.traditions.map { theme.t(Self.shortKey($0)) }.joined(separator: " · ")
        return AgapeCard(padding: 14, action: { nav.open(.saint(saint.id)) }) {
            HStack(spacing: 14) {
                Monogram(name: saint.name[lang])
                VStack(alignment: .leading, spacing: 2) {
                    Text(saint.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink).multilineTextAlignment(.leading)
                    Text(saint.title[lang]).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                    Text([feast?.date[lang], names].compactMap { $0 }.joined(separator: "  ·  "))
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/** One saint: the feast days per tradition, the life, patronage, a note, and the sources the dates were checked in. */
struct SaintView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.openURL) private var openURL
    let saintId: String

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let saint = model.content.sectionSaint(saintId) {
            ChurchPage(title: saint.name[lang]) {
                VStack(spacing: 4) {
                    Monogram(name: saint.name[lang], size: 84)
                    Text(saint.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.ink).padding(.top, 10)
                    Text(saint.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.accentText)
                    if let lived = saint.lived?[lang], !lived.isEmpty {
                        Text(lived).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 8)

                TitledCard(title: theme.t("saints_feasts")) {
                    ForEach(Tradition.allCases) { t in
                        let feasts = saint.feasts.filter { $0.tradition == t }
                        if !feasts.isEmpty {
                            Text(theme.t(t.nameKey)).textRole(theme.type.labelLarge).foregroundStyle(c.primary).padding(.top, 6)
                            ForEach(Array(feasts.enumerated()), id: \.offset) { _, f in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.date[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                    if let name = f.name?[lang], !name.isEmpty {
                                        Text(name).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                                    }
                                    if let note = f.note?[lang], !note.isEmpty {
                                        Text(note).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                                    }
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                if let fatherId = saint.father, let father = model.content.father(fatherId) {
                    AgapeCard(action: { nav.open(.father(fatherId)) }, tonal: true) {
                        Kicker(theme.t("saints_also_father")).padding(.bottom, 8)
                        Text(theme.t("saints_open_father", father.name[lang])).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                    }
                }

                TitledCard(title: theme.t("saints_life")) {
                    ForEach(Array(TextBlocks.split(saint.bio[lang]).enumerated()), id: \.offset) { _, block in
                        Paragraph(text: block.text)
                    }
                }
                if let patronage = saint.patronage?[lang], !patronage.isEmpty {
                    TitledCard(title: theme.t("saints_patronage")) {
                        Text(patronage).textRole(theme.type.bodyLarge).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let note = saint.note?[lang], !note.isEmpty {
                    TitledCard(title: theme.t("saints_note"), tonal: true) {
                        Text(note).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }

                Kicker(theme.t("saints_sources")).padding(.top, 10)
                ForEach(saint.sources, id: \.self) { source in
                    Button {
                        if let url = URL(string: source.url) { openURL(url) }
                    } label: {
                        Text(source.name).textRole(theme.type.bodySmall).foregroundStyle(c.primary).multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 2)
                }
            }
        }
    }
}
