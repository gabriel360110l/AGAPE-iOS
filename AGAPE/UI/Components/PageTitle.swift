import SwiftUI

/*
 * A page with its title large at its top says it once: the bar stays empty for as long as that title is in sight, as on
 * Android (DetailTopBar("")), and takes it over when it has scrolled away, as iPhone apps do.
 */

extension View {
    /** The large title at the top of a page. */
    func largeTitle() -> some View { modifier(LargeTitle()) }

    /** On the scroll view of a page with a `largeTitle()`: the title its bar takes over. */
    func titleInBar(_ title: String) -> some View { modifier(TitleInBar(title: title)) }
}

/** Where the large title ends and where the bar does, down the screen; only the change between the two is told on. */
@MainActor
@Observable
private final class TitlePlace {
    private(set) var gone = false
    @ObservationIgnored var foot: CGFloat? { didSet { update() } }
    @ObservationIgnored var bar: CGFloat = 0 { didSet { update() } }

    private func update() {
        let now = foot.map { $0 < bar + 6 } ?? false
        if now != gone { gone = now }
    }
}

private struct LargeTitle: ViewModifier {
    @Environment(TitlePlace.self) private var place: TitlePlace?

    func body(content: Content) -> some View {
        content
            .accessibilityAddTraits(.isHeader)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { place?.foot = $0 }
    }
}

private struct TitleInBar: ViewModifier {
    @State private var place = TitlePlace()
    let title: String

    func body(content: Content) -> some View {
        content
            .environment(place)
            // The page itself begins where its bar ends.
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { place.bar = $0 }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { BarTitle(title: title, place: place) }
            }
    }
}

private struct BarTitle: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let place: TitlePlace

    var body: some View {
        Text(title).font(.headline).foregroundStyle(theme.colors.ink)
            .lineLimit(1).minimumScaleFactor(0.8)
            .opacity(place.gone ? 1 : 0)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: place.gone)
            .accessibilityHidden(!place.gone)
    }
}
