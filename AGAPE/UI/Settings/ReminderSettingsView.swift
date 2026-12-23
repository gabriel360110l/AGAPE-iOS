import SwiftUI

/**
 * My day of prayer (PrayerDayScreen.kt): each hour of the prayer book with its time and its bell, the hours by
 * sunrise and sunset, own prayer moments, the church bell to test, the daily verse and streak, and the beads: the wait
 * on each bead, vibration and the Fatima prayer. (Do Not Disturb has no iOS counterpart an app may switch on.)
 */
struct ReminderSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    @State private var editing: CustomReminder?
    @State private var adding = false
    @State private var rang = false
    @State private var choosePlace = false

    var body: some View {
        let s = model.settings
        let c = theme.colors
        let lang = theme.language
        let dutch = lang == .dutch
        let book = model.content.prayerBook(model.tradition)
        Form {
            Group {
                Section {
                    Toggle(isOn: Binding(get: { s.prayerNotifications }, set: { on in
                        Task { await Reminders.setHours(on, settings: s, content: model.content) }
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.t("settings_notify_hours"))
                            Text(theme.t("day_reminders_hint")).font(.footnote).foregroundStyle(c.inkMuted)
                        }
                    }
                    Button {
                        Task { await Reminders.sendTest(lang) }
                        rang = true
                    } label: {
                        // Too wide for the place of an icon: as a label it would stick out of the column of words.
                        HStack(spacing: 10) {
                            Image(systemName: rang ? "bell.and.waves.left.and.right.fill" : "bell.and.waves.left.and.right")
                            Text(theme.t("day_test_bell"))
                        }
                    }
                } header: {
                    Text(theme.t("day_reminders"))
                }

                if let book {
                    Section {
                        ForEach(book.hours) { hour in
                            HourReminderRow(hour: hour)
                        }
                    } header: {
                        Text("\(theme.t("day_hours")) · \(book.book[lang])")
                    } footer: {
                        Text(theme.t(s.sunTimes && s.place != nil ? "day_hours_sun_hint" : "day_hours_hint"))
                    }
                }

                Section {
                    Toggle(isOn: Binding(get: { s.sunTimes }, set: { on in
                        s.sunTimes = on
                        if on && s.place == nil { choosePlace = true }
                        Reminders.reschedule(settings: s, content: model.content)
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.t("day_sun_toggle"))
                            Text(theme.t("day_sun_hint")).font(.footnote).foregroundStyle(c.inkMuted)
                        }
                    }
                    if let place = s.place {
                        Button { choosePlace = true } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.label).foregroundStyle(c.ink)
                                    let sun = SunTimes.of(CivilDate(), latitude: place.latitude, longitude: place.longitude)
                                    Text(theme.t("day_sun_today", clock(sun.sunrise), clock(sun.sunset)))
                                        .font(.footnote).foregroundStyle(c.inkMuted)
                                }
                                Spacer()
                                Text(theme.t("day_place_change")).foregroundStyle(c.primary)
                            }
                        }
                    } else if s.sunTimes {
                        Button(theme.t("day_place_choose")) { choosePlace = true }
                    }
                } header: {
                    Text(theme.t("day_sun"))
                }

                Section {
                    let custom = CustomReminder.all(s)
                    ForEach(custom) { r in
                        Button { editing = r } label: {
                            HStack {
                                Text(r.label.isEmpty ? theme.t("moment_default") : r.label).foregroundStyle(c.ink)
                                Spacer()
                                Text(clockText(r.hour * 60 + r.minute)).monospacedDigit().foregroundStyle(c.primary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        let ids = Set(offsets.map { custom[$0].id })
                        s.customReminders = s.customReminders.filter { v in !ids.contains { v.hasPrefix($0 + "|") } }
                        Reminders.reschedule(settings: s, content: model.content)
                    }
                    Button { adding = true } label: {
                        Label(theme.t("day_moment_add"), systemImage: "plus")
                    }
                } header: {
                    Text(theme.t("day_moments"))
                } footer: {
                    Text(theme.t("day_moments_hint"))
                }

                Section {
                    Toggle(isOn: Binding(get: { s.dailyVerse }, set: { on in Task { await setDaily(on) { s.dailyVerse = $0 } } })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dutch ? "Vers van de dag" : "Verse of the day")
                            Text(dutch ? "Elke ochtend het vers van vandaag, helemaal uitgeschreven." : "Today's verse every morning, written out in full.")
                                .font(.footnote).foregroundStyle(c.inkMuted)
                        }
                    }
                    if s.dailyVerse {
                        timePicker(dutch ? "Tijdstip" : "Time", minutes: s.verseMinutes) { s.verseMinutes = $0 }
                    }
                    Toggle(isOn: Binding(get: { s.streakReminder }, set: { on in Task { await setDaily(on) { s.streakReminder = $0 } } })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dutch ? "Reeks vasthouden" : "Keep your streak")
                            Text(dutch ? "Een herinnering 's avonds, alleen op dagen dat je nog niet gelezen of gebeden hebt."
                                 : "An evening reminder, only on days you have not read or prayed yet.")
                                .font(.footnote).foregroundStyle(c.inkMuted)
                        }
                    }
                    if s.streakReminder {
                        timePicker(dutch ? "Tijdstip" : "Time", minutes: s.streakMinutes) { s.streakMinutes = $0 }
                    }
                } header: {
                    Text(dutch ? "Elke dag" : "Every day")
                }

                Section {
                    Toggle(isOn: Binding(get: { s.inactivityReminders }, set: { on in
                        s.inactivityReminders = on
                        Reminders.reschedule(settings: s, content: model.content)
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.t("settings_notify_inactive"))
                            Text(theme.t("settings_notify_inactive_hint")).font(.footnote).foregroundStyle(c.inkMuted)
                        }
                    }
                }

                Section {
                    toggle("day_pace_toggle", "day_pace_hint", Binding(get: { s.paceWait }, set: { s.paceWait = $0 }))
                    toggle("day_vibrate_toggle", "day_vibrate_hint", Binding(get: { s.prayerVibration }, set: { s.prayerVibration = $0 }))
                    if s.prayerVibration {
                        toggle("day_quiet_markers_toggle", "day_quiet_markers_hint", Binding(get: { s.quietMarkers }, set: { s.quietMarkers = $0 }))
                    }
                    if model.tradition == .catholic {
                        toggle("day_fatima_toggle", "day_fatima_hint", Binding(get: { s.rosaryFatima }, set: { s.rosaryFatima = $0 }))
                    }
                } header: {
                    Text(theme.t("day_beads"))
                }
            }
            .listRowBackground(c.surface)
        }
        .tint(c.primary)
        .scrollContentBackground(.hidden)
        .glowGround()
        .navigationTitle(theme.t("day_title"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { CustomReminderSheet(existing: nil) }
        .sheet(isPresented: $choosePlace) { PlaceSheet() }
        .sheet(item: $editing) { CustomReminderSheet(existing: $0) }
    }

    private func toggle(_ title: String, _ hint: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.t(title))
                Text(theme.t(hint)).font(.footnote).foregroundStyle(theme.colors.inkMuted)
            }
        }
    }

    private func clock(_ minutes: Double?) -> String {
        guard let minutes else { return "—" }
        return clockText(Int(minutes))
    }

    private func timePicker(_ title: String, minutes: Int, set: @escaping (Int) -> Void) -> some View {
        DatePicker(title, selection: Binding(get: {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        }, set: { d in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: d)
            set((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            Reminders.reschedule(settings: model.settings, content: model.content)
        }), displayedComponents: .hourAndMinute)
    }

    /** Turns the verse or streak notification on (after asking permission) or off. */
    private func setDaily(_ on: Bool, _ apply: (Bool) -> Void) async {
        if on { guard await Reminders.requestPermission(theme.language) else { return } }
        apply(on)
        Reminders.reschedule(settings: model.settings, content: model.content)
    }
}

