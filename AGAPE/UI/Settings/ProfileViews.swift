import SwiftUI

/** The medals, each with its target, measured from the progress store (Achievement in Progress.kt). */
enum Achievement: CaseIterable, Identifiable {
    case firstChapter, tenChapters, hundredChapters, streak7, streak30, firstHour, fortyHours, firstQuiz, firstPlan
    case councils, tenSaved

    var id: Self { self }

    var target: Int {
        switch self {
        case .firstChapter, .firstHour, .firstQuiz, .firstPlan, .councils: 1
        case .tenChapters, .tenSaved: 10
        case .hundredChapters: 100
        case .streak7: 7
        case .streak30: 30
        case .fortyHours: 40
        }
    }

    var titleKey: String {
        switch self {
        case .firstChapter: "ach_first_chapter"
        case .tenChapters: "ach_ten_chapters"
        case .hundredChapters: "ach_hundred_chapters"
        case .streak7: "ach_streak_7"
        case .streak30: "ach_streak_30"
        case .firstHour: "ach_first_hour"
        case .fortyHours: "ach_forty_hours"
        case .firstQuiz: "ach_first_quiz"
        case .firstPlan: "ach_first_plan"
        case .councils: "ach_councils"
        case .tenSaved: "ach_ten_saved"
        }
    }

    func measure(_ p: ProgressStore) -> Int {
        switch self {
        case .firstChapter, .tenChapters, .hundredChapters: p.chaptersRead
        case .streak7, .streak30: p.longestStreak
        case .firstHour, .fortyHours: p.hoursPrayed
        case .firstQuiz: p.quizzesPassed
        case .firstPlan: p.plansCompleted
        case .councils: p.councilPlanCompleted ? 1 : 0
        case .tenSaved: p.savedCount
        }
    }

    func progress(_ p: ProgressStore) -> Int { min(measure(p), target) }
    func earned(_ p: ProgressStore) -> Bool { measure(p) >= target }

    static func earnedCount(_ p: ProgressStore) -> Int { allCases.filter { $0.earned(p) }.count }
}

