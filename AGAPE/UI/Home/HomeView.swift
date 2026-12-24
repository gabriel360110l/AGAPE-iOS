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
    /** The time the hour to pray goes by; set anew each time Home or the app comes back. */
    @State private var now = Date()
    /** The day as it was last worked out; it stays on screen while another language is being prepared. */
    @State private var prepared: HomeDay?
    /** Today's verse on today's picture, ready to share as an image. */
    @State private var versePicture: UIImage?
    @State private var showSettings = LaunchArguments.settings
    @State private var showHelp = false
    @State private var showDayStatus = false
    /** What the clock stands on: the photograph, with Home at its top or on its way past it, and then the page below. */
    private enum BehindClock { case photo, movingPhoto, page }
    @State private var behindClock = BehindClock.photo
    @State private var heroHeight: CGFloat = 600
    /** The Byzantine readings from orthocal.info, for Orthodox days the bundled calendar has none for. */
    @State private var onlineReadings: [DailyReading] = []
    @Environment(\.covered) private var covered
    @Environment(\.scenePhase) private var scenePhase

    private var tradition: Tradition { model.tradition }
    private var lang: AppLanguage { model.language }
    /** Everything of this day, worked out off the main thread, at the start already behind the logo (AppModel.loadHome). */
    private var day: HomeDay? { model.homeDay(today) ?? prepared }
    private var verseRef: Passage? { day?.verse }
    private var saint: SaintOfDay? { day?.saint }
    private var readings: [DailyReading] { day?.readings ?? [] }
    /** Home itself is what is on the screen: no other tab, no page over it, no logo or opening. */
    private var onScreen: Bool { nav.tab == .home && nav.home.isEmpty && !covered }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heroHeight = $0 }
                mainActions
                    .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 6)
                ReadingsCard(readings: readings.isEmpty ? onlineReadings : readings) { p in
                    nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                }
                .padding(.horizontal, 16).padding(.vertical, 6)

                PlanCard()
                    .padding(.horizontal, 16).padding(.vertical, 6)

                progress
            }
            .padding(.bottom, 28)
        }
        .onScrollGeometryChange(for: BehindClock.self) { [heroHeight] geo in
            let down = geo.contentOffset.y + geo.contentInsets.top
            return down < 24 ? .photo : down < heroHeight - 100 ? .movingPhoto : .page
        } action: { _, now in
            behindClock = now
        }
        .defaultScrollAnchor(LaunchArguments.pageAt)
        .endsAboveTabBar()
        .ignoresSafeArea(edges: .top)
        .toolbar(.hidden, for: .navigationBar)
        // The photograph is dark in every style, so the clock is light on it; past it, the page fades out behind the clock.
        .noTopEdge()
        .background(LightClock(on: behindClock != .page && onScreen))
        .overlay {
            ZStack {
                TopVeil.photograph.opacity(behindClock == .movingPhoto ? 1 : 0)
                TopVeil.clock.opacity(behindClock == .page ? 1 : 0)
            }
            .animation(.easeInOut(duration: 0.2), value: behindClock)
        }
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
            DayStatusSheet(day: today, tradition: tradition) { showDayStatus = false; nav.tab = .calendar }
        }
        .task(id: "picture|\(quoted ?? "")|\(today)|\(lang.tag)") {
            // Drawing it takes a moment on the main thread, so not while the app opens.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let quoted else { return }
            let background = model.content.background(for: today.date, tradition: tradition)
            let photo: UIImage? = if let file = background?.file { await BundledImages.shared.load(file) } else { nil }
            guard !Task.isCancelled else { return }
            versePicture = VersePicture.render(photo: photo, quoted: quoted, label: verseLabel, credit: VersePicture.credit(background, lang))
        }
        .task(id: "\(today)|\(tradition.rawValue)|\(lang.tag)") {
            await model.loadHome(tradition, lang, today)
            guard !Task.isCancelled else { return }
            prepared = model.homeDay(today)
            // As on Android, the readings of the day come from orthocal.info (EO) or api.coptic.io (OO) when online.
            onlineReadings = []
            guard readings.isEmpty, tradition != .catholic else { return }
            let found = await OnlineReadings.forDay(tradition, today, books: model.content.books) ?? []
            guard !Task.isCancelled else { return }
            onlineReadings = found
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in lookAtClock() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { lookAtClock() } }
        .onAppear(perform: lookAtClock)
    }

    /** The app often stays open in the background for hours: the day and the hour to pray are those of now. */
    private func lookAtClock() {
        now = Date()
        if CivilDate() != today { today = CivilDate() }
    }

    // MARK: Verse of the day, over the picture of the day

    private var quoted: String? {
        // The verse may open or close a quotation of its own; the page supplies the outer quotes.
        day.map { "“\($0.verseText.trimmingCharacters(in: CharacterSet(charactersIn: " “”\"")))”" }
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
                        RoundBackdropButton(systemImage: "questionmark", label: theme.t("home_help")) { showHelp = true }
                        RoundBackdropButton(systemImage: "gearshape", label: theme.t("home_profile")) { showSettings = true }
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
                heroScrim(dark: c.isDark)
            }
            // At its foot the picture dissolves into the page itself, with all that glows there, instead of ending in an edge.
            .mask {
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom).frame(height: 84)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    /**
     * Keeps the cream type readable on every picture: a deep scrim in dark mode; in light mode only a warm one, all the
     * way down past the saint of the day.
     */
    private func heroScrim(dark: Bool) -> some View {
        let veil = dark ? backdropInk : backdropWarm
        let strengths: [(strength: Double, at: CGFloat)] = dark
            ? [(0.55, 0), (0.42, 0.42), (0.42, 0.68), (0.72, 0.88), (0.86, 1)]
            : [(0.52, 0), (0.40, 0.35), (0.58, 0.80), (0.30, 1)]
        let stops = strengths.map { Gradient.Stop(color: veil.opacity($0.strength), location: $0.at) }
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }

    // MARK: The day

    /** The date, and under it the feast or saint of the day; the saint opens the calendar on today. */
    private var dayHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(theme.t("home_today"), color: onBackdrop.opacity(0.8))
            Text(dateLine).textRole(theme.type.headlineSmall).foregroundStyle(onBackdrop)
                .accessibilityAddTraits(.isHeader).padding(.top, 4)
            Rectangle().fill(paleGold).frame(width: 32, height: 2).padding(.top, 12)
            // The text of the day first, the saint of the day right under it: one block, read together.
            VerseOfDayPanel(
                quoted: quoted,
                label: verseLabel,
                liked: verseRef.map { model.verseLikes.contains($0.description) } ?? false,
                picture: versePicture,
                actions: VerseActions(
                    onRead: { if let r = verseRef { nav.open(.reader(book: r.book, chapter: r.chapter, verse: r.startVerse ?? 0)) } },
                    onLike: { if let r = verseRef { model.verseLikes.toggle(r.description) } },
                    onMakePicture: { nav.open(.verseDay(date: today.description, pick: false)) },
                    onOwnPhoto: { nav.open(.verseDay(date: today.description, pick: true)) },
                    onAllDays: { nav.open(.verseArchive) }
                )
            )
            .padding(.top, 20)
            if let saint {
                Button { nav.tab = .calendar } label: {
                    HStack(spacing: 12) {
                        if saint.icon != nil {
                            SaintIcon(icon: saint.icon, name: saint.name, width: 48)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Kicker(theme.t(saint.isFeast ? "saint_feast" : "home_saint"), color: paleGold)
                            TitleText(saint.name, theme.type.titleLarge).foregroundStyle(onBackdrop)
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
        day.flatMap { PrayerClock.current($0.hours, minutes: PrayerClock.minutesNow(now)) }
    }

    /** The hour's time: the person's own reminder time for it, or the prayer book's. */
    private func timeLine(_ hour: PrayerHour) -> String? {
        let own = model.settings.hourReminders.compactMap(HourReminder.decode).first { $0.hourId == hour.id }
        guard let fixed = own.map({ $0.hour * 60 + $0.minute }) ?? hour.minutes else { return nil }
        return clockText(model.settings.hourTime(hour.id, fixed: fixed, on: today))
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

    private var progress: some View {
        let total = model.content.canon(tradition, lang).reduce(0) { $0 + $1.chapterCount(lang) }
        let p = model.progress
        return HomeSection(title: theme.t("home_progress")) {
            let stats = [Stat(name: "home_stat_streak", value: "\(p.currentStreak)"),
                         Stat(name: "home_stat_read", value: "\(p.chaptersRead)/\(total)"),
                         Stat(name: "home_stat_prayed", value: "\(p.hoursPrayed)")]
            // Each number beside its name, or over it where larger letters leave no room for that.
            ViewThatFits(in: .horizontal) {
                StatRow(stats: stats, stacked: false)
                StatRow(stats: stats, stacked: true)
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
                    Text(detail).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).lineLimit(theme.fontScale > 1.25 ? 3 : 2)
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

/** A number on Home, and the key of its name. */
private struct Stat: Identifiable {
    let name: String
    let value: String
    var id: String { name }
}

/** The numbers in a row, spread over its width. */
private struct StatRow: View {
    @Environment(\.agape) private var theme
    let stats: [Stat]
    let stacked: Bool

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: 6))
        HStack(alignment: .lastTextBaseline) {
            ForEach(stats) { stat in
                if stat.id != stats.first?.id { Spacer() }
                layout {
                    Text(stat.value).textRole(theme.type.headlineMedium.weight(600)).foregroundStyle(theme.colors.ink)
                    Text(theme.t(stat.name)).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
                }
                .accessibilityElement(children: .combine)
            }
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
                Text(text).textRole(theme.type.labelMedium).foregroundStyle(onBackdrop.opacity(0.95))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 13).padding(.vertical, 7)
            .background(Color.black.opacity(0.4), in: Capsule())
            .overlay(Capsule().strokeBorder(edge, lineWidth: 0.8))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/** A round button over the picture: help and settings. Real glass turns dark there; without it the button is as dark as the pills. */
private struct RoundBackdropButton: View {
    @Environment(\.agape) private var theme
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        if theme.glass, #available(iOS 26.0, *) {
            button.agapeGlass(.clear, in: Circle(), interactive: true)
        } else {
            button.background(Color.black.opacity(0.4), in: Circle())
                .overlay(Circle().strokeBorder(onBackdrop.opacity(0.28), lineWidth: 0.8))
        }
    }

    private var button: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(onBackdrop)
                .frame(width: 46, height: 46)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/** The day's readings, labelled as in the lectionary: Law and Prophets, Psalm, Gospel, Apostle. Folds away. */
private struct ReadingsCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let readings: [DailyReading]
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
                    ForEach(Array(readings.enumerated()), id: \.offset) { i, r in
                        if i > 0 { Hairline().padding(.horizontal, 20) }
                        Button { onOpen(r.passage) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Kicker(theme.t(label(for: r)), color: c.inkMuted)
                                    Text(model.content.passageLabel(r.passage, theme.language))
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

    /** Its place in the service where the source names it; orthocal.info does not, so there the book decides. */
    private func label(for reading: DailyReading) -> String {
        if model.tradition != .easternOrthodox { return CalendarText.roleKey(reading.role) }
        switch reading.role {
        case "psalm": return "home_reading_psalm"
        case "gospel": return "home_reading_gospel"
        case "apostle": return "home_reading_apostle"
        default: return "home_reading_law"
        }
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
                .padding(.vertical, 6).padding(.leading, 8)
                .contentShape(Rectangle())
            }
            .quietButton()
        }
        .padding(.horizontal, 4)
    }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let active = model.progress.activePlan
        if let active, let plan = model.content.plan(active.planId) {
            let total = model.content.planDays(plan, model.tradition, lang).count
            VStack(alignment: .leading, spacing: 6) {
                header
                MyPlanCard(plan: plan, progress: active, total: total)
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
