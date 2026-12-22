import SwiftUI

/**
 * One hour of prayer or service, read from top to bottom under the painting of its time of day: rubrics, psalms, hymns,
 * prayers and the Kyrie counter. Sections that belong to another day of the week are left out. The hours of the Agpeya
 * can also be prayed in a short version. Amen at the end counts the hour (HourScreen.kt).
 */
struct HourView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let hourId: String

    @State private var short = LaunchArguments.shortHour == "YES"
    @State private var askShort = LaunchArguments.shortHour == "ASK"

    var body: some View {
        let lang = theme.language
        if let hour = model.content.prayerEntry(model.tradition, hourId) {
            let rule = model.content.shortHour(model.tradition, hour.id)
            let sections = kept(hour, rule)
            // The short version counts on its own: its Kyrie is another number of times.
            let countKey = short ? "hour:\(hour.id):short" : "hour:\(hour.id)"
            PrayerPage(favoriteId: "hour:\(hour.id)", title: hour.name[lang], englishOnly: englishOnly(sections), version: short ? 1 : 0) {
                if rule != nil { HourModeSwitch(short: short, select: select) }
            } content: {
                VStack(spacing: 6) {
                    HourBanner(hour: hour)
                    if let subtitle = hour.subtitle?[lang], !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.titleMedium).foregroundStyle(theme.colors.accentText).padding(.top, 8)
                    }
                    if let text = hour.theme?[lang], !text.isEmpty {
                        Text(text).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted).padding(.top, 4)
                    }
                    Ornament().padding(.top, 10)
                    if short {
                        Text(theme.t("prayer_short_banner")).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.accentText)
                            .padding(.top, 6)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

                ForEach(Array(sections.enumerated()), id: \.offset) { i, section in
                    PrayerSectionView(section: section, key: "\(countKey):\(i)")
                }
                IntentionsInHour()
            }
            .sheet(isPresented: $askShort) {
                ShortPrayerNotice { hide in
                    if hide { model.settings.hideShortPrayerNotice = true }
                    askShort = false
                    short = true
                } onCancel: {
                    askShort = false
                }
            }
        } else {
            ContentUnavailableView(theme.t("tab_prayer"), systemImage: "flame")
        }
    }

    private func kept(_ hour: PrayerHour, _ rule: ShortHourRule?) -> [PrayerSection] {
        let weekday = CivilDate().isoWeekday
        let all = short ? rule?.apply(hour.sections) ?? hour.sections : hour.sections
        return all.filter { $0.weekday == nil || $0.weekday == weekday }
    }

    private func select(_ wantShort: Bool) {
        guard wantShort != short else { return }
        if wantShort && !model.settings.hideShortPrayerNotice { askShort = true } else { short = wantShort }
    }

    /** True when reading in Dutch and part of this hour exists only in English. */
    private func englishOnly(_ sections: [PrayerSection]) -> Bool {
        guard theme.language == .dutch else { return false }
        return sections.contains { section in
            if let body = section.body, body.nl.isEmpty, !body.en.isEmpty { return true }
            if section.kind == .prayer, let id = section.prayerId, let prayer = model.content.prayer(id) {
                return prayer.body.nl.isEmpty && !prayer.body.en.isEmpty
            }
            return false
        }
    }
}

/** A prayer on its own, such as the Jesus Prayer or the Angelus (PrayerTextScreen in PrayerScreen.kt). */
struct PrayerTextView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let prayerId: String

    var body: some View {
        let lang = theme.language
        let c = theme.colors
        if let prayer = model.content.prayer(prayerId) {
            let englishOnly = lang == .dutch && prayer.body.nl.isEmpty && !prayer.body.en.isEmpty
            PrayerPage(favoriteId: "prayer:\(prayer.id)", title: prayer.title[lang], englishOnly: englishOnly) {
                EmptyView()
            } content: {
                VStack(spacing: 6) {
                    Text(prayer.title[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.primary)
                    if let subtitle = prayer.subtitle?[lang], !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
                    }
                    Ornament().padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

                PrayerLines(lines: prayer.body[lang])
            }
        } else {
            ContentUnavailableView(theme.t("tab_prayer"), systemImage: "flame")
        }
    }
}

