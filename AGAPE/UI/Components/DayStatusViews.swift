import SwiftUI

/** The feast or fast of a day in the calendar, as a small pill; a tap explains it (DayStatusPill in DayStatus.kt). */
struct DayStatusPill: View {
    @Environment(\.agape) private var theme
    let day: CivilDate
    let tradition: Tradition
    @State private var open = false

    var body: some View {
        let c = theme.colors
        let status = LiturgicalCalendar.dayStatus(tradition, day)
        let tint = status.kind == .feast ? c.accent : status.kind == .fast ? c.primary : c.inkMuted
        Button { open = true } label: {
            HStack(spacing: 7) {
                DayStatusMark(kind: status.kind, tradition: tradition, size: 14, color: tint)
                Text(status.badge[theme.language]).textRole(theme.type.labelMedium).foregroundStyle(c.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint.opacity(0.55), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .sheet(isPresented: $open) { DayStatusSheet(day: day, tradition: tradition) }
    }
}

/** What the feast or fast of a day means; from Home also the way to the calendar. */
struct DayStatusSheet: View {
    @Environment(\.agape) private var theme
    let day: CivilDate
    let tradition: Tradition
    var openCalendar: (() -> Void)? = nil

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
        case .strict, .total:
            switch tradition {
            case .easternOrthodox: "fast_info_strict"
            case .orientalOrthodox: "fast_info_strict_oo"
            case .catholic: "fast_info_strict_rc"
            }
        }
    }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let status = LiturgicalCalendar.dayStatus(tradition, day)
        let level = Fasting.rule(tradition, day).level
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                DayStatusMark(kind: status.kind, tradition: tradition, size: 28, color: c.accent)
                Text(status.title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(status.badge[lang]).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                Text(status.description[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                    .fixedSize(horizontal: false, vertical: true)
                // What the fast of the day asks, and the general guideline (DayStatusDialog on Android).
                Text(theme.t(Self.fastInfoKey(level, tradition))).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if level == .fish {
                    Text(theme.t("fast_info_fish")).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(theme.t(tradition == .catholic ? "fast_guideline_rc" : "fast_guideline"))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
                if let openCalendar {
                    PrimaryButton(title: theme.t("home_open_calendar"), action: openCalendar).padding(.top, 8)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(c.background)
    }
}
