import SwiftUI

/**
 * Fasting, on the Prayer tab: the rule of today (or of a day picked in the strip) with what may be eaten, the next two
 * weeks, the fasting seasons of the year, why the Church fasts, and who is excused. Worked out offline by `Fasting`.
 */
struct FastingView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var today = CivilDate()
    @State private var selected = CivilDate()

    private var dutch: Bool { theme.language == .dutch }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let rule = Fasting.rule(tradition, selected)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(theme.t(tradition.nameKey))
                    Text(dutch ? "Vasten" : "Fasting").textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                    Text(dutch ? "Hoe je kerk vast: vandaag, de komende dagen en door het jaar."
                         : "How your Church fasts: today, the coming days and through the year.")
                        .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                }

                RuleCard(rule: rule, day: selected, isToday: selected == today)
                DayStrip(tradition: tradition, from: today, selected: $selected)

                Kicker(dutch ? "Vastenperiodes" : "Fasting seasons").padding(.top, 10)
                ForEach(Fasting.upcoming(tradition, from: today), id: \.self) { period in
                    PeriodCard(period: period, today: today)
                }

                Kicker(dutch ? "Waarom we vasten" : "Why we fast").padding(.top, 10)
                if let article = model.content.article(articleId(tradition)) {
                    AgapeCard(action: { nav.open(.article(article.id)) }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(article.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                                Text(article.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                        }
                    }
                }

                AgapeCard(tonal: true) {
                    Kicker(dutch ? "Mildheid" : "Gentleness", color: c.inkMuted)
                    Text(gentleness(tradition)).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                    Text(dutch ? "De regels hier zijn een vereenvoudiging van de gebruikelijke praktijk. Spreek de maat van je vasten af met je priester of geestelijk vader."
                         : "The rules here simplify the common practice. Agree the measure of your fast with your priest or spiritual father.")
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                }
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 32)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(dutch ? "Vasten" : "Fasting")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear {
            let now = CivilDate()
            if now != today { today = now; selected = now }
        }
    }

    private func articleId(_ tradition: Tradition) -> String {
        switch tradition {
        case .easternOrthodox: "tradition-eo-fasting"
        case .orientalOrthodox: "tradition-oo-fasting"
        case .catholic: "tradition-ca-fasting"
        }
    }

    private func gentleness(_ tradition: Tradition) -> String {
        switch tradition {
        case .catholic:
            dutch ? "Het vasten geldt van 18 tot 59 jaar, de onthouding van vlees vanaf 14 jaar. Zieken, zwangere vrouwen en wie zwaar werk doet zijn vrijgesteld. Vóór de communie vast je één uur."
                : "Fasting binds from 18 to 59, abstinence from meat from 14. The sick, pregnant women and those doing heavy work are excused. Before Communion, fast for one hour."
        default:
            dutch ? "Kinderen, zieken, ouderen, zwangere vrouwen en wie zwaar werk doet krijgen een lichtere regel. Vóór de communie vast je vanaf de avond ervoor. Vasten gaat altijd samen met gebed en barmhartigheid."
                : "Children, the sick, the elderly, pregnant women and those doing heavy work keep a lighter rule. Before Communion, fast from the night before. Fasting always goes with prayer and mercy."
        }
    }
}

/** The rule of one day: its title and note, and each kind of food marked allowed or kept from. */
private struct RuleCard: View {
    @Environment(\.agape) private var theme
    let rule: FastRule
    let day: CivilDate
    let isToday: Bool

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        AgapeCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(isToday ? (lang == .dutch ? "Vandaag" : "Today") : CalendarText.fullDate(day, lang))
                    Text(rule.title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                FastMark(level: rule.level, size: 34)
            }
            Text(rule.note[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            if rule.level.isFast {
                FlowLayout(spacing: 8) {
                    ForEach(FastFood.allCases, id: \.self) { food in
                        let ok = rule.allowed.contains(food)
                        HStack(spacing: 6) {
                            Image(systemName: food.symbol).font(.system(size: 12, weight: .semibold))
                            Text(food.title[lang]).textRole(theme.type.labelMedium).strikethrough(!ok)
                            Image(systemName: ok ? "checkmark" : "xmark").font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(ok ? c.primary : c.inkFaint)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(ok ? c.primary.opacity(0.12) : c.surfaceSunken, in: Capsule())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(food.title[lang]): \(ok ? (lang == .dutch ? "mag" : "allowed") : (lang == .dutch ? "niet" : "not allowed"))")
                    }
                }
                .padding(.top, 12)
            }
        }
        .animation(.snappy, value: rule)
    }
}

/** A small round mark for how strict a day is: empty for no fast, filling up to a total fast. */
struct FastMark: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let level: FastLevel
    var size: CGFloat = 12

