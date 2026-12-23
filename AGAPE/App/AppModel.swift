import Foundation
import Observation

/** The app's long-lived objects, the counterpart of the Android AppContainer. Shared through the environment. */
@MainActor
@Observable
final class AppModel {
    let settings: SettingsStore
    let progress: ProgressStore
    let auth: AuthStore
    /** Keeps progress in the Supabase account. */
    let sync: SyncService
    /** Signing out and deleting the account. */
    let accountExit: AccountExit
    /** The style shown while choosing one in onboarding, before it is saved. */
    var previewStyle: VisualStyle?
    /** A deep link from a tapped notification, picked up by the tabs. */
    var pendingLink: URL?
    /** A church chosen in Settings, waiting for its transition to cover the screen before the app switches. */
    var switchingTo: Tradition?
    let content: ContentRepository
    let bible = BibleRepository()
    let saints: SaintsRepository
    /** The verses of the day kept with a heart, on this phone only. */
    let verseLikes = VerseLikes()
    /** The open pages, starting where the app was closed. */
    let nav: Navigation
    let places: LastPlaceStore
    /** The page reopened at the start stands as it was left: a chapter first has to be read and scrolled to its place. */
    var placed: Bool
    /** Home has everything it shows on opening; the logo at the start waits for this (RootView). */
    private(set) var homeReady = false
    private var homeDays: [HomeKey: HomeDay] = [:]
    /** Two callers may ask for the same day at the same moment: the work is done once. */
    @ObservationIgnored private var homeWork: [HomeKey: Task<HomeDay, Never>] = [:]

    private struct HomeKey: Hashable {
        let tradition: Tradition
        let language: AppLanguage
        let date: CivilDate
    }

    /** Everything is kept in the phone's own places; a test brings others. */
    init(defaults: UserDefaults = .standard, progress: ProgressStore = ProgressStore(), auth: AuthStore? = nil) {
        // Built as locals first, so nothing reads `self` before every stored property is set.
        let content = ContentRepository()
        let settings = SettingsStore(defaults: defaults)
        let auth = auth ?? AuthStore()
        let store = SupabaseConfig.current.map { SupabaseSnapshotStore(config: $0, auth: auth) }
        let sync = SyncService(store: store, progress: progress) { auth.state.syncedUserId }
        let places = LastPlaceStore(defaults: defaults)
        let place = places.restore()
        self.content = content
        self.progress = progress
        self.settings = settings
        self.auth = auth
        self.sync = sync
        self.places = places
        nav = Navigation(place)
        placed = if case .reader = place?.pages.last { false } else { true }
        saints = SaintsRepository(content: content)
        accountExit = AccountExit(push: { await sync.push() }, endSession: { await auth.signOut() },
                                  deleteAccount: { try await auth.deleteAccount() }) {
            sync.forget()
            progress.clear()
            settings.clearPersonal()
        }
    }

    /** What Home needs at the start, made ready behind the logo: the progress, the day and the plan being followed. */
    func prepareHome() async {
        async let readProgress: Void = progress.load()
        if let tradition = settings.tradition {
            await loadHome(tradition, settings.language, CivilDate())
            await readProgress
            if let active = progress.activePlan {
                let content = self.content, language = settings.language
                await Task.detached(priority: .userInitiated) {
                    if let plan = content.plan(active.planId) { _ = content.planDays(plan, tradition, language) }
                }.value
            }
        }
        await readProgress
        homeReady = true
    }

    /** What Home shows on `date`, for the chosen Church and language; nil until it has been prepared. */
    func homeDay(_ date: CivilDate) -> HomeDay? { homeDays[HomeKey(tradition: tradition, language: language, date: date)] }

    /**
     * Prepares Home for one Church, language and day off the main thread, and keeps it, so Home draws everything at once,
     * also after a switch of Church (HomeRepository on Android).
     */
    func loadHome(_ tradition: Tradition, _ language: AppLanguage, _ date: CivilDate) async {
        let key = HomeKey(tradition: tradition, language: language, date: date)
        guard homeDays[key] == nil else { return }
        let content = self.content, saints = self.saints, bible = self.bible
        let work = homeWork[key] ?? Task.detached(priority: .userInitiated) {
            await HomeDay.prepare(tradition, language, date, content: content, saints: saints, bible: bible)
        }
        homeWork[key] = work
        homeDays[key] = await work.value
        homeWork[key] = nil
    }

    var tradition: Tradition { settings.currentTradition }
    var language: AppLanguage { settings.language }
}
