import SwiftUI
import WidgetKit

/** The app's colours in a widget: the style chosen in the app when shared, otherwise Navy and Cream. */
private struct WidgetColors {
    let c: AgapeColors
    init(_ scheme: ColorScheme) { c = Palettes.of(WidgetShare.style ?? .navyCream, dark: scheme == .dark) }
}

private extension Font {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

private extension DayEntry {
    var weekday: String {
        let f = DateFormatter()
        f.locale = language.locale
        f.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return f.string(from: date)
    }

    /** The day's title: the feast or saint, else the liturgical title of the day. */
    var dayTitle: String { saint?.name ?? status.title[language] }

    var fastLine: String { fast.level.isFast || fast.level == .fastFree ? fast.title[language] : t("No fast today", "Geen vasten vandaag") }

    var dayURL: URL { URL(string: fast.level.isFast ? "agape://fasting" : "agape://home")! }
}

// MARK: Verse

struct VerseWidgetView: View {
    let entry: DayEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let c = WidgetColors(scheme).c
        content(c)
            .widgetURL(entry.verseURL)
            .containerBackground(for: .widget) { c.background }
    }

    @ViewBuilder private func content(_ c: AgapeColors) -> some View {
        switch family {
        case .accessoryInline:
            Text(entry.verseLabel)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.verseLabel).font(.caption2.weight(.semibold)).widgetAccentable()
                Text(entry.verseText).font(.serif(13)).lineLimit(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    CrossMark(tradition: entry.tradition, size: 12, color: c.accent)
                    Text(entry.t("VERSE OF THE DAY", "VERS VAN DE DAG"))
                        .font(.system(size: 10, weight: .semibold)).tracking(1.2).foregroundStyle(c.inkMuted)
                }
                Text(entry.verseText)
                    .font(.serif(family == .systemSmall ? 14 : family == .systemLarge ? 20 : 16))
                    .foregroundStyle(c.ink)
                    .lineLimit(family == .systemSmall ? 6 : family == .systemLarge ? 14 : 5)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Rectangle().fill(c.accent).frame(width: 24, height: 1)
                Text(entry.verseLabel).font(.serif(12, .semibold)).foregroundStyle(c.primary)
                if family == .systemLarge, let saint = entry.saint {
                    Text(saint.name).font(.serif(13)).foregroundStyle(c.inkMuted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

// MARK: Day

struct DayWidgetView: View {
    let entry: DayEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let c = WidgetColors(scheme).c
        content(c)
            .widgetURL(entry.dayURL)
            .containerBackground(for: .widget) { c.background }
    }

    @ViewBuilder private func content(_ c: AgapeColors) -> some View {
        switch family {
        case .accessoryInline:
            Text(entry.dayTitle)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    if entry.fast.level.isFast {
                        Image(systemName: "flame").font(.system(size: 14, weight: .semibold))
                    } else {
                        CrossMark(tradition: entry.tradition, size: 15, color: .primary)
                    }
                    Text("\(entry.day.day)").font(.serif(16, .semibold))
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.weekday).font(.caption2.weight(.semibold)).widgetAccentable()
                Text(entry.dayTitle).font(.serif(14, .semibold)).lineLimit(1)
                Text(entry.fastLine).font(.caption2).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(alignment: .top, spacing: 14) {
                dayColumn(c)
                Rectangle().fill(c.line).frame(width: 1)
                fastColumn(c)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        default:
            VStack(alignment: .leading, spacing: 8) {
                dayColumn(c)
                Spacer(minLength: 0)
                fastBadge(c)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func dayColumn(_ c: AgapeColors) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.weekday.uppercased())
                .font(.system(size: 10, weight: .semibold)).tracking(1.1).foregroundStyle(c.inkMuted).lineLimit(1)
            Text(entry.dayTitle)
                .font(.serif(family == .systemSmall ? 16 : 18, .semibold)).foregroundStyle(c.ink)
                .lineLimit(3).minimumScaleFactor(0.8)
            if entry.saint?.isFeast == true || entry.status.kind == .feast {
                Text("✦ \(entry.status.badge[entry.language])").font(.system(size: 11)).foregroundStyle(c.accent).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fastColumn(_ c: AgapeColors) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.t("FAST", "VASTEN")).font(.system(size: 10, weight: .semibold)).tracking(1.1).foregroundStyle(c.inkMuted)
            Text(entry.fastLine).font(.serif(14, .semibold)).foregroundStyle(c.ink).lineLimit(2)
            if entry.fast.level.isFast {
                HStack(spacing: 6) {
                    ForEach(FastFood.allCases, id: \.self) { food in
                        Image(systemName: food.symbol)
                            .font(.system(size: 11))
                            .foregroundStyle(entry.fast.allowed.contains(food) ? c.primary : c.inkFaint.opacity(0.5))
                    }
                }
            }
            if let period = Fasting.period(entry.tradition, on: entry.day) {
                Text(period.name[entry.language]).font(.system(size: 11)).foregroundStyle(c.inkMuted).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fastBadge(_ c: AgapeColors) -> some View {
        HStack(spacing: 4) {
            if entry.fast.level.isFast {
                Image(systemName: "flame").font(.system(size: 11, weight: .semibold)).foregroundStyle(c.accent)
            } else {
                CrossMark(tradition: entry.tradition, size: 11, color: c.accent)
            }
            Text(entry.fastLine).font(.system(size: 11, weight: .medium)).foregroundStyle(c.primary).lineLimit(2)
        }
    }
}
