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

    var tradition: Tradition { settings.currentTradition }
    var language: AppLanguage { settings.language }
}