    var body: some View {
        let c = theme.colors
        let fill: Double = switch level {
        case .none: 0
        case .fastFree: 0
        case .abstinence: 0.25
        case .fish: 0.4
        case .wineOil: 0.6
        case .strict: 0.85
        case .total: 1
        }
        ZStack {
            Circle().strokeBorder(level == .fastFree ? c.primary : c.line, lineWidth: max(1, size / 12))
            if fill > 0 {
                Circle().fill(c.accent.opacity(fill)).padding(size / 6)
            }
            if level == .fastFree {
                CrossMark(tradition: model.tradition, size: size * 0.5, color: c.primary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/** The next fourteen days; tapping one shows its rule above. */
private struct DayStrip: View {
    @Environment(\.agape) private var theme
    let tradition: Tradition
    let from: CivilDate
    @Binding var selected: CivilDate

    var body: some View {
        let c = theme.colors
        let symbols = CalendarText.weekdaySymbols(theme.language)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<14, id: \.self) { i in
                    let d = from.plusDays(i)
                    let rule = Fasting.rule(tradition, d)
                    let isSelected = d == selected
                    Button { withAnimation(.snappy) { selected = d } } label: {
                        VStack(spacing: 6) {
                            Text(symbols[d.isoWeekday - 1]).textRole(theme.type.labelSmall)
                                .foregroundStyle(isSelected ? c.onPrimary : c.inkFaint)
                            Text("\(d.day)").textRole(theme.type.titleMedium)
                                .foregroundStyle(isSelected ? c.onPrimary : c.ink)
                            FastMark(level: rule.level, size: 14)
                        }
                        .frame(width: 46).padding(.vertical, 10)
                        .background(isSelected ? c.primary : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .agapeGlass(.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous), interactive: true)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("\(CalendarText.fullDate(d, theme.language)), \(rule.title[theme.language])")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/** One season: its dates, whether it is running or how soon it begins, and what it asks. */
private struct PeriodCard: View {
    @Environment(\.agape) private var theme
    let period: FastPeriod
    let today: CivilDate

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let dutch = lang == .dutch
        let running = period.contains(today)
        let status = running
            ? (dutch ? "Nu bezig · nog \(today.days(until: period.end) + 1) dagen" : "Now · \(today.days(until: period.end) + 1) days left")
            : (dutch ? "Begint over \(today.days(until: period.start)) dagen" : "Begins in \(today.days(until: period.start)) days")
        AgapeCard(tonal: !running) {
            HStack(alignment: .firstTextBaseline) {
                Text(period.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                Spacer(minLength: 8)
                Text(dutch ? "\(period.length) dagen" : "\(period.length) days").textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
            }
            Text("\(Self.short(period.start, lang)) – \(Self.short(period.end, lang))")
                .textRole(theme.type.labelMedium).foregroundStyle(c.accentText).padding(.top, 2)
            Text(status).textRole(theme.type.labelMedium).foregroundStyle(running ? c.primary : c.inkMuted).padding(.top, 2)
            if running {
                ProgressLine(value: Double(period.start.days(until: today) + 1) / Double(period.length)).padding(.top, 8)
            }
            Text(period.summary[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
        }
    }

    static func short(_ d: CivilDate, _ language: AppLanguage) -> String {
        let f = DateFormatter()
        f.locale = language.locale
        f.setLocalizedDateFormatFromTemplate("d MMM yyyy")
        return f.string(from: d.date)
    }
}

/** The way to the Fasting page, on the Prayer tab: today's rule at a glance. */
struct FastingCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let rule = Fasting.rule(model.tradition, CivilDate())
        AgapeCard(action: { nav.open(.fasting) }) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(lang == .dutch ? "Vasten" : "Fasting")
                    Text(rule.title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 6)
                    Text(lang == .dutch ? "Wat mag vandaag, de vastenperiodes en waarom we vasten."
                         : "What to eat today, the fasting seasons and why we fast.")
                        .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                Spacer(minLength: 0)
                FastMark(level: rule.level, size: 44)
            }
        }
    }
}
