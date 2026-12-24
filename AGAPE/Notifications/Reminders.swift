import AVFoundation
import Foundation
import UIKit
import UserNotifications

/** A reminder for an hour of prayer, stored as `hourId@HH:mm` like the Android app. */
struct HourReminder: Hashable {
    let hourId: String
    let hour: Int
    let minute: Int

    var encoded: String { String(format: "%@@%02d:%02d", hourId, hour, minute) }

    static func decode(_ value: String) -> HourReminder? {
        let parts = value.split(separator: "@")
        guard parts.count == 2 else { return nil }
        let time = parts[1].split(separator: ":").compactMap { Int($0) }
        guard time.count == 2 else { return nil }
        return HourReminder(hourId: String(parts[0]), hour: time[0], minute: time[1])
    }

    init(hourId: String, hour: Int, minute: Int) {
        self.hourId = hourId; self.hour = hour; self.minute = minute
    }

    init?(_ hour: PrayerHour) {
        guard let m = hour.minutes else { return nil }
        self.init(hourId: hour.id, hour: m / 60, minute: m % 60)
    }

    /** A gentle default: one morning hour, Vespers and the hour before sleep. */
    static func defaults(_ hours: [PrayerHour]) -> Set<String> {
        let morning = hours.first { ($0.minutes ?? -1) / 60 >= 6 && ($0.minutes ?? -1) / 60 <= 7 }
        let evening = hours.first { $0.id == "vespers" }
        let night = hours.first { $0.id == "compline" }
        return Set([morning, evening, night].compactMap { hour in hour.flatMap { HourReminder($0) }?.encoded })
    }
}

/** An own daily reminder besides the hours, stored as `id|HH:mm|label` like the Android app. */
struct CustomReminder: Hashable, Identifiable {
    let id: String
    let hour: Int
    let minute: Int
    let label: String

    var encoded: String { String(format: "%@|%02d:%02d|%@", id, hour, minute, label.replacingOccurrences(of: "|", with: " ")) }

    static func decode(_ value: String) -> CustomReminder? {
        let parts = value.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 2, !parts[0].trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let t = parts[1].split(separator: ":").compactMap { Int($0) }
        guard t.count == 2, (0..<24).contains(t[0]), (0..<60).contains(t[1]) else { return nil }
        let label = parts.count > 2 ? parts[2...].joined(separator: " ").trimmingCharacters(in: .whitespaces) : ""
        return CustomReminder(id: parts[0], hour: t[0], minute: t[1], label: label)
    }

    static func all(_ settings: SettingsStore) -> [CustomReminder] {
        settings.customReminders.compactMap(decode).sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }
}

/**
 * Local notifications: a daily one at each chosen hour of prayer and at each own time, with the church bell, one
 * quiet invitation after three days away, the verse of the day each morning and an evening nudge to keep the streak.
 * The iOS counterpart of Reminders.kt: instead of a daily worker, the invitation is moved three days ahead every time
 * the app opens, so it only ever arrives after an absence.
 */
@MainActor
enum Reminders {
    static let inactiveAfterDays = 3
    private static let hourPrefix = "agape.hour."
    private static let customPrefix = "agape.custom."
    private static let inactiveId = "agape.inactive"
    /** The Bible Journey's old invitations (the game now lives in its own app): taken away if still pending. */
    private static let oldJourneyPrefix = "agape.journey."
    /** When the invitations were last planned for, so a new plan knows whether one already went out today. */
    private static let plannedKey = "invitations_planned"
    private static let versePrefix = "agape.verse."
    private static let streakPrefix = "agape.streak."
    /** iOS keeps at most 64 pending notifications; a week of verses and three evenings stay well inside that. */
    private static let verseDays = 7
    private static let streakDays = 3
    /** With the sun, an hour's time changes every day, so it is set for the next few days instead of repeating. */
    static let sunDays = 3
    static let pendingLimit = 64

    /**
     * How many own reminders fit beside the hours, a week of verses, the streak evenings and the invitation, so the
     * total never passes iOS's limit of 64 pending notifications (above it iOS silently drops the rest).
     */
    static func customBudget(hours: Int, verses: Bool, streak: Bool, inactivity: Bool, plan: Bool = false) -> Int {
        max(0, pendingLimit - hours - (verses ? verseDays : 0) - (streak ? streakDays : 0) - (inactivity ? 1 : 0) - (plan ? PlanReminder.identifiers.count : 0))
    }
    /** The Bible and the progress for the verse and streak notifications, handed over when the app starts. */
    private static var bible: BibleRepository?
    private static var progress: ProgressStore?
    /** Bumped on every reschedule, so an older run still reading verses does not add them after a newer one. */
    private static var generation = 0
    static let bellFile = "church_bell.wav"
    private static var bellPlayer: AVAudioPlayer?