/** Every medal: earned ones in gold, the rest quieter with how far along they are. */
struct AchievementsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let p = model.progress
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(Achievement.allCases) { a in
                    let earned = a.earned(p)
                    AgapeCard(tonal: !earned) {
                        HStack(spacing: 14) {
                            Image(systemName: earned ? "trophy.fill" : "trophy")
                                .font(.system(size: 26)).foregroundStyle(earned ? c.accent : c.inkFaint)
                                .frame(width: 36)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(theme.t(a.titleKey)).textRole(theme.type.titleMedium).foregroundStyle(earned ? c.ink : c.inkMuted)
                                ProgressLine(value: Double(a.progress(p)) / Double(a.target))
                                Text("\(a.progress(p)) / \(a.target)").textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
        }
        .background(AmbientBackground())
        .navigationTitle(theme.t("me_achievements"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/** What was done, day by day, newest first. */
struct ActivityView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    private struct DayGroup: Identifiable {
        let id: Int
        let items: [ProgressStore.Activity]
    }

    var body: some View {
        let c = theme.colors
        let groups = Dictionary(grouping: model.progress.activity, by: \.day)
            .map { DayGroup(id: $0.key, items: $0.value) }
            .sorted { $0.id > $1.id }
        List {
            if groups.isEmpty {
                EmptyNote(title: theme.t("activity_empty_title"), text: theme.t("activity_empty_text"))
                    .listRowBackground(Color.clear)
            }
            ForEach(groups) { group in
                Section {
                    ForEach(group.items, id: \.self) { a in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.title).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                            Text(theme.t(Self.labelKey(a.type))).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
                        }
                    }
                } header: {
                    Text(dayTitle(group.id))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AmbientBackground())
        .navigationTitle(theme.t("me_activity"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /** Days are counted in UTC since 1970 (Streaks.dayNumber), so they are formatted in UTC too. */
    private func dayTitle(_ day: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: theme.language == .dutch ? "nl_NL" : "en_GB")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateStyle = .full
        return f.string(from: Date(timeIntervalSince1970: Double(day) * 86_400))
    }

    static func labelKey(_ type: ProgressStore.ActivityType) -> String {
        switch type {
        case .readChapter: "activity_read"
        case .prayedHour: "activity_prayed_hour"
        case .prayed: "activity_prayed"
        case .quizPassed: "activity_quiz"
        case .planDay: "activity_plan_day"
        case .highlight: "activity_highlight"
        case .bookmark: "activity_bookmark"
        case .note: "activity_note"
        }
    }
}

/** Everything kept: bookmarks, highlights, notes, favourite prayers and plans. A row opens where it belongs. */
struct SavedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    /** Closes the profile and opens the page on the current tab. */
    let open: (Route) -> Void

    private enum Tab: CaseIterable {
        case bookmarks, highlights, notes, prayers, plans

        var key: String {
            switch self {
            case .bookmarks: "saved_bookmarks"
            case .highlights: "saved_highlights"
            case .notes: "saved_notes"
            case .prayers: "saved_prayers"
            case .plans: "saved_plans"
            }
        }
    }

    @State private var tab = Tab.bookmarks

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Tab.allCases, id: \.self) { t in
                            ChoicePill(text: theme.t(t.key), selected: tab == t) { tab = t }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
            }
            Section { rows }
        }
        .scrollContentBackground(.hidden)
        .background(AmbientBackground())
        .navigationTitle(theme.t("me_saved"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func label(_ book: String, _ chapter: Int, _ verse: Int) -> String {
        model.content.passageLabel(Passage(book, chapter, verse), theme.language)
    }

    private var empty: some View {
        EmptyNote(title: theme.t("saved_empty_title"), text: theme.t("saved_empty_text")).listRowBackground(Color.clear)
    }

    @ViewBuilder private var rows: some View {
        let c = theme.colors
        let p = model.progress
        let lang = theme.language
        switch tab {
        case .bookmarks:
            if p.bookmarks.isEmpty { empty }
            ForEach(p.bookmarks, id: \.self) { b in
                row(label(b.book, b.chapter, b.verse)) { open(.reader(book: b.book, chapter: b.chapter, verse: b.verse)) }
            }
        case .highlights:
            if p.highlights.isEmpty { empty }
            ForEach(p.highlights, id: \.self) { h in
                row(label(h.book, h.chapter, h.verse),
                    leading: c.highlights.indices.contains(h.color) ? c.highlights[h.color] : c.accent) {
                    open(.reader(book: h.book, chapter: h.chapter, verse: h.verse))
                }
            }
        case .notes:
            if p.notes.isEmpty { empty }
            ForEach(p.notes, id: \.self) { n in
                if n.book.hasPrefix(ProgressStore.planNotePrefix) {
                    // A reflection written on a reading plan day.
                    let planId = String(n.book.dropFirst(ProgressStore.planNotePrefix.count))
                    let planTitle = model.content.plan(planId)?.title[lang] ?? planId
                    row(theme.t("note_plan_day", planTitle, n.chapter), subtitle: n.text) { open(.planDay(plan: planId, day: n.chapter)) }
                } else {
                    row(label(n.book, n.chapter, n.verse), subtitle: n.text) { open(.reader(book: n.book, chapter: n.chapter, verse: n.verse)) }
                }
            }
        case .prayers:
            let items = favoriteItems
            if items.isEmpty { empty }
            ForEach(items, id: \.id) { item in
                row(item.title) { open(item.route) }
            }
        case .plans:
            let plans = p.plans.compactMap { pp in
                model.content.plan(pp.planId).map { SavedPlan(id: pp.planId, title: $0.title[lang], active: pp.active) }
            }
            if plans.isEmpty { empty }
            ForEach(plans) { plan in
                row(plan.title, subtitle: theme.t(plan.active ? "plans_active" : "plan_finished")) { open(.plan(plan.id)) }
            }
        }
    }

    private struct SavedPlan: Identifiable {
        let id: String
        let title: String
        let active: Bool
    }

    private struct Favorite {
        let id: String
        let title: String
        let route: Route
    }

    /** `hour:<id>` from the tradition's prayer book, `prayer:<id>` from the prayer list. */
    private var favoriteItems: [Favorite] {
        let lang = theme.language
        return model.progress.favorites.compactMap { fav in
            let parts = fav.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            if parts[0] == "hour" {
                guard let hour = model.content.prayerEntry(model.tradition, parts[1]) else { return nil }
                return Favorite(id: fav, title: hour.name[lang], route: .hour(parts[1]))
            }
            guard let prayer = model.content.prayer(parts[1]) else { return nil }
            return Favorite(id: fav, title: prayer.title[lang], route: .prayerText(parts[1]))
        }
    }

    private func row(_ title: String, subtitle: String? = nil, leading: Color? = nil, action: @escaping () -> Void) -> some View {
        let c = theme.colors
        return Button(action: action) {
            HStack(spacing: 12) {
                if let leading { Circle().fill(leading).frame(width: 14, height: 14) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(c.inkFaint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/** Answers to the common questions. */
struct HelpView: View {
    @Environment(\.agape) private var theme
    @State private var openDoc: String?
    private struct LegalDoc: Identifiable { let id: String }

    private static let faq = ["offline", "translation", "quiz", "notifications", "church"]

    var body: some View {
        let c = theme.colors
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(Self.faq, id: \.self) { topic in
                    AgapeCard {
                        Text(theme.t("help_q_\(topic)")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                        Text(theme.t("help_a_\(topic)")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                    }
                }
                if let contact = Support.mail(subject: "AGAPE (iOS \(Support.version))") {
                    Link(destination: contact) {
                        Label(theme.t("help_contact"), systemImage: "envelope")
                            .textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            .padding(.vertical, 12)
                    }
                }
                FlowLayout(spacing: 20) {
                    Button(theme.t("legal_terms")) { openDoc = "terms" }
                    Button(theme.t("legal_fonts")) { openDoc = "fonts" }
                    Button(theme.t("legal_privacy")) { openDoc = "privacy" }
                    Button(theme.t("legal_credits")) { openDoc = "credits" }
                }
                .textRole(theme.type.labelMedium).tint(c.inkMuted)
            }
            .padding(16)
        }
        .background(AmbientBackground())
        .navigationTitle(theme.t("me_help"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(get: { openDoc.map(LegalDoc.init) }, set: { openDoc = $0?.id })) { LegalSheet(doc: $0.id) }
    }
}

/** Where questions and feedback go: the same address as the Android app (BuildConfig.SUPPORT_EMAIL). */
enum Support {
    static let email = "gabriel360110l@gmail.com"

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    static func mail(subject: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = email
        parts.queryItems = [URLQueryItem(name: "subject", value: subject)]
        return parts.url
    }
}

/** A quiet message where a list is still empty. */
struct EmptyNote: View {
    @Environment(\.agape) private var theme
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Ornament(width: 60)
            Text(title).textRole(theme.type.titleMedium).foregroundStyle(theme.colors.ink)
            Text(text).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}
