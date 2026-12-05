import SwiftUI
import UIKit
import UserNotifications

@main
struct AgapeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    init() {
        // Fonts are registered per family when a text first needs one; the rest follow in the background.
        Fonts.registerRestInBackground()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onAppear {
                    delegate.model = model
                    Reminders.attach(bible: model.bible, progress: model.progress, game: model.game)
                    // A notification tapped while the app was closed arrives before the model is handed over.
                    if let link = delegate.launchLink { model.pendingLink = link; delegate.launchLink = nil }
                }
        }
        .onChange(of: phase) { _, new in
            // Each time the app opens, the reminders follow the current choices and the
            // "a few days away" invitation moves three days ahead.
            if new == .active {
                Reminders.reschedule(settings: model.settings, content: model.content)
                Task { await model.sync.pull() }
            } else if new == .background {
                // A day with reading or prayer loses its evening streak nudge.
                Reminders.refreshStreak(settings: model.settings)
                Task { await model.sync.push() }
            }
        }
    }
}

/** Opens the hour or page a notification points to when it is tapped. */
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    weak var model: AppModel?
    var launchLink: URL?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["link"] as? String, let url = URL(string: link) else { return }
        await MainActor.run {
            if let model { model.pendingLink = url } else { launchLink = url }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