/** The frame both share: a calm reading column, the favourite star, and Amen at the end. */
private struct PrayerPage<Header: View, Content: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let favoriteId: String
    let title: String
    let englishOnly: Bool
    /** Another version of the same page starts again at the top. */
    var version = 0
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    @State private var prayed = false
    @State private var progress = ReadProgress()

    var body: some View {
        let c = theme.colors
        let favorite = model.progress.isFavorite(favoriteId)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if englishOnly {
                    Text(theme.t("english_only_note")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .agapeGlass(.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                content
                VStack(spacing: 10) {
                    Ornament()
                    PrimaryButton(title: theme.t(prayed ? "prayer_prayed" : "prayer_amen"), enabled: !prayed) {
                        model.progress.markHourPrayed(ref: favoriteId, title: title)
                        withAnimation(.easeOut(duration: 0.3)) { prayed = true }
                    }
                    .sensoryFeedback(.success, trigger: prayed)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 40)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .onScrollGeometryChange(for: Double.self) { geo in
            let room = geo.contentSize.height + geo.contentInsets.top + geo.contentInsets.bottom - geo.containerSize.height
            guard room > 1 else { return 0 }
            return min(max((geo.contentOffset.y + geo.contentInsets.top) / room, 0), 1)
        } action: { _, value in
            progress.value = value
        }
        .id(version)
        .onChange(of: version) { progress.value = 0 }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 10) {
                header
                ReadProgressLine(progress: progress)
            }
            .padding(.horizontal, 22).padding(.top, 4).padding(.bottom, 8)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .background(c.background)
        }
        .background(c.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.progress.setFavorite(favoriteId, !favorite) } label: {
                    Image(systemName: favorite ? "star.fill" : "star")
                }
                .tint(favorite ? c.accent : c.primary)
                .accessibilityLabel(theme.t(favorite ? "favorite_remove" : "favorite_add"))
            }
        }
    }
}

/** How far down the page the reader is, 0 to 1. Only the line above the page reads it, so scrolling redraws nothing else. */
@Observable
private final class ReadProgress {
    var value = 0.0
}

private struct ReadProgressLine: View {
    let progress: ReadProgress

    var body: some View { ProgressLine(value: progress.value, animation: .smooth(duration: 0.18)) }
}

/** The painting of the hour's time of day with its time and name, above the prayers. */
private struct HourBanner: View {
    @Environment(\.agape) private var theme
    let hour: PrayerHour

