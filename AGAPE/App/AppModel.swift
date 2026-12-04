import Foundation
import Observation

/** The app's long-lived objects, the counterpart of the Android AppContainer. Shared through the environment. */
@MainActor
@Observable
final class AppModel {
    let settings = SettingsStore()
    let progress: ProgressStore
    let auth: AuthStore
    /** Keeps progress in the Supabase account. */
    let sync: SyncService
    /** The style shown while choosing one in onboarding, before it is saved. */
    var previewStyle: VisualStyle?
    /** A deep link from a tapped notification, picked up by the tabs. */
    var pendingLink: URL?
    /** A church chosen in Settings, waiting for its transition to cover the screen before the app switches. */
    var switchingTo: Tradition?
    let content: ContentRepository
    let bible = BibleRepository()
    let saints: SaintsRepository
    /** The Bible Journey: stars, hearts, talents and the review box (Data/Game). */
    let game = GameStore()

    init() {
        // Built as locals first, so nothing reads `self` before every stored property is set.
        let content = ContentRepository()
        let progress = ProgressStore()
        let auth = AuthStore()
        self.content = content
        self.progress = progress
        self.auth = auth
        saints = SaintsRepository(content: content)
        sync = SyncService(auth: auth, progress: progress)
    }

    /**
     * What Home needs, read off the main thread while the opening plays: the progress, the chosen Church's prayer
     * book (the other two are only read when switching) and today's saints. Nothing here blocks a frame.
     */
    func warmUp() async {
        let tradition = settings.currentTradition, lang = settings.language
        let saints = self.saints, content = self.content, progress = self.progress
        async let readProgress: Void = progress.load()
        async let readBook: Void = content.preloadPrayerBook(tradition)
        async let readSaints: Void = Task.detached(priority: .utility) { _ = saints.forDate(tradition, lang, CivilDate()) }.value
        _ = await (readProgress, readBook, readSaints)
    }

    /**
     * What a Church switch needs before the new Church shows, read off the main thread: its prayer book (kept per
     * Church, so switching back is instant) and today's saints for it. (ContentRepository.warmUp on Android)
     */
    func prepareSwitch(to tradition: Tradition) async {
        let lang = settings.language, saints = self.saints, content = self.content
        async let readBook: Void = content.preloadPrayerBook(tradition)
        async let readSaints: Void = Task.detached(priority: .userInitiated) { _ = saints.forDate(tradition, lang, CivilDate()) }.value
        _ = await (readBook, readSaints)
    }

    var tradition: Tradition { settings.currentTradition }
    var language: AppLanguage { settings.language }
}
