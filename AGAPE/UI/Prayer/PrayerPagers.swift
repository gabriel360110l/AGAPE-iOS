import SwiftUI

/**
 * Cards swiped one at a time: the next one rises into place while this one sinks away, and the dots below show which
 * one is shown (the pagers of PrayerScreen.kt).
 */
struct CardPager<Item: Identifiable, Card: View>: View {
    let items: [Item]
    @ViewBuilder let card: (Item) -> Card
    @State private var page: Item.ID? = nil

    var body: some View {
        VStack(spacing: 14) {
            CardRow(items: items, page: $page, card: card)
            PagerDots(count: items.count, current: items.firstIndex { $0.id == page } ?? 0)
        }
    }
}

/** The row of a pager: each card as wide as the page, one swipe apart. */
struct CardRow<Item: Identifiable, Card: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let items: [Item]
    @Binding var page: Item.ID?
    @ViewBuilder let card: (Item) -> Card

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(items) { item in
                    card(item)
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] content, phase in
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

/** The prayer ropes one at a time, a large card per rope. Both are open to everyone; the reader's own Church's comes first. */
struct RopePager: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    private enum Rope: String, Identifiable {
        case chotki, rosary
        var id: String { rawValue }
    }

    var body: some View {
        let ropes: [Rope] = model.tradition == .catholic ? [.rosary, .chotki] : [.chotki, .rosary]
        CardPager(items: ropes) { rope in card(rope) }
    }

    private func card(_ rope: Rope) -> some View {
        let c = theme.colors
        return AgapeCard(padding: 24, action: { nav.open(rope == .rosary ? .hour(RosaryView.id) : .chotki) }) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(theme.t(rope == .rosary ? "rosary_title" : "rope_chotki")).textRole(theme.type.headlineSmall)
                        .foregroundStyle(c.ink).lineLimit(1).minimumScaleFactor(0.8)
                    Text(subtitle(rope)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .lineLimit(2, reservesSpace: true).padding(.top, 4)
                    PagerButton(text: theme.t("prayer_begin")).padding(.top, 12)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Group {
                    if rope == .rosary { RosaryMark() } else { ChotkiMark() }
                }
                .frame(width: 84, height: 84)
            }
        }
    }

    private func subtitle(_ rope: Rope) -> String {
        if rope == .rosary { return MysterySet.today.title[theme.language] }
        return theme.t(model.tradition == .easternOrthodox ? "rope_chotki_sub" : "rope_sub_jesus_prayer")
    }
}

/** The services and rules of prayer, one card each, swiped like the prayer ropes. */
struct ServicePager: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let services: [PrayerHour]
    let open: (String) -> Void

    /** Taller with larger text, so the words keep their room; the same for every service. */
    private var height: CGFloat { 210 * (1 + max(0, model.settings.fontScale - 1) * 0.8) }

    var body: some View {
        CardPager(items: services) { service in card(service) }
    }

    private func card(_ service: PrayerHour) -> some View {
        let c = theme.colors
        let lang = theme.language
        let number = (services.firstIndex { $0.id == service.id } ?? 0) + 1
        let subtitle = service.subtitle?[lang] ?? ""
        return AgapeCard(padding: 24, action: { open(service.id) }, fillsHeight: true) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Kicker(theme.t("prayer_service_n", number, services.count), color: c.inkMuted)
                    Text(service.name[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                        .lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Candle().stroke(c.accent, style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
                    .frame(width: 30, height: 30).accessibilityHidden(true)
            }
            Text(subtitle.isEmpty ? service.theme?[lang] ?? "" : subtitle).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                .lineLimit(3).padding(.top, 8)
            Spacer(minLength: 8)
            PagerButton(text: theme.t("prayer_open"))
        }
        .multilineTextAlignment(.leading)
        .frame(height: height)
    }
}

/** What a card does, on a filled pill; the whole card is the button. */
private struct PagerButton: View {
    @Environment(\.agape) private var theme
    let text: String

    var body: some View {
        Text(text).textRole(theme.type.labelLarge).foregroundStyle(theme.colors.onPrimary)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(theme.colors.primary, in: Capsule())
    }
}

/** A lit candle in lines, the app's own icon on Android (AgapeIcons.kt), in a box of 24. */
private struct Candle: Shape {
    func path(in rect: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        var p = Path()
        // The flame, the candle and its foot.
        p.move(to: at(12, 2.5))
        p.addCurve(to: at(14.4, 7.2), control1: at(13.8, 4.6), control2: at(14.4, 6.1))
        p.addCurve(to: at(12, 9.6), control1: at(14.4, 8.6), control2: at(13.3, 9.6))
        p.addCurve(to: at(9.6, 7.2), control1: at(10.7, 9.6), control2: at(9.6, 8.6))
        p.addCurve(to: at(12, 2.5), control1: at(9.6, 6.1), control2: at(10.2, 4.6))
        p.closeSubpath()
        p.addRect(CGRect(x: 9, y: 12, width: 6, height: 9))
        p.move(to: at(6.5, 21))
        p.addLine(to: at(17.5, 21))
        return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}
