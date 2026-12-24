import SwiftUI

/** The places the guided tour explains, in order (TourStop on Android). Me is the profile behind the gear on Home. */
enum TourStop: String, CaseIterable {
    case home = "HOME", bible = "BIBLE", prayer = "PRAYER", me = "ME"

    init?(_ tab: AppTab) {
        switch tab {
        case .home: self = .home
        case .bible: self = .bible
        case .prayer: self = .prayer
        case .calendar, .search: return nil
        }
    }

    var key: String { rawValue.lowercased() }
    var tabKey: String { "tab_\(key)" }
}

/** Explains a place the first time it is opened, and points to the places not yet visited. */
struct TourOverlay: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let stop: TourStop
    @State private var shown = false

    var body: some View {
        let c = theme.colors
        let seen = model.settings.tourSeen
        let next = TourStop.allCases.first { $0 != stop && !seen.contains($0.rawValue) }
        ZStack(alignment: .bottom) {
            Color.black.opacity(shown ? 0.32 : 0).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
            if shown {
                AgapeCard {
                    // Only known stops other than this one count, so an old stored value can never make it "5 of 4".
                    let done = seen.filter { $0 != stop.rawValue && TourStop(rawValue: $0) != nil }.count
                    Kicker(theme.t("tour_kicker", min(done + 1, TourStop.allCases.count), TourStop.allCases.count))
                    Text(theme.t("tour_\(stop.key)_title")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 6)
                    Text(theme.t("tour_\(stop.key)_body")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                    if let next {
                        // Me is not a tab on iOS but the gear on Home.
                        Text(next == .me
                             ? (theme.language == .dutch ? "Tik hierna op het tandwiel op Home." : "Next, tap the gear on Home.")
                             : theme.t("tour_next_hint", theme.t(next.tabKey))).textRole(theme.type.bodySmall)
                            .foregroundStyle(c.accentText).padding(.top, 10)
                    }
                    Ornament().frame(maxWidth: .infinity).padding(.vertical, 14)
                    PrimaryButton(title: theme.t("tour_got_it")) {
                        withAnimation(.easeOut(duration: 0.25)) { _ = model.settings.tourSeen.insert(stop.rawValue) }
                    }
                }
                // A solid card: glass lets the page shine through the explanation, and over a ground of its own it leaves a paler patch.
                .transformEnvironment(\.agape) { $0.glass = false }
                .padding(16)
                .padding(.bottom, 60)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isModal)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.spring(duration: 0.45)) { shown = true }
        }
    }
}