    /**
     * Everything for the system's notification service goes through here, in order and off the main thread: some of its
     * calls only return once that service has time, and a page, the first one above all, must never wait for that.
     */
    private static let outbox = DispatchQueue(label: "agape.reminders", qos: .utility)

    private static func tell(_ work: @escaping @Sendable (UNUserNotificationCenter) -> Void) {
        outbox.async { work(UNUserNotificationCenter.current()) }
    }

    private static func add(_ request: UNNotificationRequest) { tell { $0.add(request) } }

    /**
     * Asks for permission; returns whether notifications may be shown. The phone itself asks only once: after a refusal
     * they can only be allowed in its settings, so then the app says so and leads there.
     */
    static func requestPermission(_ language: AppLanguage, leadsToSettings: Bool = true) async -> Bool {
        let center = UNUserNotificationCenter.current()
        if leadsToSettings, await center.notificationSettings().authorizationStatus == .denied {
            await sayRefused(language)
            return false
        }
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /** Over whatever is open, a sheet too, where an alert of the page below it would not come up. Returns once it is closed. */
    private static func sayRefused(_ language: AppLanguage) async {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        guard top.presentedViewController == nil else { return }
        await withCheckedContinuation { (closed: CheckedContinuation<Void, Never>) in
            let alert = UIAlertController(title: nil, message: L("plan_reminder_denied", language), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L("not_now", language), style: .cancel) { _ in closed.resume() })
            let open = UIAlertAction(title: L("me_settings", language), style: .default) { _ in
                if let page = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(page) }
                closed.resume()
            }
            alert.addAction(open)
            alert.preferredAction = open
            top.present(alert, animated: true)
        }
    }

    /** Turns the bells of the hours on or off. On asks permission, and the first time picks a few hours (HourReminder.defaults). */
    static func setHours(_ on: Bool, settings: SettingsStore, content: ContentRepository) async {
        if on {
            guard await requestPermission(settings.language) else { return }
            if settings.hourReminders.isEmpty, let book = content.prayerBook(settings.currentTradition) {
                settings.hourReminders = HourReminder.defaults(book.hours)
            }
        }
        settings.prayerNotifications = on
        reschedule(settings: settings, content: content)
    }

    static func attach(bible: BibleRepository, progress: ProgressStore) {
        self.bible = bible
        self.progress = progress
    }

    /** Replaces all scheduled AGAPE notifications with the current choices. */
    static func reschedule(settings: SettingsStore, content: ContentRepository, waited: Bool = false) {
        // At start the Church's prayer book and the progress are still being read in the background: wait for them
        // there, then schedule, rather than reading them here on the main thread.
        let tradition = settings.currentTradition
        if !waited && (content.loadedPrayerBook(tradition) == nil || progress?.isLoaded == false) {
            let progress = self.progress
            Task { @MainActor in
                await content.preloadPrayerBook(tradition)
                await progress?.load()
                Reminders.reschedule(settings: settings, content: content, waited: true)
            }
            return
        }
        tell { $0.removeAllPendingNotificationRequests() }
        generation += 1
        let run = generation
        if settings.streakReminder { scheduleStreak(settings: settings) }
        schedulePlan(settings: settings, content: content)
        if settings.dailyVerse {
            Task { await scheduleVerses(settings: settings, content: content, run: run) }
        }
        let lang = settings.language
        if settings.prayerNotifications, let book = content.prayerBook(settings.currentTradition) {
            for reminder in settings.hourReminders.compactMap(HourReminder.decode) {
                guard let hour = book.hours.first(where: { $0.id == reminder.hourId }) else { continue }
                let note = UNMutableNotificationContent()
                note.title = L("notif_hour_title", lang, hour.name[lang])
                let theme = hour.theme?[lang] ?? ""
                note.body = theme.isEmpty ? L("notif_hour_text", lang) : theme
                note.sound = bell
                note.userInfo = ["link": "agape://prayer/\(hour.id)"]
                let fixed = reminder.hour * 60 + reminder.minute
                if settings.followsSun(hour.id) {
                    let today = CivilDate()
                    let now = Date()
                    for offset in 0..<sunDays {
                        let day = today.plusDays(offset)
                        let t = settings.hourTime(hour.id, fixed: fixed, on: day)
                        guard let fire = Calendar.current.date(bySettingHour: t / 60, minute: t % 60, second: 0, of: day.date), fire > now else { continue }
                        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                        add(UNNotificationRequest(identifier: hourPrefix + hour.id + "." + day.description, content: note, trigger: trigger))
                    }
                } else {
                    let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                    add(UNNotificationRequest(identifier: hourPrefix + hour.id, content: note, trigger: trigger))
                }
            }
        }
        if settings.prayerNotifications {
            let hours = content.prayerBook(settings.currentTradition).map { book in
                settings.hourReminders.compactMap(HourReminder.decode).filter { r in book.hours.contains { $0.id == r.hourId } }
                    .reduce(0) { $0 + (settings.followsSun($1.hourId) ? sunDays : 1) }
            } ?? 0
            let budget = customBudget(hours: hours, verses: settings.dailyVerse, streak: settings.streakReminder,
                                      inactivity: settings.inactivityReminders, plan: settings.planReminderPlan != nil)
            for reminder in CustomReminder.all(settings).prefix(budget) {
                let note = UNMutableNotificationContent()
                note.title = reminder.label.isEmpty ? L("moment_default", lang) : reminder.label
                note.body = L("notif_hour_text", lang)
                note.sound = bell
                note.userInfo = ["link": "agape://prayer"]
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                add(UNNotificationRequest(identifier: customPrefix + reminder.id, content: note, trigger: trigger))
            }
        }
        scheduleInvitations(settings: settings, content: content)
    }

    /**
     * The gentle "come back" invitation, planned ahead (see `DailyInvitation.plan`): after a few days away, never in the
     * quiet hours from 21:00 to 09:00, at most one a day. Called with every reschedule, so it moves on each time the
     * app opens and only ever arrives after an absence.
     */
    static func scheduleInvitations(settings: SettingsStore, content: ContentRepository) {
        let defaults = UserDefaults.standard
        let now = Date()
        let calendar = Calendar.current
        let earlier = (defaults.array(forKey: plannedKey) as? [Double] ?? []).map { Date(timeIntervalSince1970: $0) }
        // What was planned for earlier today has gone out.
        let sentToday = earlier.filter { $0 <= now && calendar.isDate($0, inSameDayAs: now) }
        let old = [inactiveId] + (0..<5).map { oldJourneyPrefix + "\($0)" }
        tell { $0.removePendingNotificationRequests(withIdentifiers: old) }
        let lang = settings.language
        var planned = sentToday
        if let at = DailyInvitation.plan(now: now, calendar: calendar, lastOpened: now, sentToday: !sentToday.isEmpty,
                                         welcomeBackOn: settings.inactivityReminders) {
            let note = UNMutableNotificationContent()
            note.title = L("notif_inactive_title", lang)
            note.body = L("notif_inactive_text", lang)
            // No sound and no lit screen, as Android's channel of low importance.
            note.interruptionLevel = .passive
            note.userInfo = ["link": "agape://home"]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: at)
            add(UNNotificationRequest(identifier: inactiveId, content: note, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            planned.append(at)
        }
        defaults.set(planned.map(\.timeIntervalSince1970), forKey: plannedKey)
    }

    /** One notification per morning for the coming week, each with that day's verse written out. */
    private static func scheduleVerses(settings: SettingsStore, content: ContentRepository, run: Int) async {
        guard let bible else { return }
        let lang = settings.language
        let tradition = settings.currentTradition
        let calendar = Calendar.current
        let today = CivilDate()
        let now = Date()
        var requests: [UNNotificationRequest] = []
        for offset in 0..<verseDays {
            let day = today.plusDays(offset)
            guard let fire = calendar.date(bySettingHour: settings.verseMinutes / 60, minute: settings.verseMinutes % 60, second: 0, of: day.date),
                  fire > now,
                  let ref = content.verseOfDay(tradition, day.date).flatMap(Passage.parse) else { continue }
            let text = await bible.passageText(ref, lang)
            let note = UNMutableNotificationContent()
            note.title = (lang == .dutch ? "Vers van de dag · " : "Verse of the day · ") + content.passageLabel(ref, lang)
            note.body = text.isEmpty ? (lang == .dutch ? "Open AGAPE voor het vers van vandaag." : "Open AGAPE for today's verse.") : text
            note.sound = .default
            note.userInfo = ["link": "agape://bible/\(ref.book)/\(ref.chapter)?verse=\(ref.startVerse ?? 0)"]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            requests.append(UNNotificationRequest(identifier: versePrefix + day.description, content: note, trigger: trigger))
        }
        // A newer reschedule has started meanwhile and will add its own.
        guard run == generation else { return }
        for request in requests { add(request) }
    }

    /** Replaces only the streak nudges, for when the app goes to the background after a day's reading or prayer. */
    static func refreshStreak(settings: SettingsStore) {
        let today = CivilDate()
        let ids = (0..<streakDays).map { streakPrefix + today.plusDays($0).description }
        tell { $0.removePendingNotificationRequests(withIdentifiers: ids) }
        if settings.streakReminder { scheduleStreak(settings: settings) }
    }

    /**
     * The evening nudge for today (only when nothing was read or prayed yet) and the next two evenings. Every open and
     * close of the app reschedules, so a day with activity loses its nudge.
     */
    private static func scheduleStreak(settings: SettingsStore) {
        let lang = settings.language
        let calendar = Calendar.current
        let now = Date()
        let today = CivilDate()
        let activeToday = progress?.activeDays.contains(Streaks.dayNumber(now)) ?? false
        let streak = progress?.currentStreak ?? 0
        for offset in 0..<streakDays {
            if offset == 0 && activeToday { continue }
            let day = today.plusDays(offset)
            guard let fire = calendar.date(bySettingHour: settings.streakMinutes / 60, minute: settings.streakMinutes % 60, second: 0, of: day.date),
                  fire > now else { continue }
            let note = UNMutableNotificationContent()
            if offset == 0 && streak > 1 {
                note.title = lang == .dutch ? "🔥 \(streak) dagen op rij" : "🔥 \(streak) days in a row"
                note.body = lang == .dutch
                    ? "Lees vandaag nog een hoofdstuk of bid een getijde, dan blijft je reeks staan."
                    : "Read a chapter or pray an hour today to keep your streak."
            } else {
                note.title = lang == .dutch ? "Nog een moment voor God vandaag?" : "A moment with God today?"
                note.body = lang == .dutch
                    ? "Eén hoofdstuk of één getijde is genoeg om je reeks door te zetten."
                    : "One chapter or one hour of prayer is enough to carry your streak on."
            }
            note.sound = .default
            note.userInfo = ["link": "agape://home"]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            add(UNNotificationRequest(identifier: streakPrefix + day.description, content: note, trigger: trigger))
        }
    }

    /**
     * Replaces only the daily reading-plan reminder: set again while its plan is being followed, cancelled and switched
     * off once the plan is paused (another plan started), finished or stopped. As Notifications.syncPlanReminder on Android.
     */
    static func syncPlanReminder(settings: SettingsStore, content: ContentRepository) {
        tell { center in
            center.removePendingNotificationRequests(withIdentifiers: PlanReminder.identifiers)
            center.removeDeliveredNotifications(withIdentifiers: PlanReminder.identifiers)
        }
        schedulePlan(settings: settings, content: content)
    }

    /**
     * The daily reminder of the plan being followed, at its time, opening that plan; quiet today once a day of it was
     * read, and switched off when nothing is due.
     */
    private static func schedulePlan(settings: SettingsStore, content: ContentRepository) {
        guard let planId = settings.planReminderPlan else { return }
        guard let progress, PlanReminder.isDue(planId, progress.plans), let plan = content.plan(planId) else {
            // Without the progress yet (before the app has handed it over) nothing is decided.
            if self.progress != nil { settings.planReminderPlan = nil }
            return
        }
        let lang = settings.language
        let total = content.planDays(plan, settings.currentTradition, lang).count
        let next = PlanEngine.nextDay(total, completed: progress.plan(planId)?.completedDays ?? [])
        let note = UNMutableNotificationContent()
        note.title = L("notif_plan_title", lang)
        note.body = next.map { L("notif_plan_text", lang, $0, plan.title[lang]) } ?? plan.title[lang]
        note.sound = .default
        note.userInfo = ["link": PlanReminder.deepLink(planId)]
        let now = Date()
        let rings = PlanReminder.rings(
            minutes: settings.planReminderMinutes,
            readToday: PlanReminder.readOn(planId, progress.activity, day: Streaks.dayNumber(now)),
            today: now, calendar: .current
        )
        for (id, ring) in zip(PlanReminder.identifiers, rings) {
            let trigger = UNCalendarNotificationTrigger(dateMatching: ring.at, repeats: ring.repeats)
            add(UNNotificationRequest(identifier: id, content: note, trigger: trigger))
        }
    }

    private static var bell: UNNotificationSound { UNNotificationSound(named: UNNotificationSoundName(bellFile)) }

    /** Rings the church bell with a double tap of the phone, as when a reminder arrives. */
    static func ringBell() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        if let url = Bundle.main.url(forResource: "church_bell", withExtension: "wav") {
            bellPlayer = try? AVAudioPlayer(contentsOf: url)
            bellPlayer?.play()
        }
        // The double bell of the Android vibration pattern (0, 500, 250, 500 ms).
        let haptic = UINotificationFeedbackGenerator()
        haptic.notificationOccurred(.warning)
        Task {
            try? await Task.sleep(for: .milliseconds(750))
            haptic.notificationOccurred(.warning)
        }
    }

    /** The test button in the settings: the bell now, and a test reminder a few seconds later. */
    static func sendTest(_ language: AppLanguage) async {
        ringBell()
        guard await requestPermission(language) else { return }
        let note = UNMutableNotificationContent()
        note.title = L("notif_test_title", language)
        note.body = L("notif_test_text", language)
        note.sound = bell
        note.userInfo = ["link": "agape://prayer"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "agape.test", content: note, trigger: trigger))
    }
}
