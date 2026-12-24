import SwiftUI

/**
 * The five places of a day: Home · Bible · Prayer · Calendar · Search, with Prayer in the middle. On iOS 26 the tab bar is
 * the system's Liquid Glass bar, floating over the page and shrinking while you read; Search sits apart as the search tab.
 * Its icons and its colour are those of Android's bar, and so of the bar the reader draws itself. Profile and settings open
 * from the gear on Home.
 */
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @State private var iconsSet = MainTabView.iconsAreRightAtOnce

    var body: some View {
        @Bindable var nav = model.nav
        TabView(selection: $nav.tab) {
            Tab(value: AppTab.home) {
                TabStack(path: $nav.home) { HomeView() }
            } label: {
                label(.home, "tab_home", "house")
            }
            Tab(value: AppTab.bible) {
                TabStack(path: $nav.bible) { BibleView() }
            } label: {
                label(.bible, "tab_bible", "book")
            }
            Tab(value: AppTab.prayer) {
                TabStack(path: $nav.prayer, veilsClock: true) { PrayerView() }
            } label: {
                label(.prayer, "tab_prayer", "flame")
            }
            Tab(value: AppTab.calendar) {
                TabStack(path: $nav.calendar, veilsClock: true) { CalendarView() }
            } label: {
                label(.calendar, "calendar_title", "calendar")
            }
            Tab(value: AppTab.search, role: .search) {
                TabStack(path: $nav.search) { SearchView() }
            } label: {
                label(.search, "tab_search", "magnifyingglass")
            }
        }
        .tint(theme.colors.accentText)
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
        .task {
            guard !iconsSet else { return }
            try? await Task.sleep(for: .milliseconds(50))
            iconsSet = true
        }
        // A plan paused for another, finished or stopped takes its daily reminder with it.
        .onChange(of: model.progress.plans) { _, _ in
            Reminders.syncPlanReminder(settings: model.settings, content: model.content)
        }
    }

    /** An outline, filled for the tab that is open; left to itself, the system fills the icon of every tab. */
    private func label(_ tab: AppTab, _ key: String, _ icon: String) -> some View {
        Label(theme.t(key), systemImage: icon)
            .environment(\.symbolVariants, model.nav.tab == tab || !iconsSet ? .fill : .none)
    }

    /** iOS 27 fills every icon of a new tab bar all the same, until something about them changes: so there they change once. */
    private static var iconsAreRightAtOnce: Bool {
        if #available(iOS 27.0, *) { false } else { true }
    }

    /** A link from a reminder, a widget or another app goes before the pages that were open last time. */
    private func open(_ link: URL) {
        model.nav.handle(link)
        model.placed = true
    }
}

/** One tab's navigation stack over the ambient background, with the shared destinations. */
private struct TabStack<Root: View>: View {
    @Environment(\.agape) private var theme
    @Environment(\.openingDone) private var openingDone
    @Environment(\.accessibilityReduceTransparency) private var solidBars
    @Binding var path: [Route]
    /** For a tab that scrolls up behind the clock. Home sees to that itself; the Bible and Search have a header there. */
    var veilsClock = false
    @ViewBuilder var root: Root

    /** Stays true when the opening is played again from Settings, so the open pages stay as well. */
    @State private var begun = false

    /** Where a strip of the tab bar would stay behind, a page is only opened once the app stands there (TabBarStrip). */
    private var pages: Binding<[Route]> { TabBarStrip.stays(solidBars) && !begun ? .constant([]) : $path }

    var body: some View {
        NavigationStack(path: pages) {
            root
                .background(AmbientBackground())
                .overlay { if veilsClock { TopVeil.clock } }
                .tabBarVeil()
                .translucentTabBar()
                .softTopEdge()
                // Every page stands on the same background as the tabs; some lay their own colour over it.
                .navigationDestination(for: Route.self) { route in
                    page(route).glowGround().tabBarVeil().softTopEdge()
                }
        }
        // The gold is for the names of the tabs only.
        .tint(theme.colors.primary)
        .onChange(of: openingDone, initial: true) { _, done in if done { begun = true } }
    }

    @ViewBuilder private func page(_ route: Route) -> some View {
        switch route {
        case let .reader(book, chapter, verse, at):
            ReaderView(book: book, chapter: chapter, focusVerse: verse, at: at)
        case let .meaning(book, chapter, part):
            ChapterMeaningView(book: book, chapter: chapter, start: part)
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
    @Environment(\.accessibilityReduceTransparency) private var solidBars

    func body(content: Content) -> some View {
        let strip = TabBarStrip.stays(solidBars)
        content.toolbar(openingDone || strip ? .hidden : .automatic, for: .tabBar)
            .background { if strip { TabBarStrip() } }
            .preference(key: NoTabBarKey.self, value: true)
    }
}

/**
 * iOS 26 with "Reduce Transparency" switched on: the tab bar goes, but its solid strip stays lying over the foot of the
 * page and takes every tap there (Apple's FB22913365, solved in iOS 27). It goes too once the tabs are told again that
 * their bar is hidden, but only on a page that was opened from another: on one that came in together with the app it
 * stayed whatever the tabs were told. So with this setting the pages that were open come back a moment later (TabStack).
 */
struct TabBarStrip: UIViewControllerRepresentable {
    static func stays(_ solidBars: Bool) -> Bool {
        if #available(iOS 27.0, *) { return false }
        if #available(iOS 26.0, *) { return solidBars }
        return false
    }

    func makeUIViewController(context: Context) -> Remover { Remover() }
    func updateUIViewController(_ remover: Remover, context: Context) {}

    /** Only as the page comes in, so that the bar can come back when it is left. */
    final class Remover: UIViewController {
        private var again: Task<Void, Never>?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            tell()
        }

        /** SwiftUI hides the bar in its own time and nothing says when it is done, so the tabs are told a few times. */
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            tell()
            again = Task { [weak self] in
                for wait in [100, 300, 600, 1000] {
                    do { try await Task.sleep(for: .milliseconds(wait)) } catch { return }
                    self?.tell()
                }
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            again?.cancel()
        }

        private func tell() { tabBarController?.setTabBarHidden(true, animated: false) }
    }
}

/** Set by a page without the tab bar, which then needs no veil at its foot. */
private struct NoTabBarKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private extension View {
    /** A page to pray from: the page's own colour, or real black when asked for. */
    func prayerPage() -> some View {
        plainGround().prayerBlack()
    }
}

/**
 * The veil under the tab bar. The system lets a page fade under its glass bar too, but on iOS 27 so little that words
 * ran on through the names of the tabs. With Liquid Glass off the bar stands on the plain colour of the page: the
 * system's own bar stays see-through, whatever background it is given.
 */
private struct TabBarVeil: View {
    @Environment(\.agape) private var theme

    var body: some View {
        BottomVeil(reach: theme.glass ? 36 : 24, half: theme.glass ? 0.5 : 0.6)
    }
}

extension View {
    /** Fades the page out under the tab bar, on every page that has one. */
    func tabBarVeil() -> some View {
        hardFootEdge().overlayPreferenceValue(NoTabBarKey.self) { hidden in if !hidden { TabBarVeil() } }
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