    var body: some View {
        // A service without a set time is shown in the light of midday, as on Android.
        let minutes = hour.minutes ?? 12 * 60
        VStack(spacing: 2) {
            Kicker(hour.time.isEmpty ? theme.t("prayer_services") : hour.time, color: Gold.pale)
            Text(hour.name[theme.language]).textRole(theme.type.headlineMedium).foregroundStyle(Gold.ivory)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .bottom)
        .background {
            LinearGradient(stops: [
                .init(color: .black.opacity(0.10), location: 0),
                .init(color: .black.opacity(0.45), location: 0.55),
                .init(color: .black.opacity(0.80), location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .background { PrayerArtImage(scene: .of(hour.id, minutes: minutes), minutes: minutes) }
        .clipShape(theme.cardShape)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/** Full or Short, above an hour that has both; the filled half glides across. */
private struct HourModeSwitch: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space
    let short: Bool
    let select: (Bool) -> Void

    var body: some View {
        HStack(spacing: 3) {
            half("prayer_mode_full", false)
            half("prayer_mode_short", true)
        }
        .padding(3)
        .agapeGlass(.surface, in: Capsule())
        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: short)
        .sensoryFeedback(.selection, trigger: short)
    }

    private func half(_ key: String, _ isShort: Bool) -> some View {
        let c = theme.colors
        let on = short == isShort
        return Button { select(isShort) } label: {
            Text(theme.t(key)).textRole(theme.type.labelLarge.weight(on ? 600 : 500))
                .foregroundStyle(on ? c.onPrimary : c.inkMuted)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .background {
                    if on { Capsule().fill(c.primary).matchedGeometryEffect(id: "half", in: space) }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/** What the short version leaves out, before the first switch; "do not show again" is remembered. */
private struct ShortPrayerNotice: View {
    @Environment(\.agape) private var theme
    let onConfirm: (Bool) -> Void
    let onCancel: () -> Void

    @State private var hide = false

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(theme.t("prayer_short_notice_title")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(theme.t("prayer_short_notice_body")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                Toggle(isOn: $hide) {
                    Text(theme.t("prayer_short_notice_dont_show")).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                }
                .tint(c.primary)
                PrimaryButton(title: theme.t("prayer_short_notice_confirm")) { onConfirm(hide) }.padding(.top, 6)
                Button(theme.t("cancel"), action: onCancel).buttonStyle(.borderless).tint(c.primary)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .agapeSheetBackground()
    }
}

/** One section of an hour, drawn after its kind. */
private struct PrayerSectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let section: PrayerSection
    let key: String

    var body: some View {
        let lang = theme.language
        let c = theme.colors
        switch section.kind {
        case .text:
            VStack(alignment: .leading, spacing: 8) {
                if let title = section.title?[lang], !title.isEmpty { SectionTitle(title) }
                PrayerLines(lines: section.body?[lang] ?? [])
            }
        case .rubric:
            Text((section.body?[lang] ?? []).joined(separator: "\n"))
                .textRole(theme.type.bodyMedium).italic().foregroundStyle(c.accentText)
        case .heading:
            VStack(spacing: 8) {
                Ornament(width: 90)
                if let title = section.title?[lang], !title.isEmpty {
                    Text(title).textRole(theme.type.headlineSmall).foregroundStyle(c.primary)
                }
                if let line = section.body?[lang].first, !line.isEmpty {
                    Text(line).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        case .scripture:
            ScriptureSection(section: section)
        case .prayer:
            if let id = section.prayerId, let prayer = model.content.prayer(id) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(section.title?[lang] ?? prayer.title[lang])
                    PrayerLines(lines: prayer.body[lang])
                }
            }
        case .counter:
            PrayerCounter(phrase: (section.body?[lang] ?? []).joined(separator: "\n"), count: max(section.count ?? 1, 1), key: key)
                .frame(maxWidth: .infinity)
        }
    }
}

/** A psalm or reading: the text printed in the prayer book, or else the passage from the Bible in this language. */
private struct ScriptureSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let section: PrayerSection

    @State private var fromBible: String?

    var body: some View {
        let lang = theme.language
        // Only the language being read: a Dutch reader gets the Dutch Bible rather than English printed text.
        let inline = lang == .english ? section.body?.en ?? [] : section.body?.nl ?? []
        VStack(alignment: .leading, spacing: 8) {
            if let title = section.title?[lang], !title.isEmpty {
                SectionTitle(title)
            } else if let ref = section.ref, let passage = Passage.parse(ref) {
                SectionTitle(model.content.passageLabel(passage, lang))
            }
            if !inline.isEmpty {
                PrayerLines(lines: inline)
            } else if let fromBible {
                PrayerLines(lines: [fromBible])
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .task(id: "\(section.ref ?? "")|\(lang.rawValue)") {
            guard inline.isEmpty, let ref = section.ref, let passage = Passage.parse(ref) else { return }
            fromBible = await model.bible.passageText(passage, lang)
        }
    }
}

/** The body of a prayer, a line to a paragraph, in the reading face. */
private struct PrayerLines: View {
    @Environment(\.agape) private var theme
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line).textRole(theme.type.scripture).foregroundStyle(theme.colors.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
    }
}

/** A small uppercase title in the accent colour. Greek capitals carry no accents, so those are taken off. */
private struct SectionTitle: View {
    let text: String

    init(_ text: String) {
        self.text = SectionTitle.capitals(text)
    }

    var body: some View { Kicker(text) }

    static func capitals(_ text: String) -> String {
        let upper = text.uppercased()
        let greek = upper.unicodeScalars.contains { (0x0370...0x03FF).contains($0.value) || (0x1F00...0x1FFF).contains($0.value) }
        guard greek else { return upper }
        var scalars = String.UnicodeScalarView()
        for scalar in upper.decomposedStringWithCanonicalMapping.unicodeScalars where !(0x0300...0x036F).contains(scalar.value) {
            scalars.append(scalar)
        }
        return String(scalars).precomposedStringWithCanonicalMapping
    }
}

/**
 * Lord, have mercy, counted on a ring with the same counter as the prayer rope and the Rosary (PrayerCount): a tap
 * says one prayer, the same feel, one back by VoiceOver, and the count kept for the day under `key`. When the ring is
 * full, a tap begins again (PrayerCounter in HourScreen.kt).
 */
private struct PrayerCounter: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let phrase: String
    let count: Int
    let key: String

    @State private var state = PrayerCount(1)

    var body: some View {
        let c = theme.colors
        let done = state.done
        let complete = state.complete
        VStack(spacing: 14) {
            Button(action: tap) {
                ZStack {
                    Circle().stroke(c.line, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: CGFloat(done) / CGFloat(count))
                        .stroke(c.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: done)
                    VStack(spacing: 2) {
                        Text("\(done)").textRole(theme.type.displayMedium).foregroundStyle(c.primary)
                            .contentTransition(.numericText())
                        Text("/ \(count)").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                    }
                }
                .frame(width: 176, height: 176)
                .padding(4)
                .agapeGlass(.clear, in: Circle(), interactive: true)
                .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(theme.t("counter_a11y", phrase, done, count))
            .accessibilityHint(theme.t("counter_tap"))
            .accessibilityAction(named: theme.t("counter_back")) { set(state.back()) }

            if !phrase.isEmpty {
                Text(phrase).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                if phrase.contains("Κύριε") {
                    Text(theme.t("kyrie_translation")).textRole(theme.type.bodyMedium).italic().foregroundStyle(c.inkMuted)
                }
            }
            Text(theme.t(complete ? "counter_done" : "counter_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 8)
        .onAppear {
            state = DailyCounts.load(key).flatMap { $0.total == count ? $0 : nil } ?? PrayerCount(count)
        }
    }

    private func tap() {
        let next = state.next(.restart)
        withAnimation(reduceMotion ? nil : .default) { set(next) }
        CounterHaptics.buzz(buzzFor(marker: next.complete, vibration: true, quiet: false, quietMarkers: true))
    }

    private func set(_ new: PrayerCount) {
        state = new
        DailyCounts.save(key, new)
    }
}

/** The counts of the hours' counters, kept for the day they were prayed on (prayerProgress.saveCount on Android). */
enum DailyCounts {
    private static func storageKey(_ key: String) -> String { "count.\(key)" }

    static func load(_ key: String, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) -> PrayerCount? {
        guard let value = defaults.string(forKey: storageKey(key)) else { return nil }
        let parts = value.split(separator: "@", maxSplits: 1)
        guard parts.count == 2, String(parts[0]) == today.description else { return nil }
        return PrayerCount.decode(String(parts[1]))
    }

    static func save(_ key: String, _ count: PrayerCount, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) {
        defaults.set("\(today.description)@\(count.encode())", forKey: storageKey(key))
    }
}
