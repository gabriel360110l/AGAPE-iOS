import SwiftUI

/**
 * The Prayer tab: the hours of prayer as painted cards, opened on the hour of now; the prayer rope and the Rosary; the
 * day of prayer and the names remembered; favourites; the services; the other prayers. The first visit explains the
 * hours and offers reminders (PrayerScreen.kt).
 */
struct PrayerView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var now = Date()
    @State private var showIntro = false

    private var lang: AppLanguage { theme.language }

    var body: some View {
        let c = theme.colors
        if let book = model.content.prayerBook(model.tradition) {
            let minutes = PrayerClock.minutesNow(now)
            let current = PrayerClock.current(book.hours, minutes: minutes)
            let prayers = model.content.listedPrayers(model.tradition)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Kicker(book.book[lang])
                        Text(theme.t("tab_prayer")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                    }
                    .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)

                    if !book.hours.isEmpty {
                        Kicker(theme.t("prayer_hours")).padding(.leading, 20).padding(.top, 4).padding(.bottom, 6)
                        HourPager(hours: book.hours, nowId: current?.id, now: minutes, prayedToday: prayedToday) { nav.open(.hour($0)) }
                    }

                    // Both ropes for everyone, as on Android; the user's own Church's first.
                    heading(theme.t("ropes_title"))
                    if model.tradition == .catholic {
                        RosaryCard().padding(.horizontal, 16).padding(.vertical, 6)
                        ChotkiCard().padding(.horizontal, 16).padding(.vertical, 6)
                    } else {
                        ChotkiCard().padding(.horizontal, 16).padding(.vertical, 6)
                        RosaryCard().padding(.horizontal, 16).padding(.vertical, 6)
                    }
                    StrugglesCard().padding(.horizontal, 16).padding(.vertical, 14)
                    HStack(alignment: .top, spacing: 12) {
                        ShortcutCard(icon: "clock", title: theme.t("day_title"), hint: theme.t("day_card_hint")) { nav.open(.prayerDay) }
                        ShortcutCard(icon: "heart", title: theme.t("intentions_title"), hint: theme.t("intentions_card_hint")) { nav.open(.intentions) }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    FastingCard().padding(.horizontal, 16).padding(.vertical, 6)

                    if !model.settings.prayerNotifications && model.settings.prayerIntroSeen {
                        AgapeCard {
                            Text(theme.t("prayer_notify_off")).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                            Button(theme.t("prayer_notify_enable")) { Task { await enableReminders(book.hours) } }
                                .buttonStyle(.borderless).tint(c.primary).padding(.top, 8)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 4)
                    }

                    let favHours = book.hours.filter { model.progress.isFavorite("hour:\($0.id)") }
                    let favPrayers = prayers.filter { model.progress.isFavorite("prayer:\($0.id)") }
                    if !favHours.isEmpty || !favPrayers.isEmpty {
                        heading(theme.t("prayer_favorites"))
                        ForEach(favHours) { h in row(h.name[lang], subtitle: h.time) { nav.open(.hour(h.id)) } }
                        ForEach(favPrayers) { p in row(p.title[lang], subtitle: p.subtitle?[lang]) { nav.open(.prayerText(p.id)) } }
                    }

                    if let extras = book.extras, !extras.isEmpty {
                        heading(theme.t("prayer_services")).padding(.top, 4)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(extras) { e in
                                    AgapeCard(padding: 16, action: { nav.open(.hour(e.id)) }) {
                                        // Two lines kept for both, so every card is the same size side by side.
                                        Text(e.name[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                            .lineLimit(2, reservesSpace: true)
                                        Text(e.subtitle?[lang] ?? "").textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                                            .lineLimit(2, reservesSpace: true).padding(.top, 4)
                                    }
                                    .frame(width: 200)
                                }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 4)
                        }
                    }

                    heading(theme.t("prayer_more")).padding(.top, 4)
                    ForEach(prayers) { p in row(p.title[lang], subtitle: p.subtitle?[lang]) { nav.open(.prayerText(p.id)) } }

                    VStack(spacing: 10) {
                        Ornament()
                        Text(book.intro[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                }
                .padding(.bottom, 24)
            }
            .defaultScrollAnchor(LaunchArguments.pageAt)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                now = Date()
                if !model.settings.prayerIntroSeen { showIntro = true }
            }
            // The countdown and the hour of now follow the clock while the page is open.
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    now = Date()
                }
            }
            .sheet(isPresented: $showIntro, onDismiss: { model.settings.prayerIntroSeen = true }) {
                PrayerIntroSheet(title: book.book[lang], intro: book.intro[lang]) {
                    Task {
                        await enableReminders(book.hours)
                        showIntro = false
                    }
                } onLater: {
                    showIntro = false
                }
            }
        }
    }

    /** The hours whose Amen was said today. */
    private var prayedToday: Set<String> {
        let today = Streaks.dayNumber(now)
        let refs = model.progress.activity.lazy.filter { $0.type == .prayedHour && $0.day == today }.map(\.ref)
        return Set(refs.map { $0.hasPrefix("hour:") ? String($0.dropFirst(5)) : $0 })
    }

    private func enableReminders(_ hours: [PrayerHour]) async {
        guard await Reminders.requestPermission() else { return }
        let s = model.settings
        s.prayerNotifications = true
        s.inactivityReminders = true
        s.dailyVerse = true
        if s.hourReminders.isEmpty { s.hourReminders = HourReminder.defaults(hours) }
        s.prayerIntroSeen = true
        Reminders.reschedule(settings: s, content: model.content)
    }

    private func heading(_ text: String) -> some View {
        Kicker(text).padding(.leading, 20).padding(.top, 20).padding(.bottom, 4)
    }

    private func row(_ title: String, subtitle: String?, action: @escaping () -> Void) -> some View {
        let c = theme.colors
        return Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/** A small card beside another: an icon, a title and what is behind it (ShortcutCard in PrayerScreen.kt). */
private struct ShortcutCard: View {
    @Environment(\.agape) private var theme
    let icon: String
    let title: String
    let hint: String
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        AgapeCard(padding: 16, action: action) {
            Image(systemName: icon).font(.system(size: 20, weight: .medium)).foregroundStyle(c.accent)
            Text(title).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                .lineLimit(2, reservesSpace: true).padding(.top, 10)
            Text(hint).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                .lineLimit(4, reservesSpace: true).padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
    }
}

/** The way to the prayer rope, on the Prayer tab and on Home. */
struct ChotkiCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let dutch = theme.language == .dutch
        AgapeCard(action: { nav.open(.chotki) }) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(dutch ? "Jezusgebed · Chotki" : "Jesus Prayer · Chotki")
                    Text(dutch ? "Interactief Gebedssnoer (33, 50 of 100 knopen)" : "Interactive Prayer Rope (33, 50 or 100 knots)")
                        .textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 6)
                    Text(dutch ? "Heer Jezus Christus, Zoon van God, ontferm U over mij, zondaar."
                         : "Lord Jesus Christ, Son of God, have mercy on me, a sinner.")
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                Spacer(minLength: 0)
                ChotkiMark().frame(width: 52, height: 52)
            }
        }
    }
}

