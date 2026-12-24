import SwiftUI
import UIKit

/*
 * A page with its title large at its top says it once: the bar stays empty for as long as that title is in sight, as on
 * Android (DetailTopBar("")), and takes it over when it has scrolled away, as iPhone apps do.
 */

extension View {
    /** The large title at the top of a page. */
    func largeTitle() -> some View { modifier(LargeTitle()) }

    /** On the scroll view of a page with a `largeTitle()`: the title its bar takes over. */
    func titleInBar(_ title: String) -> some View { modifier(TitleInBar(title: title)) }

    /** The title of a sheet with a button on either side of it: it gets smaller there, where the system would cut it off. */
    func sheetTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                }
            }
    }
}

/**
 * A title that keeps its words whole. The longest ones ("Gedaanteverandering") are wider than their column on a small
 * phone or in large letters, and broke off in the middle: then the title gets smaller, by as much as that word needs.
 */
struct TitleText: View {
    let text: String
    let role: TextRole
    /** No column it stands in is narrower: a title whose words are shorter than this needs no fitting. */
    let column: CGFloat

    init(_ text: String, _ role: TextRole, column: CGFloat = 150) {
        self.text = text
        self.role = role
        self.column = column
    }

    var body: some View {
        let widest = Self.widestWord(of: text, in: role)
        if widest < column {
            Text(text).textRole(role)
        } else {
            ViewThatFits(in: .horizontal) {
                title(1, widest); title(0.9, widest); title(0.8, widest); title(0.7, widest); title(0.6, widest); title(0.5, widest)
            }
        }
    }

    /** Counts as fitting wherever its widest word does; it then wraps as any text. */
    private func title(_ share: CGFloat, _ widest: CGFloat) -> some View {
        Text(text).textRole(role.scaled(share)).frame(idealWidth: widest * share)
    }

    /** A line may also end after a hyphen or a dash. */
    static func widestWord(of text: String, in role: TextRole) -> CGFloat {
        let words = text.replacingOccurrences(of: "([-–—])", with: "$1 ", options: .regularExpression).split(separator: " ")
        let font = role.uiFont
        return (words.map { NSAttributedString(string: String($0), attributes: [.font: font]).size().width }.max() ?? 0).rounded(.up) + 1
    }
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

/** The heading of a tab whose bar belongs to its search field: in that bar, in the letters the other tabs have theirs in. */
struct TabHeading: ToolbarContent {
    let title: String

    var body: some ToolbarContent {
        // The system would otherwise repeat the title in the middle.
        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) { HeadingInBar(title: title) }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { HeadingInBar(title: title) }
        }
    }
}

private struct HeadingInBar: View {
    @Environment(\.agape) private var theme
    let title: String

    var body: some View {
        // As large as the bar is high at most.
        let role = theme.type.displaySmall
        Text(title).textRole(role.scaled(min(36 / role.size, 1))).foregroundStyle(theme.colors.ink)
            .lineLimit(1).fixedSize()
            .accessibilityAddTraits(.isHeader)
    }
}
