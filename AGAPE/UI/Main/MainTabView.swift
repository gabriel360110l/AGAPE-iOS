import SwiftUI

/**
 * The five places of a day: Home · Bible · Prayer · Calendar · Search, with Prayer in the middle as on Android. On iOS 26 the tab bar is the
 * system's Liquid Glass bar, floating over the page and shrinking while you read; Search sits apart as the search tab.
 * Profile and settings open from the gear on Home.
 */
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @State private var nav = Navigation()

    var body: some View {
        TabView(selection: $nav.tab) {
            Tab(theme.t("tab_home"), systemImage: "house", value: AppTab.home) {
                TabStack(path: $nav.home) { HomeView() }
            }
            Tab(theme.t("tab_bible"), systemImage: "book", value: AppTab.bible) {
                TabStack(path: $nav.bible) { BibleView() }
            }
            Tab(theme.t("tab_prayer"), systemImage: "flame", value: AppTab.prayer) {
                TabStack(path: $nav.prayer) { PrayerView() }
            }
            Tab(theme.t("calendar_title"), systemImage: "calendar", value: AppTab.calendar) {
                TabStack(path: $nav.calendar) { CalendarView() }
            }
            Tab(theme.t("tab_search"), systemImage: "magnifyingglass", value: AppTab.search, role: .search) {
                TabStack(path: $nav.search) { SearchView() }
            }
        }
        .minimizingTabBarOnScroll()
        .overlay {
            if let stop = TourStop(nav.tab), !model.settings.tourSeen.contains(stop.rawValue) {
                TourOverlay(stop: stop).id(stop)
            }
        }
        .environment(nav)
        .onOpenURL { nav.handle($0) }
        .onChange(of: model.pendingLink) { _, link in
            if let link { nav.handle(link); model.pendingLink = nil }
        }
        .onAppear {
            if let link = model.pendingLink { nav.handle(link); model.pendingLink = nil }
        }
        // A link given at launch (-agape_open_link agape://journey, optionally after -agape_open_link_delay seconds), so
        // the CI screenshots open a screen without the system's "Open in AGAPE?" question.
        .task {
            let args = UserDefaults(suiteName: UserDefaults.argumentDomain)
            guard let text = args?.string(forKey: "agape_open_link"), let url = URL(string: text) else { return }
            let delay = args?.double(forKey: "agape_open_link_delay") ?? 0
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            nav.handle(url)
        }
        // A plan paused for another, finished or stopped takes its daily reminder with it.
        .onChange(of: model.progress.plans) { _, _ in
            Reminders.syncPlanReminder(settings: model.settings, content: model.content)
        }
    }
}

/** One tab's navigation stack over the ambient background, with the shared destinations. */
private struct TabStack<Root: View>: View {
    @Binding var path: [Route]
    @ViewBuilder var root: Root

    var body: some View {
        NavigationStack(path: $path) {
            root
                .background(AmbientBackground())
                // A soft veil under the floating tab bar, so cards scrolling beneath it (a saint's life, the last
                // books) fade out instead of showing through the bar's labels (MainShell.kt).
                .overlay(alignment: .bottom) { TabBarVeil() }
                .translucentTabBar()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case let .reader(book, chapter, verse):
                        ReaderView(book: book, chapter: chapter, focusVerse: verse)
                    case let .hour(id):
                        // The Catholic prayer book's Rosary opens bead by bead instead of as plain text.
                        Group { if id == RosaryView.id { RosaryView() } else { HourView(hourId: id) } }.prayerBlack()
                    case .chotki:
                        ChotkiView().prayerBlack()
                    case .fasting:
                        FastingView()
                    case .prayerDay:
                        ReminderSettingsView()
                    case .intentions:
                        IntentionsView()
                    case let .article(id):
                        ArticleView(articleId: id)
                    case .councils:
                        CouncilsView()
                    case let .council(id):
                        CouncilView(councilId: id)
                    case .fathers:
                        FathersView()
                    case let .father(id):
                        FatherView(fatherId: id)
                    case .leaders:
                        LeadersView()
                    case .saints:
                        SaintsView()
                    case let .saint(id):
                        SaintView(saintId: id)
                    case let .prayerText(id):
                        PrayerTextView(prayerId: id).prayerBlack()
                    case .plans:
                        PlansView()
                    case let .plan(id):
                        PlanView(planId: id)
                    case let .planDay(plan, day):
                        PlanDayView(planId: plan, day: day)
                    case let .quiz(key, title, plan, day):
                        QuizView(quizKey: key, title: title, planId: plan, day: day)
                    case .journey:
                        JourneyHome()
                    case .journeyMap:
                        JourneyView()
                    case let .journeyCards(open, back):
                        CardsScreen(openId: open, openBack: back)
                    case let .journeyLevel(id, review):
                        LevelView(levelId: id, review: review)
                    }
                }
        }
    }
}

/** The fade of the page's background colour behind the tab bar; it lets every touch through. */
private struct TabBarVeil: View {
    @Environment(\.agape) private var theme

    var body: some View {
        let bg = theme.colors.background
        LinearGradient(stops: [.init(color: bg.opacity(0), location: 0), .init(color: bg.opacity(0.88), location: 0.55),
                               .init(color: bg.opacity(0.96), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 44)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private extension View {
    /**
     * Before iOS 26: the tab bar is a thin frosted strip that stays see-through all the time, so the page keeps running
     * beneath it (as the see-through bar on Android). iOS 26 has its own Liquid Glass bar, which is left as it is.
     */
    @ViewBuilder
    func translucentTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            toolbarBackground(.ultraThinMaterial, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }

    /** iOS 26: the glass tab bar folds down to a small pill while scrolling, giving the page the room. */
    @ViewBuilder
    func minimizingTabBarOnScroll() -> some View {
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
