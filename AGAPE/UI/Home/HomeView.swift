import Combine
import SwiftUI
import UIKit

/** Cream on the photograph, in both light and dark. */
private let onBackdrop = Color(argb: 0xFFF4EEE3)
/** The gold of the day header and the Easter greeting on the photograph (Fixed.paleGold). */
private let paleGold = Color(argb: 0xFFF3D98B)
/** Near-black used to keep the verse readable on a bright photograph. */
private let backdropInk = Color(argb: 0xFF0E0B09)
/** A warm brown veil for light mode, so the photograph is not covered by a black slab. */
private let backdropWarm = Color(argb: 0xFF3A2C24)

/**
 * Home: the day over the picture of the day (date, feast or saint, fasting, the Easter greeting), the three things to
 * do (read on, pray the hour, the prayer rope or the Rosary), then the verse of the day, the readings, the plan and
 * the progress. The same order as the Android Home screen (design phase 4).
 */
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var today = CivilDate()
    @State private var verseText: String?
    @State private var showSettings = false
    @State private var showHelp = false
    @State private var showDayStatus = false
    /** The Byzantine readings from orthocal.info, for Orthodox days the bundled calendar has none for. */
    @State private var onlineReadings: [Passage] = []
    /** The saint and the readings of the day, worked out off the main thread once per day, Church and language. */
    @State private var saint: SaintOfDay?
    @State private var readings: [Passage] = []
    /** The Church's prayer book, read off the main thread (it is several hundred kB), for the hour of now. */
    @State private var prayerBook: PrayerBook?

    private var tradition: Tradition { model.tradition }
    private var lang: AppLanguage { model.language }
    private var verseRef: Passage? { model.content.verseOfDay(tradition, today.date).flatMap(Passage.parse) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 0) {
                hero
                mainActions
                    .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 6)
                verseCard
                    .padding(.horizontal, 16).padding(.vertical, 6)
                ReadingsCard(readings: readings.isEmpty ? onlineReadings : readings) { p in
                    nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                }
                .padding(.horizontal, 16).padding(.vertical, 6)

                PlanCard()
                    .padding(.horizontal, 16).padding(.vertical, 6)

                // The Bible Journey: the next level, with the lamp, hearts and talents.
                JourneyHomeCard()
                    .padding(.horizontal, 16).padding(.vertical, 6)

                progress

                if let icon = saint?.icon {
                    Text(theme.t("icon_credit", icon.title, icon.licence))
                        .textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24).padding(.top, 12)
                }
                if let b = model.content.background(for: today.date, tradition: model.tradition) {
                    // CC BY and CC BY-SA ask for the author's name with the licence.
                    let artist = b.artist ?? ""
                    Text(artist.isEmpty || !b.licence.hasPrefix("CC BY")
                         ? theme.t("home_background_credit", b.title, b.licence)
                         : theme.t("home_background_credit_by", b.title, artist, b.licence))
                        .textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24).padding(.vertical, 12)
                }
            }
            .padding(.bottom, 28)
        }
        .ignoresSafeArea(edges: .top)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(isPresented: $showSettings) { QuickSettingsView() }
        .sheet(isPresented: $showHelp) {
            NavigationStack {
                HelpView().toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button(theme.t("close")) { showHelp = false } }
                }
            }
            .agapeSheetBackground()
        }
        .sheet(isPresented: $showDayStatus) {
            DayStatusSheet(status: dayStatus, tradition: tradition) { showDayStatus = false; nav.tab = .calendar }
        }
        .task(id: tradition) {
            await model.content.preloadPrayerBook(tradition)
            guard !Task.isCancelled else { return }
            prayerBook = model.content.loadedPrayerBook(tradition)
        }
        .task(id: "\(verseRef?.description ?? "")-\(lang.tag)") {
            guard let ref = verseRef else { return }
            verseText = await model.bible.passageText(ref, lang)
        }
        .task(id: "\(today)|\(tradition.rawValue)|\(lang.tag)") {
            let saints = model.saints, tradition = self.tradition, lang = self.lang, today = self.today
            let (foundSaint, bundled) = await Task.detached(priority: .userInitiated) { () -> (SaintOfDay?, [Passage]) in
                var seen = Set<String>()
                let readings = saints.day(tradition, today).readings
                    .compactMap { $0.ref.flatMap(Passage.parse) }
                    .filter { seen.insert($0.description).inserted }
                return (saints.forDate(tradition, lang, today), readings)
            }.value
            guard !Task.isCancelled else { return }
            saint = foundSaint
            readings = bundled
            // As on Android, the readings of the day come from orthocal.info (EO) or api.coptic.io (OO) when online.
            onlineReadings = []
            guard readings.isEmpty, tradition != .catholic else { return }
            let found = await OnlineReadings.forDay(tradition, today, books: model.content.books) ?? []
            guard !Task.isCancelled else { return }
            var seen = Set<String>()
            onlineReadings = found.map(\.passage).filter { seen.insert($0.description).inserted }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = CivilDate()
        }
    }

    // MARK: Verse of the day, over the picture of the day

    private var quoted: String? {
        // The verse may open or close a quotation of its own; the page supplies the outer quotes.
        verseText.map { "“\($0.trimmingCharacters(in: CharacterSet(charactersIn: " “”\"")))”" }
    }


    private var dayStatus: LiturgicalDayStatus { LiturgicalCalendar.dayStatus(tradition, today) }

    private var verseLabel: String { verseRef.map { model.content.passageLabel($0, lang) } ?? "" }

    private var dateLine: String {
        let f = DateFormatter()
        f.locale = lang.locale
        f.dateStyle = .full
        let s = f.string(from: today.date)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private var hero: some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 0) {
            // The church on the left, help and settings high on the right; under them, whether today is a feast or a fast.
            HStack(alignment: .center, spacing: 10) {
                BackdropPill(mark: .cross, tradition: tradition, text: theme.t(tradition.nameKey), edge: onBackdrop.opacity(0.28)) {
                    showSettings = true
                }
                Spacer()
                GlassGroup(spacing: 10) {
                    HStack(spacing: 10) {
                        RoundGlassButton(systemImage: "questionmark", label: theme.t("home_help")) { showHelp = true }
                        RoundGlassButton(systemImage: "gearshape", label: theme.t("home_profile")) { showSettings = true }
                    }
                }
            }
            dayHeader.padding(.top, 72)
            BackdropPill(mark: .status(dayStatus.kind), tradition: tradition, text: dayStatus.badge[lang],
                         edge: dayStatus.kind == .feast ? c.accent.opacity(0.7) : onBackdrop.opacity(0.30)) {
                showDayStatus = true
            }
            .padding(.top, 18)
            if ChurchCalendar.isPaschalSeason(tradition, today) {
                Text(theme.t(tradition == .catholic ? "home_paschal_catholic" : "home_paschal_orthodox"))
                    .textRole(theme.type.titleLarge).foregroundStyle(paleGold).padding(.top, 18)
            }
            Spacer().frame(height: 64)
        }
        .padding(.horizontal, 24)
        .padding(.top, 64)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                c.isDark ? backdropInk : c.background
                BundledImage(path: model.content.background(for: today.date, tradition: model.tradition)?.file)
                heroFade(page: c.background, dark: c.isDark)
            }
            .clipped()
        }
        .environment(\.colorScheme, .dark)
    }

    /**
     * Dark mode keeps a deep scrim so the cream type stays readable.
     * Light mode only warms the type, then lets the photograph dissolve into the page colour
     * instead of ending in a near-black band.
     */
    private func heroFade(page: Color, dark: Bool) -> some View {
        ZStack {
            if dark {
                LinearGradient(stops: [
                    .init(color: backdropInk.opacity(0.55), location: 0),
                    .init(color: backdropInk.opacity(0.42), location: 0.42),
                    .init(color: backdropInk.opacity(0.18), location: 0.68),
                    .init(color: backdropInk.opacity(0.72), location: 0.88),
                    .init(color: page, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(stops: [
                    .init(color: backdropWarm.opacity(0.52), location: 0),
                    .init(color: backdropWarm.opacity(0.34), location: 0.38),
                    .init(color: backdropWarm.opacity(0.10), location: 0.62),
                    .init(color: .clear, location: 0.78),
                ], startPoint: .top, endPoint: .bottom)
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.55),
                    .init(color: page.opacity(0.28), location: 0.72),
                    .init(color: page.opacity(0.72), location: 0.86),
                    .init(color: page, location: 0.96),
                ], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    // MARK: The day

    /** The date, and under it the feast or saint of the day; the saint opens the calendar on today. */
    private var dayHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(theme.t("home_today"), color: onBackdrop.opacity(0.8))
            Text(dateLine).textRole(theme.type.headlineSmall).foregroundStyle(onBackdrop)
                .accessibilityAddTraits(.isHeader).padding(.top, 4)
            Rectangle().fill(paleGold).frame(width: 32, height: 2).padding(.top, 12)
            if let saint {
                Button { nav.tab = .calendar } label: {
                    HStack(spacing: 12) {
                        if saint.icon != nil {
                            SaintIcon(icon: saint.icon, name: saint.name, width: 48)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Kicker(theme.t(saint.isFeast ? "saint_feast" : "home_saint"), color: paleGold)
                            Text(saint.name).textRole(theme.type.titleLarge).foregroundStyle(onBackdrop)
                                .lineLimit(2).multilineTextAlignment(.leading)
                            if !saint.others.isEmpty {
                                Text(theme.t("home_saint_also", saint.others.joined(separator: ", ")))
                                    .textRole(theme.type.bodySmall).foregroundStyle(onBackdrop.opacity(0.85)).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").foregroundStyle(onBackdrop.opacity(0.85))
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 12)
            }
        }
    }

    // MARK: The three things to do

    private var currentHour: PrayerHour? {
        // Never reads the file here: body runs on the main thread. Until the book is in, the action waits for it.
        (prayerBook?.tradition == tradition ? prayerBook : model.content.loadedPrayerBook(tradition))
            .flatMap { PrayerClock.current($0.hours, minutes: PrayerClock.minutesNow()) }
    }

    /** The hour's time: the person's own reminder time for it, or the prayer book's. */
    private func timeLine(_ hour: PrayerHour) -> String? {
        let own = model.settings.hourReminders.compactMap(HourReminder.decode).first { $0.hourId == hour.id }
        guard let fixed = own.map({ $0.hour * 60 + $0.minute }) ?? hour.minutes else { return nil }
        let minutes = model.settings.hourTime(hour.id, fixed: fixed, on: today)
        var parts = DateComponents()
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        guard let date = Calendar.current.date(from: parts) else { return nil }
        let f = DateFormatter()
        f.locale = lang.locale
        f.timeStyle = .short
        return f.string(from: date)
    }

    private var mainActions: some View {
        let c = theme.colors
        let pos = model.settings.lastPosition
        let hour = currentHour
        let hourLine = hour.map { h in timeLine(h).map { theme.t("home_action_pray_hour", h.name[lang], $0) } ?? h.name[lang] }
        return AgapeCard(padding: 0) {
            VStack(spacing: 0) {
                MainActionRow(title: theme.t("home_action_read"),
                              detail: pos.map { theme.t("home_action_read_on", "\(model.content.bookName($0.book, lang)) \($0.chapter)") }
                                  ?? theme.t("home_start_reading")) {
                    Image(systemName: "book").font(.system(size: 20)).foregroundStyle(c.primary)
                } action: {
                    if let pos { nav.open(.reader(book: pos.book, chapter: pos.chapter, verse: pos.verse)) } else { nav.tab = .bible }
                }
                Hairline().padding(.leading, 72)
                MainActionRow(title: theme.t("home_action_pray"), detail: hourLine ?? theme.t("home_action_pray_day")) {
                    Image(systemName: "flame").font(.system(size: 20)).foregroundStyle(c.primary)
                } action: {
                    if let hour { nav.open(.hour(hour.id)) } else { nav.tab = .prayer }
                }
                Hairline().padding(.leading, 72)
                if tradition == .catholic {
                    MainActionRow(title: theme.t("rosary_title"), detail: theme.t("home_rosary_today", MysterySet.today.title[lang])) {
                        RosaryMark().frame(width: 28, height: 28)
                    } action: { nav.open(.hour(RosaryView.id)) }
                } else {
                    MainActionRow(title: theme.t("rope_chotki"),
                                  detail: theme.t(tradition == .easternOrthodox ? "rope_chotki_sub" : "rope_sub_jesus_prayer")) {
                        ChotkiMark().frame(width: 28, height: 28)
                    } action: { nav.open(.chotki) }
                }
            }
        }
        .clipShape(theme.cardShape)
    }

    // MARK: Verse of the day

    private var verseCard: some View {
        let c = theme.colors
        return AgapeCard {
            VStack(alignment: .leading, spacing: 0) {
                Kicker(theme.t("home_verse_of_day"))
                Text(quoted ?? "…").textRole(theme.type.scripture).foregroundStyle(c.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .animation(.easeInOut, value: quoted)
                Text(verseLabel).textRole(theme.type.titleSmall.weight(600)).foregroundStyle(c.inkMuted).padding(.top, 8)
                HStack(spacing: 8) {
                    Button {
                        if let r = verseRef { nav.open(.reader(book: r.book, chapter: r.chapter, verse: r.startVerse ?? 0)) }
                    } label: {
                        Text(theme.t("home_read")).textRole(theme.type.labelLarge).foregroundStyle(c.onPrimary)
                            .padding(.horizontal, 24).padding(.vertical, 12)
                            .background(c.primary, in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    if let quoted {
                        ShareLink(item: "\(quoted)\n— \(verseLabel)", subject: Text(theme.t("home_share_via"))) {
                            Text(theme.t("home_share")).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                                .padding(.horizontal, 24).padding(.vertical, 12)
                                .background(c.surface, in: Capsule())
                                .overlay(Capsule().strokeBorder(c.line, lineWidth: 1))
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var progress: some View {
        let total = model.content.canon(tradition, lang).reduce(0) { $0 + $1.chapterCount(lang) }
        let p = model.progress
        return HomeSection(title: theme.t("home_progress")) {
            HStack(alignment: .lastTextBaseline) {
                Stat(value: "\(p.currentStreak)", label: theme.t("home_stat_streak"))
                Spacer()
                Stat(value: "\(p.chaptersRead)/\(total)", label: theme.t("home_stat_read"))
                Spacer()
                Stat(value: "\(p.hoursPrayed)", label: theme.t("home_stat_prayed"))
            }
            .padding(.top, 6)
        }
    }

}

/** One of the three main actions on Home: a mark, a title, a line saying what it opens. */
private struct MainActionRow<Mark: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    let detail: String
    @ViewBuilder var mark: Mark
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            HStack(spacing: 12) {
                mark
                    .frame(width: 44, height: 44)
                    .background(c.primary.opacity(0.10), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                    Text(detail).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/** A small uppercase title over a group, as in a printed book. */
private struct HomeSection<Content: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker(title, color: theme.colors.inkMuted)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24).padding(.vertical, 12)
    }
}

private struct Stat: View {
    @Environment(\.agape) private var theme
    let value: String
    let label: String

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text(value).textRole(theme.type.headlineMedium.weight(600)).foregroundStyle(theme.colors.ink)
            Text(label).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
        }
    }
}

/** A dark pill over the picture with a symbol in the accent colour: the church, and today's feast or fast. */
private struct BackdropPill: View {
    enum Mark { case cross, status(DayObservanceKind) }

    @Environment(\.agape) private var theme
    let mark: Mark
    let tradition: Tradition
    let text: String
    let edge: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                switch mark {
                case .cross: CrossMark(tradition: tradition, size: 15, color: theme.colors.accent)
                case let .status(kind): DayStatusMark(kind: kind, tradition: tradition, size: 14, color: theme.colors.accent)
                }
                Text(text).textRole(theme.type.labelMedium).foregroundStyle(onBackdrop.opacity(0.95)).lineLimit(1)
            }
            .padding(.horizontal, 13).padding(.vertical, 7)
            .background(Color.black.opacity(0.4), in: Capsule())
            .overlay(Capsule().strokeBorder(edge, lineWidth: 0.8))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/** What today's feast or fast means, with the way to the calendar. */
private struct DayStatusSheet: View {
    @Environment(\.agape) private var theme
    let status: LiturgicalDayStatus
    let tradition: Tradition
    let openCalendar: () -> Void

    private var rule: FastRule { Fasting.rule(tradition, CivilDate()) }

    /** The explanation of a day's fast, the same texts as Android's DayStatusDialog. */
    static func fastInfoKey(_ level: FastLevel, _ tradition: Tradition) -> String {
        switch level {
        case .none: "fast_info_none"
        case .fastFree: "fast_info_free"
        case .abstinence: tradition == .catholic ? "fast_info_abstinence" : "fast_info_cheesefare"
        case .fish, .wineOil:
            switch tradition {
            case .easternOrthodox: "fast_info_fast_eo"
            case .orientalOrthodox: "fast_info_fast_oo"
            case .catholic: "fast_info_abstinence"
            }
        case .strict, .total: tradition == .catholic ? "fast_info_strict_rc" : "fast_info_strict"
        }
    }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        ScrollView {
        VStack(alignment: .leading, spacing: 10) {
            DayStatusMark(kind: status.kind, tradition: tradition, size: 28, color: c.accent)
            Text(status.title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(status.badge[lang]).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
            Text(status.description[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
            // What the fast of the day asks, and the general guideline (DayStatusDialog on Android).
            Text(theme.t(Self.fastInfoKey(rule.level, tradition))).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
            if rule.level == .fish {
                Text(theme.t("fast_info_fish")).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(theme.t(tradition == .catholic ? "fast_guideline_rc" : "fast_guideline"))
                .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
            if tradition == .easternOrthodox {
                Text(theme.t("fast_new_calendar")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            PrimaryButton(title: theme.t("home_open_calendar"), action: openCalendar)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(c.background)
    }
}

/** A round glass button over the picture: help and settings. */
private struct RoundGlassButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(onBackdrop)
                .frame(width: 46, height: 46)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .agapeGlass(.clear, in: Circle(), interactive: true)
        .accessibilityLabel(label)
    }
}

/** The day's readings, labelled as in the lectionary: Law and Prophets, Psalm, Gospel, Apostle. Folds away. */
private struct ReadingsCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let readings: [Passage]
    let onOpen: (Passage) -> Void
    @State private var open = true

    var body: some View {
        let c = theme.colors
        AgapeCard(padding: 0) {
            Button { withAnimation(.snappy) { open.toggle() } } label: {
                HStack(spacing: 12) {
                    Capsule().fill(c.primary).frame(width: 3, height: 22)
                    Text(theme.t("home_readings")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    Spacer()
                    Image(systemName: "chevron.down").foregroundStyle(c.inkMuted).rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if open {
                VStack(spacing: 0) {
                    if readings.isEmpty {
                        Text(theme.t("home_readings_offline")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20).padding(.bottom, 14)
                    }
                    ForEach(Array(readings.enumerated()), id: \.element) { i, p in
                        if i > 0 { Hairline().padding(.horizontal, 20) }
                        Button { onOpen(p) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Kicker(theme.t(label(for: p)), color: c.inkMuted)
                                    Text(model.content.passageLabel(p, theme.language))
                                        .textRole(theme.type.headlineSmall.weight(600)).foregroundStyle(c.ink)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                            }
                            .padding(.horizontal, 20).padding(.vertical, 14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipShape(theme.cardShape)
    }

    private static let gospels: Set<String> = ["MAT", "MRK", "LUK", "JHN"]

    private func label(for p: Passage) -> String {
        if p.book == "PSA" { return "home_reading_psalm" }
        if Self.gospels.contains(p.book) { return "home_reading_gospel" }
        if model.content.book(p.book)?.testament == .NT { return "home_reading_apostle" }
        return "home_reading_law"
    }
}

/**
 * The active reading plan and the next day, with "All plans" above it to the whole catalogue; without an active plan
 * the plan recommended for this period of the church year, or else an invitation to start one (Android's Home).
 */
private struct PlanCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    /** "Your reading plan" with "All plans" beside it, to the whole catalogue. */
    private var header: some View {
        HStack(alignment: .center) {
            Kicker(theme.t("home_plan"), color: theme.colors.inkMuted)
            Spacer()
            Button { nav.open(.plans) } label: {
                HStack(spacing: 3) {
                    Text(theme.t("plans_all"))
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                }
                .textRole(theme.type.labelLarge)
                .padding(.vertical, 6).padding(.leading, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless).tint(theme.colors.primary)
        }
        .padding(.horizontal, 4)
    }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let active = model.progress.activePlan
        if let active, let plan = model.content.plan(active.planId) {
            let total = model.content.planDays(plan, model.tradition, lang).count
            let next = PlanEngine.nextDay(total, completed: active.completedDays)
            VStack(alignment: .leading, spacing: 6) {
                header
                AgapeCard(action: { nav.open(.plan(plan.id)) }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(plan.title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                            Text(next.map { theme.t("plan_day_of", $0, total) } ?? theme.t("plan_finished"))
                                .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            ProgressLine(value: Double(active.completedDays.count) / Double(max(total, 1))).padding(.top, 10)
                        }
                        Spacer(minLength: 12)
                        Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                    }
                }
            }
        } else if let rec = model.content.recommendedPlan(model.tradition, CivilDate()) {
            // Without a plan being followed, Home offers the one for this period of the church year.
            VStack(alignment: .leading, spacing: 6) {
                header
                RecommendedPlanCard(rec: rec)
            }
        } else {
            AgapeCard(action: { nav.open(.plans) }) {
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Kicker(theme.t("home_plan"), color: c.inkMuted)
                        Text(theme.t("home_plan_start")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 6)
                        Text(theme.t("home_plan_start_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    Spacer(minLength: 12)
                    Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                }
            }
        }
    }
}
