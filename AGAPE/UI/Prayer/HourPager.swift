import SwiftUI

/** How long until an hour later today: "2 h 15 m" (untilLabel in PrayerScreen.kt); nil when it has begun or is past. */
func untilLabel(now: Int, target: Int, _ language: AppLanguage) -> String? {
    let minutes = target - now
    guard minutes > 0 else { return nil }
    let h = minutes / 60, m = minutes % 60
    let hourUnit = language == .dutch ? "u" : "h"
    if h > 0 && m > 0 { return "\(h)\(hourUnit) \(m)m" }
    return h > 0 ? "\(h)\(hourUnit)" : "\(m)m"
}

/**
 * The hours of prayer, one large painted card each in the light of its time of day (HourPager in PrayerScreen.kt): the
 * time, whether it is prayed, being prayed now or how long until it begins, its name and theme, and a button to begin.
 * Above, the times as chips to jump to an hour. It opens on the hour of now. The bell on a card sets its reminder.
 */
struct HourPager: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let hours: [PrayerHour]
    let nowId: String?
    /** Minutes after midnight now. */
    let now: Int
    let prayedToday: Set<String>
    let open: (String) -> Void

    @State private var page: String?

    init(hours: [PrayerHour], nowId: String?, now: Int, prayedToday: Set<String>, open: @escaping (String) -> Void) {
        self.hours = hours
        self.nowId = nowId
        self.now = now
        self.prayedToday = prayedToday
        self.open = open
        _page = State(initialValue: nowId ?? hours.first?.id)
    }

    /** The hour's time: the reader's own reminder time or the prayer book's, moved with the sun when that is chosen. */
    private func time(_ hour: PrayerHour) -> Int {
        let own = model.settings.hourReminders.lazy.compactMap(HourReminder.decode).first { $0.hourId == hour.id }
        let fixed = own.map { $0.hour * 60 + $0.minute } ?? hour.minutes ?? 0
        return model.settings.hourTime(hour.id, fixed: fixed)
    }

    var body: some View {
        VStack(spacing: 0) {
            chips
            cards.padding(.top, 12)
            PagerDots(count: hours.count, current: hours.firstIndex { $0.id == page } ?? 0).padding(.top, 14)
        }
        // Another Church has other hours: begin again on the hour of now.
        .onChange(of: hours.map(\.id)) { page = nowId ?? hours.first?.id }
    }

    private var chips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                GlassGroup(spacing: 6) {
                    HStack(spacing: 8) {
                        ForEach(hours) { hour in
                            HourChip(time: clockText(time(hour)), name: hour.name[theme.language], selected: hour.id == page,
                                     isNow: hour.id == nowId, prayed: prayedToday.contains(hour.id)) {
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) { page = hour.id }
                            }
                            .id(hour.id)
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 4)
            }
            .onAppear { if let page { proxy.scrollTo(page, anchor: .center) } }
            .onChange(of: page) { _, id in
                guard let id else { return }
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    /** `scrollPosition` alone does not honour its first value here, so the reader itself brings the hour of now up. */
    private var cards: some View {
        ScrollViewReader { proxy in
            pager
                .onAppear { show(page, proxy) }
                // Once more after the first layout, when the cards have their width.
                .task {
                    try? await Task.sleep(for: .milliseconds(60))
                    show(page, proxy)
                }
        }
    }

    private func show(_ id: String?, _ proxy: ScrollViewProxy) {
        guard let id else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { proxy.scrollTo(id, anchor: .center) }
    }

    private var pager: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(hours) { hour in
                    HourCard(hour: hour, minutes: time(hour), now: now, isNow: hour.id == nowId,
                             prayed: prayedToday.contains(hour.id)) { open(hour.id) }
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] content, phase in
                            // The next card rises into place while this one sinks away.
                            let off = reduceMotion ? 0 : abs(phase.value)
                            return content
                                .scaleEffect(1 - off * 0.08)
                                .opacity(1 - off * 0.55)
                                .offset(y: off * 46)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
        .scrollPosition(id: $page, anchor: .center)
        .scrollClipDisabled()
    }
}

