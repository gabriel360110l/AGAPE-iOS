import Foundation
import Observation

/** Where the user left off in the Bible. */
struct ReadingPosition: Codable, Hashable {
    let book: String
    let chapter: Int
    let verse: Int
}

/**
 * The device choices (Church, style, theme, language, text size) and the reading position, kept in UserDefaults.
 * The counterpart of the Android SettingsRepository; the keys are the same so a future sync can share them.
 */
@Observable
final class SettingsStore {
    private let defaults: UserDefaults

    var welcomeSeen: Bool { didSet { defaults.set(welcomeSeen, forKey: "welcome_seen") } }
    var termsAccepted: Bool { didSet { defaults.set(termsAccepted, forKey: "terms_accepted") } }
    var tradition: Tradition? { didSet { defaults.set(tradition?.rawValue, forKey: "tradition") } }
    var style: VisualStyle? { didSet { defaults.set(style?.rawValue, forKey: "style") } }
    var themeMode: ThemeMode { didSet { defaults.set(themeMode.rawValue, forKey: "theme_mode") } }
    var language: AppLanguage { didSet { defaults.set(language.rawValue, forKey: "language") } }
    var fontScale: Double { didSet { defaults.set(fontScale, forKey: "font_scale") } }
    /** The smallest and the largest text size (FontSizeControl.kt); 1 is the usual one. */
    static let fontScales = 0.85...1.6
    /** The opening has played on the very first launch. */
    var openingSeen: Bool { didSet { defaults.set(openingSeen, forKey: "opening_seen") } }
    /** The reader asked in Settings to see the opening once more (SettingsRepository.openingReplay). */
    var openingReplay: Bool { didSet { defaults.set(openingReplay, forKey: "opening_replay") } }
    /** The account step of the first launch is behind us: the person signed in once, or chose to go on without an account. */
    var accountStepDone: Bool { didSet { defaults.set(accountStepDone, forKey: "account_step_done") } }
    var prayerIntroSeen: Bool { didSet { defaults.set(prayerIntroSeen, forKey: "prayer_intro_seen") } }
    /** Real black behind the prayer screens in dark mode. */
    var prayerTrueBlack: Bool { didSet { defaults.set(prayerTrueBlack, forKey: "prayer_true_black") } }
    /** The painted banner above each Bible chapter; readers who prefer plain text switch it off. */
    var readerIllustrations: Bool { didSet { defaults.set(readerIllustrations, forKey: "reader_illustrations") } }
    /** Liquid Glass on buttons, cards, sheets and bars (iOS only); off gives calm solid surfaces, as on Android. On by default. */
    var liquidGlass: Bool { didSet { defaults.set(liquidGlass, forKey: "liquid_glass") } }
    /** In quiet mode, whether the markers of the rope are still felt as a double pulse. */
    var quietMarkers: Bool { didSet { defaults.set(quietMarkers, forKey: "quiet_markers") } }
    /** Next opens only after a short wait on each bead (10 s on the Rosary, 2 s on a knot), so no prayer is rushed. */
    var paceWait: Bool { didSet { defaults.set(paceWait, forKey: "pace_wait") } }
    /** A soft tick on every bead or knot, a double pulse on every marker. */
    var prayerVibration: Bool { didSet { defaults.set(prayerVibration, forKey: "prayer_vibration") } }
    /** The Fatima prayer after the Glory Be of every decade of the Rosary. */
    var rosaryFatima: Bool { didSet { defaults.set(rosaryFatima, forKey: "rosary_fatima") } }
    /** After how many knots the prayer rope has a larger one, felt as a double pulse; 0 for none. */
    var ropeMarkers: Int { didSet { defaults.set(ropeMarkers, forKey: "rope_markers") } }
    /** The prayer rope as a bare counter, without the prayer text. */
    var ropeCounterOnly: Bool { didSet { defaults.set(ropeCounterOnly, forKey: "rope_counter_only") } }
    /** Switches an hour of the Agpeya to its short version without explaining it first. */
    var hideShortPrayerNotice: Bool { didSet { defaults.set(hideShortPrayerNotice, forKey: "hide_short_prayer_notice") } }
    /** Whether the hours follow sunrise and sunset at `place` instead of their fixed clock times. */
    var sunTimes: Bool { didSet { defaults.set(sunTimes, forKey: "sun_times") } }
    var place: Place? { didSet { defaults.set(place?.encoded, forKey: "place") } }
    var prayerNotifications: Bool { didSet { defaults.set(prayerNotifications, forKey: "prayer_notifications") } }
    var inactivityReminders: Bool { didSet { defaults.set(inactivityReminders, forKey: "inactivity_reminders") } }
    /** The verse of the day as a notification each morning, at `verseMinutes` after midnight. */
    var dailyVerse: Bool { didSet { defaults.set(dailyVerse, forKey: "daily_verse") } }
    var verseMinutes: Int { didSet { defaults.set(verseMinutes, forKey: "verse_minutes") } }
    /** An evening nudge on days without reading or prayer yet, at `streakMinutes` after midnight. */
    var streakReminder: Bool { didSet { defaults.set(streakReminder, forKey: "streak_reminder") } }
    var streakMinutes: Int { didSet { defaults.set(streakMinutes, forKey: "streak_minutes") } }
    /** The reading plan with a daily reminder, or nil when it is off. It switches off when the plan is paused, finished or stopped. */
    var planReminderPlan: String? { didSet { defaults.set(planReminderPlan, forKey: "plan_reminder_plan") } }
    /** When the reading-plan reminder rings, in minutes after midnight (08:00 until changed); kept when it is switched off. */
    var planReminderMinutes: Int { didSet { defaults.set(planReminderMinutes, forKey: "plan_reminder_minutes") } }
    /** Hour ids with a reminder, stored as `hourId@HH:mm`, as on Android. */
    var hourReminders: Set<String> { didSet { defaults.set(Array(hourReminders), forKey: "hour_reminders") } }
    /** Own daily reminders besides the hours, stored as `id|HH:mm|label`, as on Android. */
    var customReminders: Set<String> { didSet { defaults.set(Array(customReminders), forKey: "custom_reminders") } }
    /** Names and intentions remembered in every hour, stored as `id|CATEGORY|text`, as on Android. */
    var prayerIntentions: Set<String> { didSet { defaults.set(Array(prayerIntentions), forKey: "prayer_intentions") } }
    /** The guided tour's stops already explained (`TourStop` raw values). */
    var tourSeen: Set<String> { didSet { defaults.set(Array(tourSeen), forKey: "tour_seen") } }
    /** The last searches that led somewhere, newest first, at most eight. */
    var recentSearches: [String] { didSet { defaults.set(recentSearches, forKey: "recent_searches") } }
    var lastPosition: ReadingPosition? {
        didSet { defaults.set(lastPosition.flatMap { try? JSONEncoder().encode($0) }, forKey: "last_position") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        welcomeSeen = defaults.bool(forKey: "welcome_seen")
        openingSeen = defaults.bool(forKey: "opening_seen")
        openingReplay = defaults.bool(forKey: "opening_replay")
        accountStepDone = defaults.bool(forKey: "account_step_done")
        termsAccepted = defaults.bool(forKey: "terms_accepted")
        tradition = defaults.string(forKey: "tradition").flatMap(Tradition.init(rawValue:))
        style = defaults.string(forKey: "style").flatMap(VisualStyle.init(rawValue:))
        themeMode = defaults.string(forKey: "theme_mode").flatMap(ThemeMode.init(rawValue:)) ?? .system
        // English by default, Dutch when the phone is set to Dutch, until the user chooses.
        language = defaults.string(forKey: "language").flatMap(AppLanguage.init(rawValue:))
            ?? (Locale.preferredLanguages.first?.hasPrefix("nl") == true ? .dutch : .english)
        prayerIntroSeen = defaults.bool(forKey: "prayer_intro_seen")
        prayerTrueBlack = defaults.bool(forKey: "prayer_true_black")
        readerIllustrations = defaults.object(forKey: "reader_illustrations") as? Bool ?? true
        liquidGlass = defaults.object(forKey: "liquid_glass") as? Bool ?? true
        quietMarkers = defaults.object(forKey: "quiet_markers") as? Bool ?? true
        paceWait = defaults.bool(forKey: "pace_wait")
        prayerVibration = defaults.object(forKey: "prayer_vibration") as? Bool ?? true
        rosaryFatima = defaults.object(forKey: "rosary_fatima") as? Bool ?? true
        // Earlier builds kept this one under another name.
        ropeMarkers = (defaults.object(forKey: "rope_markers") ?? defaults.object(forKey: "rope.markers")) as? Int ?? 10
        ropeCounterOnly = defaults.bool(forKey: "rope_counter_only")
        hideShortPrayerNotice = defaults.bool(forKey: "hide_short_prayer_notice")
        sunTimes = defaults.bool(forKey: "sun_times")
        place = Place.decode(defaults.string(forKey: "place"))
        prayerNotifications = defaults.bool(forKey: "prayer_notifications")
        inactivityReminders = defaults.bool(forKey: "inactivity_reminders")
        dailyVerse = defaults.bool(forKey: "daily_verse")
        verseMinutes = defaults.object(forKey: "verse_minutes") as? Int ?? 8 * 60
        streakReminder = defaults.bool(forKey: "streak_reminder")
        streakMinutes = defaults.object(forKey: "streak_minutes") as? Int ?? 20 * 60
        planReminderPlan = defaults.string(forKey: "plan_reminder_plan").flatMap { $0.isEmpty ? nil : $0 }
        planReminderMinutes = defaults.object(forKey: "plan_reminder_minutes") as? Int ?? PlanReminder.defaultMinutes
        hourReminders = Set(defaults.stringArray(forKey: "hour_reminders") ?? [])
        customReminders = Set(defaults.stringArray(forKey: "custom_reminders") ?? [])
        prayerIntentions = Set(defaults.stringArray(forKey: "prayer_intentions") ?? [])
        tourSeen = Set(defaults.stringArray(forKey: "tour_seen") ?? [])
        recentSearches = defaults.stringArray(forKey: "recent_searches") ?? []
        let scale = defaults.double(forKey: "font_scale")
        fontScale = scale == 0 ? 1 : min(max(scale, Self.fontScales.lowerBound), Self.fontScales.upperBound)
        lastPosition = defaults.data(forKey: "last_position").flatMap { try? JSONDecoder().decode(ReadingPosition.self, from: $0) }
    }

    /** The time of an hour today (or on `date`) in minutes after midnight, following the sun when that is chosen. */
    func hourTime(_ hourId: String, fixed: Int, on date: CivilDate = CivilDate()) -> Int {
        SunSchedule.timeOn(hourId, fixed: fixed, place: place, sunTimes: sunTimes, tradition: currentTradition, date: date)
    }

    /** Whether this hour's time moves with the sun now. */
    func followsSun(_ hourId: String) -> Bool { sunTimes && place != nil && SunSchedule.follows(hourId) }

    /** Whether to play the opening animation: for someone who has never opened the app before, or on request. */
    var showsOpening: Bool { openingReplay || (!openingSeen && !welcomeSeen) }

    /** Onboarding is complete up to (but not including) the account step. */
    var readyForSignIn: Bool { welcomeSeen && termsAccepted && tradition != nil && style != nil }

    /** Whether the app itself opens. An account is optional: it only keeps progress in sync between devices. */
    func opensApp(signedIn: Bool) -> Bool { readyForSignIn && (signedIn || accountStepDone) }

    /** Clears everything tied to the signed-in person, keeping the device's choices (style, language, Church). */
    func clearPersonal() {
        lastPosition = nil
        tourSeen = []
        prayerIntroSeen = false
        prayerIntentions = []
    }

    /** Screens after onboarding can rely on these being set. */
    var currentTradition: Tradition { tradition ?? .easternOrthodox }
    var currentStyle: VisualStyle { style ?? .navyCream }

    func addRecentSearch(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        recentSearches = Array(([q] + recentSearches.filter { $0.caseInsensitiveCompare(q) != .orderedSame }).prefix(8))
    }
}