/** The way to the Rosary with today's mysteries; Catholic only, on the Prayer tab and on Home. */
struct RosaryCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        AgapeCard(action: { nav.open(.hour(RosaryView.id)) }) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(theme.t("rosary_title"))
                    Text(MysterySet.today.title[theme.language]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 6)
                    Text(theme.t("rosary_card_body")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                Spacer(minLength: 0)
                RosaryMark().frame(width: 56, height: 56)
            }
        }
    }
}

/** First visit: what the hours are, and an invitation to turn on reminders. */
private struct PrayerIntroSheet: View {
    @Environment(\.agape) private var theme
    let title: String
    let intro: String
    let onEnable: () -> Void
    let onLater: () -> Void

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 10) {
                Flame(size: 48)
                Kicker(theme.t("tour_kicker_prayer"))
                Text(theme.t("prayer_intro_title", title)).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).multilineTextAlignment(.center)
                Text(theme.t("tour_prayer_body")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).multilineTextAlignment(.center)
                Text(intro).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).multilineTextAlignment(.center)
                Ornament().padding(.vertical, 8)
                Text(theme.t("prayer_notify_title")).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                Text(theme.t("prayer_notify_body")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).multilineTextAlignment(.center)
                PrimaryButton(title: theme.t("prayer_notify_enable"), action: onEnable).padding(.top, 8)
                Button(theme.t("not_now"), action: onLater).buttonStyle(.borderless).tint(c.primary)
            }
            .padding(24)
        }
        .presentationDetents([.large])
        .agapeSheetBackground()
    }
}