/** A time above the cards: filled for the card shown, with a golden dot for the hour of now and a tick once prayed. */
private struct HourChip: View {
    @Environment(\.agape) private var theme
    let time: String
    let name: String
    let selected: Bool
    let isNow: Bool
    let prayed: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            HStack(spacing: 6) {
                if isNow && !selected { Circle().fill(Gold.gold).frame(width: 6, height: 6) }
                Text(time).textRole(theme.type.labelLarge).monospacedDigit()
                if prayed { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) }
            }
            .foregroundStyle(selected ? c.onPrimary : isNow ? c.primary : c.inkMuted)
            .padding(.horizontal, 13).padding(.vertical, 8)
            .agapeGlass(selected ? .prominent : .surface, in: Capsule(), interactive: true)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), \(time)")
        .accessibilityValue(prayed ? theme.t("prayer_prayed_today") : isNow ? theme.t("prayer_now_pray") : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct HourCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let hour: PrayerHour
    let minutes: Int
    let now: Int
    let isNow: Bool
    let prayed: Bool
    let onOpen: () -> Void

    private var reminderOn: Bool {
        model.settings.prayerNotifications && model.settings.hourReminders.contains { $0.hasPrefix(hour.id + "@") }
    }

    /** Taller with larger text, so the words keep their room; the same for every hour. */
    private var height: CGFloat { 308 * (1 + max(0, model.settings.fontScale - 1) * 0.6) }

    var body: some View {
        Button(action: onOpen) { face }
            .buttonStyle(PressableStyle())
            .overlay(alignment: .bottomTrailing) { bell.padding(18) }
    }

    private var face: some View {
        let lang = theme.language
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Text(clockText(minutes)).textRole(theme.type.displayMedium.weight(600)).foregroundStyle(Gold.ivory)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                status
            }
            Spacer(minLength: 8)
            Kicker(theme.t(isNow ? "prayer_now_pray" : "prayer_pray_this"), color: Gold.pale)
            Text(hour.name[lang]).textRole(theme.type.headlineMedium).foregroundStyle(Gold.ivory)
                .lineLimit(2).minimumScaleFactor(0.8).padding(.top, 4)
            if let subtitle = hour.subtitle?[lang], !subtitle.isEmpty {
                Text(subtitle).textRole(theme.type.titleSmall).foregroundStyle(Gold.pale.opacity(0.9)).lineLimit(1)
            }
            Text(hour.theme?[lang] ?? "").textRole(theme.type.bodyMedium).foregroundStyle(Gold.ivory.opacity(0.88))
                .lineLimit(2).padding(.top, 4)
            Text(theme.t("prayer_begin")).textRole(theme.type.labelLarge.weight(600)).foregroundStyle(Color(argb: 0xFF171310))
                .padding(.horizontal, 20).padding(.vertical, 10)
                .background(Gold.pale, in: Capsule())
                .padding(.top, 12)
        }
        .multilineTextAlignment(.leading)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .background { veil }
        .background { PrayerArtImage(scene: .of(hour.id, minutes: minutes), minutes: minutes) }
        .clipShape(theme.cardShape)
        .overlay(theme.cardShape.strokeBorder(isNow ? Gold.gold.opacity(0.65) : Gold.pale.opacity(0.22), lineWidth: 1))
        .contentShape(theme.cardShape)
        .shadow(color: .black.opacity(0.28), radius: 14, y: 7)
    }

    /** A calm veil, so the time, the name and the button stay crisp over the painting. */
    private var veil: some View {
        let dark = theme.colors.isDark
        return LinearGradient(stops: [
            .init(color: .black.opacity(dark ? 0.34 : 0.24), location: 0),
            .init(color: .black.opacity(dark ? 0.28 : 0.20), location: 0.38),
            .init(color: .black.opacity(0.66), location: 0.68),
            .init(color: .black.opacity(0.88), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    @ViewBuilder private var status: some View {
        if prayed {
            Text(theme.t("prayer_prayed_today")).textRole(theme.type.labelMedium).foregroundStyle(Gold.pale)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(.black.opacity(0.48), in: Capsule())
                .overlay(Capsule().strokeBorder(Gold.gold.opacity(0.55), lineWidth: 1))
        } else if isNow {
            Flame(size: 44)
        } else if let until = untilLabel(now: now, target: minutes, theme.language) {
            Text(theme.t("prayer_next_in", until)).textRole(theme.type.labelMedium).foregroundStyle(Gold.ivory.opacity(0.88))
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(.black.opacity(0.42), in: Capsule())
        }
    }

    /** The reminder of this hour, on or off. */
    private var bell: some View {
        Button { Task { await toggleReminder() } } label: {
            Image(systemName: reminderOn ? "bell.fill" : "bell")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(reminderOn ? Gold.pale : Gold.ivory)
                .frame(width: 42, height: 42)
                .background(.black.opacity(0.42), in: Circle())
                .overlay(Circle().strokeBorder(Gold.pale.opacity(reminderOn ? 0.55 : 0.22), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(theme.t(reminderOn ? "prayer_reminder_on" : "prayer_reminder_off", hour.name[theme.language]))
    }

    private func toggleReminder() async {
        let s = model.settings
        if reminderOn {
            s.hourReminders = s.hourReminders.filter { !$0.hasPrefix(hour.id + "@") }
        } else {
            guard await Reminders.requestPermission(), let reminder = HourReminder(hour) else { return }
            // A time the reader chose before is kept.
            if !s.hourReminders.contains(where: { $0.hasPrefix(hour.id + "@") }) { s.hourReminders.insert(reminder.encoded) }
            s.prayerNotifications = true
        }
        Reminders.reschedule(settings: s, content: model.content)
    }
}

/** Dots under a pager: the page shown is a longer gold dash. */
struct PagerDots: View {
    @Environment(\.agape) private var theme
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(i == current ? theme.colors.accent : theme.colors.line)
                    .frame(width: i == current ? 18 : 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.smooth(duration: 0.25), value: current)
        .accessibilityHidden(true)
    }
}
