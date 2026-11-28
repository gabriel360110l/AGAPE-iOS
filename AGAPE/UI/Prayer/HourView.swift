import SwiftUI

/**
 * One hour of prayer or service, read from top to bottom: rubrics, psalms, hymns, prayers and the Kyrie counter.
 * Sections that belong to another day of the week are left out. Amen at the end counts the hour (HourScreen.kt).
 */
struct HourView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let hourId: String

    var body: some View {
        let lang = theme.language
        if let hour = model.content.prayerEntry(model.tradition, hourId) {
            let weekday = CivilDate().isoWeekday
            let sections = hour.sections.filter { $0.weekday == nil || $0.weekday == weekday }
            PrayerPage(favoriteId: "hour:\(hour.id)", title: hour.name[lang], englishOnly: englishOnly(sections)) {
                VStack(spacing: 6) {
                    Kicker(hour.time.isEmpty ? theme.t("prayer_services") : hour.time)
                    Text(hour.name[lang]).textRole(theme.type.displaySmall).foregroundStyle(theme.colors.primary)
                    if let subtitle = hour.subtitle?[lang], !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.titleMedium).foregroundStyle(theme.colors.inkMuted)
                    }
                    if let text = hour.theme?[lang], !text.isEmpty {
                        Text(text).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted).padding(.top, 6)
                    }
                    SpeakerPill(text: spoken(hour, sections)).padding(.top, 10)
                    Ornament().padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

                ForEach(Array(sections.enumerated()), id: \.offset) { i, section in
                    PrayerSectionView(section: section, key: "hour:\(hour.id):\(i)")
                }
                IntentionsInHour()
            }
        } else {
            ContentUnavailableView(theme.t("tab_prayer"), systemImage: "flame")
        }
    }

    /** What the speaker reads: the name, then the texts, prayers and inline psalms; rubrics and counters are left out. */
    private func spoken(_ hour: PrayerHour, _ sections: [PrayerSection]) -> String {
        let lang = theme.language
        var parts = [hour.name[lang], hour.subtitle?[lang] ?? ""]
        for section in sections {
            switch section.kind {
            case .text, .heading, .scripture:
                parts.append(section.title?[lang] ?? "")
                parts += section.body?[lang] ?? []
            case .prayer:
                if let prayer = section.prayerId.flatMap({ model.content.prayer($0) }) {
                    parts.append(section.title?[lang] ?? prayer.title[lang])
                    parts += prayer.body[lang]
                }
            case .rubric, .counter:
                break
            }
        }
        return parts.filter { !$0.isEmpty }.joined(separator: "\n")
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
                VStack(spacing: 6) {
                    Text(prayer.title[lang]).textRole(theme.type.displaySmall).foregroundStyle(c.primary)
                    if let subtitle = prayer.subtitle?[lang], !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
                    }
                    SpeakerPill(text: ([prayer.title[lang]] + prayer.body[lang]).joined(separator: "\n")).padding(.top, 10)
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
private struct PrayerPage<Content: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let favoriteId: String
    let title: String
    let englishOnly: Bool
    @ViewBuilder let content: Content

    @State private var prayed = false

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
