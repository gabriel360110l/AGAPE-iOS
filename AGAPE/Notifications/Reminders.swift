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
    var time: String { String(format: "%02d:%02d", hour, minute) }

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
    private static let journeyPrefix = "agape.journey."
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
    static func customBudget(hours: Int, verses: Bool, streak: Bool, inactivity: Bool, plan: Bool = false, journey: Bool = false) -> Int {
        max(0, pendingLimit - hours - (verses ? verseDays : 0) - (streak ? streakDays : 0) - invitationSlots(inactivity: inactivity, journey: journey)
            - (plan ? 1 : 0))
    }

    /** The invitations planned ahead: one per day of `DailyInvitation.horizonDays` with the Journey on, else the one welcome back. */
    static func invitationSlots(inactivity: Bool, journey: Bool) -> Int {
        journey ? DailyInvitation.horizonDays : (inactivity ? 1 : 0)
    }
    /** The Bible and the progress for the verse and streak notifications, handed over when the app starts. */
    private static var bible: BibleRepository?
    private static var progress: ProgressStore?
    /** The game, for the Journey's invitation (its goal of the day and the next stop). */
    private static var game: GameStore?
    /** Bumped on every reschedule, so an older run still reading verses does not add them after a newer one. */
    private static var generation = 0
    static let bellFile = "church_bell.wav"
    private static var bellPlayer: AVAudioPlayer?

    /** Asks for permission once; returns whether notifications may be shown. */
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func attach(bible: BibleRepository, progress: ProgressStore, game: GameStore? = nil) {
        self.bible = bible
        self.progress = progress
        if let game { self.game = game }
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
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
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
                        center.add(UNNotificationRequest(identifier: hourPrefix + hour.id + "." + day.description, content: note, trigger: trigger))
                    }
                } else {
                    let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                    center.add(UNNotificationRequest(identifier: hourPrefix + hour.id, content: note, trigger: trigger))
                }
            }
        }
        if settings.prayerNotifications {
            let hours = content.prayerBook(settings.currentTradition).map { book in
                settings.hourReminders.compactMap(HourReminder.decode).filter { r in book.hours.contains { $0.id == r.hourId } }
                    .reduce(0) { $0 + (settings.followsSun($1.hourId) ? sunDays : 1) }
            } ?? 0
            let budget = customBudget(hours: hours, verses: settings.dailyVerse, streak: settings.streakReminder,
                                      inactivity: settings.inactivityReminders, plan: settings.planReminderPlan != nil,
                                      journey: settings.journeyReminders)
            for reminder in CustomReminder.all(settings).prefix(budget) {
                let note = UNMutableNotificationContent()
                note.title = reminder.label.isEmpty ? L("moment_default", lang) : reminder.label
                note.body = L("notif_hour_text", lang)
                note.sound = bell
                note.userInfo = ["link": "agape://home"]
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                center.add(UNNotificationRequest(identifier: customPrefix + reminder.id, content: note, trigger: trigger))
            }
        }
        scheduleInvitations(settings: settings, content: content)
    }

    /**
     * The day's one gentle invitation, planned ahead (see `DailyInvitation.plan`): "come back" after a few days away,
     * or the Bible Journey's next stop on afternoons when the day's goal is still open. Quiet from 21:00 to 09:00;
     * one a day for both together. Called with every reschedule and again when a level is finished, so a goal
     * reached today takes back today's Journey invitation.
     */
    static func scheduleInvitations(settings: SettingsStore, content: ContentRepository) {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard
        let now = Date()
        let calendar = Calendar.current
        let earlier = (defaults.array(forKey: plannedKey) as? [Double] ?? []).map { Date(timeIntervalSince1970: $0) }
        // What was planned for earlier today has gone out; what was still ahead is planned again below.
        let sentToday = earlier.filter { $0 <= now && calendar.isDate($0, inSameDayAs: now) }
        center.removePendingNotificationRequests(withIdentifiers: [inactiveId] + (0..<DailyInvitation.horizonDays).map { journeyPrefix + "\($0)" })
        let lang = settings.language
        let goalDone: Bool = game.map { g in
            let today = g.today(now)
            return DailyGoal.done(g.state, today, readToday: progress?.readDays.contains(today) ?? false) >= DailyGoal.levels
        } ?? false
        let journeyOn = settings.journeyReminders && game != nil
        let plan = DailyInvitation.plan(now: now, calendar: calendar, lastOpened: now, sentToday: !sentToday.isEmpty,
                                        welcomeBackOn: settings.inactivityReminders, journeyOn: journeyOn, goalDoneToday: goalDone)
        // The Journey's next stop, by name: "Genesis 4", or "Milestone".
        let stopName: String? = game.flatMap { g in
            GamePath.currentStop(g.worlds(content, settings.currentTradition, lang), g.state.stars).map { stop in
                stop.milestone ? L("journey_milestone", lang) : "\(content.bookName(stop.book, lang)) \(stop.chapter)"
            }
        }
        var planned = sentToday
        for (i, item) in plan.enumerated() {
            let note = UNMutableNotificationContent()
            let id: String
            switch item.kind {
            case .welcomeBack:
                note.title = L("notif_inactive_title", lang)
                note.body = L("notif_inactive_text", lang)
                note.userInfo = ["link": "agape://home"]
                id = inactiveId
            case .journey:
                guard let stopName else { continue }
                note.title = L("notif_journey_title", lang)
                note.body = L("notif_journey_text", lang, stopName)
                note.userInfo = ["link": "agape://journey"]
                // Android gives it a quiet channel of its own; on iOS it arrives without sound or lighting the
                // screen, grouped on its own thread.
                note.interruptionLevel = .passive
                note.threadIdentifier = "journey"
                id = journeyPrefix + "\(i)"
            }
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.at)
            center.add(UNNotificationRequest(identifier: id, content: note, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            planned.append(item.at)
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
            note.userInfo = ["link": "agape://bible/\(ref.book)/\(ref.chapter)?verse=\(ref.startVerse ?? 1)"]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            requests.append(UNNotificationRequest(identifier: versePrefix + day.description, content: note, trigger: trigger))
        }
        // A newer reschedule has started meanwhile and will add its own.
        guard run == generation else { return }
        for request in requests { try? await UNUserNotificationCenter.current().add(request) }
    }

    /** Replaces only the streak nudges, for when the app goes to the background after a day's reading or prayer. */
    static func refreshStreak(settings: SettingsStore) {
        let today = CivilDate()
        let ids = (0..<streakDays).map { streakPrefix + today.plusDays($0).description }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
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
            if offset == 0 && streak > 0 {
                note.title = lang == .dutch ? "🔥 \(streak) dagen op rij" : "🔥 \(streak) days in a row"
                note.body = lang == .dutch
                    ? "Lees vandaag nog een hoofdstuk of bid een getijde, dan blijft uw reeks staan."
                    : "Read a chapter or pray an hour today to keep your streak."
            } else {
                note.title = lang == .dutch ? "Nog een moment voor God vandaag?" : "A moment with God today?"
                note.body = lang == .dutch
                    ? "Eén hoofdstuk of één getijde is genoeg om uw reeks door te zetten."
                    : "One chapter or one hour of prayer is enough to carry your streak on."
            }
            note.sound = .default
            note.userInfo = ["link": "agape://home"]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: streakPrefix + day.description, content: note, trigger: trigger))
        }
    }

    /**
     * Replaces only the daily reading-plan reminder: set again while its plan is being followed, cancelled and switched
     * off once the plan is paused (another plan started), finished or stopped. As Notifications.syncPlanReminder on Android.
     */
    static func syncPlanReminder(settings: SettingsStore, content: ContentRepository) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [PlanReminder.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [PlanReminder.identifier])
        schedulePlan(settings: settings, content: content)
    }

    /** The daily reminder of the plan being followed, at its time, opening that plan; switched off when nothing is due. */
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
        let minutes = settings.planReminderMinutes
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: PlanReminder.identifier, content: note, trigger: trigger))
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
        guard await requestPermission() else { return }
        let note = UNMutableNotificationContent()
        note.title = language == .dutch ? "☦ Gebedsherinnering" : "☦ Prayer Reminder"
        note.body = language == .dutch
            ? "De kerkklok luidt: een stil moment voor uw dagelijks gebed in AGAPE."
            : "The church bell rings: a quiet moment for your daily prayer in AGAPE."
        note.sound = bell
        note.userInfo = ["link": "agape://home"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "agape.test", content: note, trigger: trigger))
    }
}
