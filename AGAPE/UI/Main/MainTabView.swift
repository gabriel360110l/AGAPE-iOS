import SwiftUI

/**
 * The five places of a day: Home · Bible · Prayer · Calendar · Search, with Prayer in the middle as on Android. On iOS 26 the tab bar is the
 * system's Liquid Glass bar, floating over the page and shrinking while you read; Search sits apart as the search tab.
 * Profile and settings open from the gear on Home.
 */
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        @Bindable var nav = model.nav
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
        // Every page opened or closed is written down, so the next launch opens here again.
        .onChange(of: nav.place) { _, place in model.places.save(place) }
        .onOpenURL { open($0) }
        .onChange(of: model.pendingLink, initial: true) { _, link in
            if let link { open(link); model.pendingLink = nil }
        }
        .onAppear {
            guard let link = LaunchArguments.openLink else { return }
            if LaunchArguments.openLinkDelay == 0 { return open(link) }
            Task {
                try? await Task.sleep(for: .seconds(LaunchArguments.openLinkDelay))
                open(link)
            }
        }
        // A plan paused for another, finished or stopped takes its daily reminder with it.
        .onChange(of: model.progress.plans) { _, _ in
            Reminders.syncPlanReminder(settings: model.settings, content: model.content)
        }
    }

    /** A link from a reminder, a widget or another app goes before the pages that were open last time. */
    private func open(_ link: URL) {
        model.nav.handle(link)
        model.placed = true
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
                    case let .reader(book, chapter, verse, at):
                        ReaderView(book: book, chapter: chapter, focusVerse: verse, at: at)
                    case let .hour(id):
                        // The Catholic prayer book's Rosary opens bead by bead instead of as plain text.
                        Group { if id == RosaryView.id { RosaryView() } else { HourView(hourId: id) } }.prayerPage()
                    case .chotki:
                        ChotkiView().prayerPage()
                    case .fasting:
                        FastingView()
                    case .prayerDay:
                        ReminderSettingsView()
                    case .intentions:
                        IntentionsView()
                    case .struggles:
                        StrugglesView()
                    case let .struggle(id):
                        StruggleView(struggleId: id)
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
                        PrayerTextView(prayerId: id).prayerPage()
                    case .plans:
                        PlansView()
                    case let .plan(id):
                        PlanView(planId: id)
                    case let .planDay(plan, day):
                        PlanDayView(planId: plan, day: day)
                    case let .quiz(key, title, plan, day):
                        QuizView(quizKey: key, title: title, planId: plan, day: day)
                    case let .verseDay(date, pick):
                        VerseDayView(date: date, pick: pick)
                    case .verseArchive:
                        VerseArchiveView()
                    }
                }
        }
    }
}

extension View {
    /** A page without the tab bar: a chapter, a prayer, an article. */
    func hidesTabBar() -> some View { modifier(HiddenTabBar()) }
}

/**
 * Hidden only once the first screen is whole and no opening covers it. A page opened together with the app (reopened, or
 * from a reminder or a link) that hides the tab bar at once gets it back a moment later, and it would then stay over the
 * page.
 */
private struct HiddenTabBar: ViewModifier {
    @Environment(\.openingDone) private var openingDone
    func body(content: Content) -> some View { content.toolbar(openingDone ? .hidden : .automatic, for: .tabBar) }
}

private extension View {
    /** A page to pray from: the page's own colour, or real black when asked for. */
    func prayerPage() -> some View {
        modifier(PrayerGround()).prayerBlack()
    }
}

private struct PrayerGround: ViewModifier {
    @Environment(\.agape) private var theme
    func body(content: Content) -> some View { content.background(theme.colors.background.ignoresSafeArea()) }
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
     * With Liquid Glass switched off in Settings the bar is a solid strip of the page's own surface.
     */
    func translucentTabBar() -> some View {
        modifier(TabBarSurface())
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

private struct TabBarSurface: ViewModifier {
    @Environment(\.agape) private var theme

    func body(content: Content) -> some View {
        if !theme.glass {
            content
                .toolbarBackground(theme.colors.surface, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        } else if #available(iOS 26.0, *) {
            content
        } else {
            content
                .toolbarBackground(.ultraThinMaterial, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }
}