/** One hour: the time it rings, which may differ from the hour's own, and the bell that turns its reminder on or off. */
private struct HourReminderRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let hour: PrayerHour

    private var reminder: HourReminder? {
        model.settings.hourReminders.lazy.compactMap(HourReminder.decode).first { $0.hourId == hour.id }
    }

    var body: some View {
        let c = theme.colors
        let name = hour.name[theme.language]
        let rings = reminder ?? HourReminder(hour)
        let on = model.settings.prayerNotifications && reminder != nil
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let subtitle = hour.subtitle?[theme.language], !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(c.inkMuted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let rings { time(rings) }
            Button { set(on ? nil : rings) } label: {
                Image(systemName: on ? "bell.fill" : "bell")
                    .foregroundStyle(on ? c.primary : c.inkFaint)
                    .frame(width: 32, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(theme.t(on ? "prayer_reminder_on" : "prayer_reminder_off", name))
        }
    }

    /** A tap changes the time, which also turns the reminder on; an hour that follows the sun has no time to choose. */
    @ViewBuilder
    private func time(_ r: HourReminder) -> some View {
        if model.settings.followsSun(hour.id) {
            let t = clockText(model.settings.hourTime(hour.id, fixed: r.hour * 60 + r.minute))
            HStack(spacing: 4) {
                Image(systemName: "sun.max").font(.footnote).foregroundStyle(theme.colors.accent)
                Text(t).monospacedDigit().foregroundStyle(theme.colors.accentText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(theme.t("day_follows_sun")), \(t)")
        } else {
            DatePicker(hour.name[theme.language], selection: Binding(get: { date(r) }, set: { d in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: d)
                set(HourReminder(hourId: hour.id, hour: parts.hour ?? r.hour, minute: parts.minute ?? r.minute))
            }), displayedComponents: .hourAndMinute)
            .labelsHidden()
            .fixedSize()
        }
    }

    private func date(_ r: HourReminder) -> Date {
        Calendar.current.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: Date()) ?? Date()
    }

    private func set(_ new: HourReminder?) {
        let s = model.settings
        var all = s.hourReminders.filter { !$0.hasPrefix(hour.id + "@") }
        if let new { all.insert(new.encoded) }
        s.hourReminders = all
        if new != nil, !s.prayerNotifications {
            // Asks permission first; without it the bell stays off and only the time is kept.
            Task { await Reminders.setHours(true, settings: s, content: model.content) }
        } else {
            Reminders.reschedule(settings: s, content: model.content)
        }
    }
}

/** Add or change an own reminder: a label and a time. */
struct CustomReminderSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let existing: CustomReminder?

    @State private var label = ""
    @State private var time = Date()

    var body: some View {
        let dutch = theme.language == .dutch
        NavigationStack {
            Form {
                Group {
                    TextField(theme.t("day_moment_name"), text: $label)
                        .onChange(of: label) { _, new in if new.count > 40 { label = String(new.prefix(40)) } }
                    DatePicker(dutch ? "Tijdstip" : "Time", selection: $time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                }
                .listRowBackground(theme.colors.surface)
            }
            .scrollContentBackground(.hidden)
            .tint(theme.colors.primary)
            .navigationTitle(theme.t(existing == nil ? "day_moment_add" : "day_moment"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(theme.t("cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(dutch ? "Opslaan" : "Save") { Task { await save() } } }
            }
        }
        .presentationDetents([.medium, .large])
        .agapeSheetBackground()
        .onAppear {
            label = existing?.label ?? ""
            let h = existing?.hour ?? 12, m = existing?.minute ?? 0
            time = Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
        }
    }

    private func save() async {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let clean = label.trimmingCharacters(in: .whitespaces)
        let reminder = CustomReminder(id: existing?.id ?? String(UUID().uuidString.prefix(8)).lowercased(),
                                      hour: parts.hour ?? 12, minute: parts.minute ?? 0,
                                      label: clean)
        let s = model.settings
        s.customReminders = s.customReminders.filter { !$0.hasPrefix(reminder.id + "|") }.union([reminder.encoded])
        // Asked while the sheet is still there: a sheet on its way out would take the question with it.
        let allowed = await Reminders.requestPermission(theme.language)
        dismiss()
        guard allowed else { return }
        s.prayerNotifications = true
        Reminders.reschedule(settings: s, content: model.content)
    }
}

/** A time of day, minutes after midnight, as 05:30: so Android writes it, and so do the app's own time pickers on every phone. */
func clockText(_ minutes: Int) -> String {
    let m = ((minutes % 1440) + 1440) % 1440
    return String(format: "%02d:%02d", m / 60, m % 60)
}

/** Where the sun times are computed for: the phone's rough location, or one of the cities (PlaceDialog on Android). */
struct PlaceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false
    @State private var locating = false

    var body: some View {
        let c = theme.colors
        NavigationStack {
            List {
                Button {
                    locating = true
                    Task {
                        let found = await RoughLocation.find(label: theme.t("day_place_here"))
                        locating = false
                        if let found { pick(found) } else { failed = true }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "location").foregroundStyle(c.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.t("day_place_here")).foregroundStyle(c.primary)
                            Text(theme.t(failed ? "day_place_failed" : "day_place_here_hint"))
                                .font(.footnote).foregroundStyle(failed ? c.danger : c.inkMuted)
                        }
                        Spacer()
                        if locating { ProgressView() }
                    }
                }
                .disabled(locating)
                .listRowBackground(c.surface)
                Section {
                    ForEach(Place.cities, id: \.label) { place in
                        Button { pick(place) } label: { Text(place.label).foregroundStyle(c.ink) }
                    }
                }
                .listRowBackground(c.surface)
            }
            .scrollContentBackground(.hidden)
            .glowGround()
            .tint(c.primary)
            .navigationTitle(theme.t("day_place_choose"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(theme.t("cancel")) { dismiss() } }
            }
        }
        .softTopEdge()
    }

    private func pick(_ place: Place) {
        let s = model.settings
        s.place = place
        s.sunTimes = true
        Reminders.reschedule(settings: s, content: model.content)
        dismiss()
    }
}
