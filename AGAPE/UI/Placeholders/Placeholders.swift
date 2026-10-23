import SwiftUI

/** A calm page for a tab whose screens are still being ported from the Android app. */
private struct ComingSoon: View {
    @Environment(\.agape) private var theme
    let titleKey: String
    let systemImage: String
    let en: String
    let nl: String

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(theme.t(titleKey)).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                    .padding(.top, 8)
                AgapeCard {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: systemImage).font(.title2).foregroundStyle(c.accent)
                        Text(theme.language == .dutch ? nl : en)
                            .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct CalendarPlaceholderView: View {
    var body: some View {
        ComingSoon(titleKey: "calendar_title", systemImage: "calendar",
                   en: "Feasts per tradition, the Gregorian, Julian and Coptic dates, the commemorations of each day and their readings follow here.",
                   nl: "Hier komen de feesten per traditie, de Gregoriaanse, Juliaanse en Koptische datum, de gedachtenissen van elke dag en hun lezingen.")
    }
}

struct PrayerPlaceholderView: View {
    var body: some View {
        ComingSoon(titleKey: "tab_prayer", systemImage: "flame",
                   en: "The hours of prayer follow here: the Horologion, the Agpeya and the Liturgy of the Hours, with the Rosary for Catholics.",
                   nl: "Hier komen de gebedsuren: het Horologion, de Agpeya en het Getijdengebed, met de rozenkrans voor katholieken.")
    }
}

struct SearchPlaceholderView: View {
    @State private var query = ""
    var body: some View {
        ComingSoon(titleKey: "tab_search", systemImage: "magnifyingglass",
                   en: "Search through everything offline follows here: references, books, verses, prayers, councils, Fathers and saints.",
                   nl: "Hier komt zoeken door alles, ook offline: verwijzingen, boeken, verzen, gebeden, concilies, kerkvaders en heiligen.")
            .searchable(text: $query)
    }
}
