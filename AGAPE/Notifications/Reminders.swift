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
 * Local notifications: a daily one at each chosen hour of prayer and at each own time, with the church bell, and one
 * quiet invitation after three days away.
 * The iOS counterpart of Reminders.kt: instead of a daily worker, the invitation is moved three days ahead every time
 * the app opens, so it only ever arrives after an absence.
 */
@MainActor
enum Reminders {
    static let inactiveAfterDays = 3
    private static let hourPrefix = "agape.hour."
    private static let customPrefix = "agape.custom."
    private static let inactiveId = "agape.inactive"
    static let bellFile = "church_bell.wav"
    private static var bellPlayer: AVAudioPlayer?

    /** Asks for permission once; returns whether notifications may be shown. */
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /** Replaces all scheduled AGAPE notifications with the current choices. */
    static func reschedule(settings: SettingsStore, content: ContentRepository) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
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
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                center.add(UNNotificationRequest(identifier: hourPrefix + hour.id, content: note, trigger: trigger))
            }
        }
        if settings.prayerNotifications {
            for reminder in CustomReminder.all(settings) {
                let note = UNMutableNotificationContent()
                note.title = reminder.label.isEmpty ? (lang == .dutch ? "Dagelijks gebed" : "Daily Prayer") : reminder.label
                note.body = L("notif_hour_text", lang)
                note.sound = bell
                note.userInfo = ["link": "agape://home"]
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: reminder.hour, minute: reminder.minute), repeats: true)
                center.add(UNNotificationRequest(identifier: customPrefix + reminder.id, content: note, trigger: trigger))
            }
        }
        if settings.inactivityReminders {
            let note = UNMutableNotificationContent()
            note.title = L("notif_inactive_title", lang)
            note.body = L("notif_inactive_text", lang)
            note.userInfo = ["link": "agape://home"]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(inactiveAfterDays) * 86_400, repeats: false)
            center.add(UNNotificationRequest(identifier: inactiveId, content: note, trigger: trigger))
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
