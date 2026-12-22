import SwiftUI
import UIKit

/**
 * When "Mark as read" may be tapped (ReaderBars.kt). Two things must both be true, so nobody ticks a chapter off by
 * flinging to its end: enough time spent on the chapter for its length (a fast skim, `skimWpm` words a minute, at
 * least `minReadMs` and at most `maxReadMs`), and a short stay at its end (`endDwellMs`).
 */
enum ReadGate {
    static let endDwellMs = 1_500
    static let skimWpm = 700
    static let minReadMs = 5_000
    static let maxReadMs = 90_000

    static func words(_ texts: [String]) -> Int {
        texts.reduce(0) { $0 + $1.split(whereSeparator: { $0.isWhitespace }).count }
    }

    static func minReadMs(words: Int) -> Int {
        min(max(max(words, 0) * 60_000 / skimWpm, minReadMs), maxReadMs)
    }

    /** 0 to 1: how far the button is from being ready; the slower of the two conditions decides. */
    static func progress(readMs: Int, endMs: Int, words: Int) -> Double {
        let read = Double(readMs) / Double(minReadMs(words: words))
        let end = Double(endMs) / Double(endDwellMs)
        return min(max(min(read, end), 0), 1)
    }

    static func open(readMs: Int, endMs: Int, words: Int) -> Bool {
        readMs >= minReadMs(words: words) && endMs >= endDwellMs
    }
}

/**
 * Folds the reader's bars as the tab bar does: scroll gathered in one direction, a turn starts it afresh, so a slow
 * scroll folds as surely as a fling. `onScroll` takes the change of the scroll offset (positive while reading on, down
 * the chapter) and answers true to fold, false to open, nil to leave the bars as they are.
 */
struct ScrollFold {
    var threshold: CGFloat = 40
    private var run: CGFloat = 0

    init(threshold: CGFloat = 40) { self.threshold = threshold }

    mutating func onScroll(_ dy: CGFloat) -> Bool? {
        if dy == 0 { return nil }
        run = run * dy < 0 ? dy : run + dy
        if run > threshold { return true }
        if run < -threshold { return false }
        return nil
    }

    /** A tap opens the bars for good: the scroll before it no longer counts. */
    mutating func reset() { run = 0 }
}

/** What the middle of the chapter pill shows. */
enum PillMode: Equatable { case chapter, locked, ready, done }

func pillMode(atEnd: Bool, isRead: Bool, gateOpen: Bool, justMarked: Bool) -> PillMode {
    if justMarked { return .done }
    if !atEnd || isRead { return .chapter }
    return gateOpen ? .ready : .locked
}

/**
 * Where the reader's bars stand at each moment of the fold (BarGeometry in Bars.kt), as plain sums so they can be
 * tested. The tabs' row:
 *
 *     open:     [ Home  Bible  Prayer  Calendar  Search ]   with the chapter pill above it
 *     folded:   (Bible)        [ Genesis 1 ]       (Search)
 */
enum BarGeometry {
    /** Height of the tabs' glass, open or folded. */
    static let tabBar: CGFloat = 64
    /** Height of the chapter pill, open and folded. */
    static let pillFull: CGFloat = 56
    static let pillFolded: CGFloat = 44
    /** Least room between the folded pill and a bubble, and between the open pill and the tabs. */
    static let gap: CGFloat = 12
    static let side: CGFloat = 16
    static let pillMaxFolded: CGFloat = 280
    /** The labels have faded here and the pill starts to come down. */
    static let dropFrom: CGFloat = 0.5
    /** The glass has drawn back to its bubble here, before the pill reaches its row. */
    static let clearAt: CGFloat = 0.7

    private static func clamp(_ v: CGFloat) -> CGFloat { min(max(v, 0), 1) }
    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
    private static func narrowing(_ fold: CGFloat) -> CGFloat { clamp(fold / clearAt) }

    /** Width of the tabs' glass in a row of `row`. */
    static func glassWidth(_ fold: CGFloat, row: CGFloat) -> CGFloat { lerp(row, tabBar, narrowing(fold)) }

    /** The chapter pill, centred; `bottom` is the room under it, down to the foot of the tabs' row. */
    struct Pill: Equatable { var width, height, bottom: CGFloat }

    static func pill(_ fold: CGFloat, row: CGFloat) -> Pill {
        let t = clamp(fold)
        let between = row - (tabBar + gap) * 2
        let width = lerp(row, min(between, pillMaxFolded), narrowing(t))
        let height = lerp(pillFull, pillFolded, narrowing(t))
        let drop = clamp((t - dropFrom) / (1 - dropFrom))
        // Squared: a slow start, so the pill is still above the row while the glass draws back.
        let centre = lerp(tabBar + gap + pillFull / 2, tabBar / 2, drop * drop)
        return Pill(width: width, height: height, bottom: centre - height / 2)
    }

    /** Room the open bars take above the foot of the tabs' row. */
    static let openHeight = tabBar + gap + pillFull
}

/**
 * The reader's foot (ReaderBottomBar in ReaderBars.kt, with the tab bar of FloatingBottomBar.kt): the app's five tabs
 * and above them the chapter pill (previous chapter, the chapter's name, next chapter). At the end of the chapter the
 * name gives way to "Mark as read", which fills while the reader stays and is only ready once the gate reaches 1.
 *
 * Reading on folds everything with one animation, `fold` (0 open, 1 folded): the tabs draw back into two bubbles, the
 * current tab and Search, and the pill comes down between them. The system's own tab bar folds by its own rules and
 * cannot be told to open, so the reader hides it and draws these. With Liquid Glass on they are glass; with it off
 * they are flat, one solid colour and a hairline.
 */
struct ReaderBottomBar: View, Animatable {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var fold: CGFloat
    let title: String
    let mode: PillMode
    let gate: Double
    let isRead: Bool
    let current: AppTab
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let pick: () -> Void
    let markRead: () -> Void
    let onExpand: () -> Void
    let onSelect: (AppTab) -> Void

    var animatableData: CGFloat {
        get { fold }
        set { fold = newValue }
    }

    /** The spring may shoot past its end; the bars may not. */
    private var t: CGFloat { min(max(fold, 0), 1) }

    /** The flat colours of the bars with glass off: dark ink on light pages, a raised surface on dark ones. */
    private var bar: Color { theme.colors.isDark ? theme.colors.surfaceRaised : theme.colors.ink }
    private var on: Color {
        if theme.glass { return theme.colors.ink }
        return theme.colors.isDark ? theme.colors.ink : theme.colors.background
    }
    /** The colour of the chosen tab, legible on glass over the page as well as on the flat bar. */
    private var chosen: Color { theme.glass ? theme.colors.accentText : theme.colors.accent }

    var body: some View {
        GeometryReader { geo in
            let row = max(geo.size.width - BarGeometry.side * 2, 0)
            let place = BarGeometry.pill(t, row: row)
            // Phones with a home indicator: the row may stand a little lower than the safe area, as the system's bar does.
            let lower: CGFloat = geo.safeAreaInsets.bottom > 20 ? 12 : -8
            GlassGroup(spacing: 6) {
                ZStack(alignment: .bottom) {
                    tabs(row: row)
                    onBar(pill.frame(width: place.width, height: place.height).clipShape(Capsule()))
                        .padding(.bottom, max(place.bottom, 0))
                }
                .frame(width: row, height: BarGeometry.openHeight, alignment: .bottom)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            .offset(y: lower)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: mode)
    }

    /** The bars' own material. The glass goes on the content itself: glass laid behind or over it would blur the labels. */
    @ViewBuilder private func onBar<Content: View>(_ content: Content) -> some View {
        if theme.glass {
            content.agapeGlass(.clear, in: Capsule(), interactive: true)
        } else {
            content.background(Capsule().fill(bar).overlay(Capsule().stroke(on.opacity(0.12), lineWidth: 0.8)))
        }
    }

    // MARK: Tabs

    private static let places: [(tab: AppTab, key: String, icon: String)] = [
        (.home, "tab_home", "house"), (.bible, "tab_bible", "book"), (.prayer, "tab_prayer", "flame"),
        (.calendar, "calendar_title", "calendar"), (.search, "tab_search", "magnifyingglass"),
    ]

    private func tabs(row: CGFloat) -> some View {
        let size = BarGeometry.tabBar
        return ZStack {
            if t > 0.01 && current != .search {
                onBar(searchBubble)
                .scaleEffect(0.6 + 0.4 * t)
                .opacity(t)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            onBar(places.frame(width: BarGeometry.glassWidth(t, row: row), height: size).clipShape(Capsule()))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: row, height: size)
    }

    private var searchBubble: some View {
        Button { onSelect(.search) } label: {
            Image(systemName: "magnifyingglass").font(.system(size: 22, weight: .medium)).foregroundStyle(on)
                .frame(width: BarGeometry.tabBar, height: BarGeometry.tabBar).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t("tab_search"))
    }

    /** The five tabs, or folded only the current one. */
    @ViewBuilder private var places: some View {
        if t < 0.5 {
            HStack(spacing: 0) {
                ForEach(Self.places, id: \.key) { tab in tabButton(tab.tab, tab.key, tab.icon) }
            }
            .padding(4)
            .opacity(1 - 2 * t)
        } else {
            bubble.opacity(2 * t - 1)
        }
    }

    private func tabButton(_ tab: AppTab, _ key: String, _ icon: String) -> some View {
        let selected = tab == current
        return Button { onSelect(tab) } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).symbolVariant(selected ? .fill : .none).font(.system(size: 19, weight: .medium)).frame(height: 23)
                Text(theme.t(key)).font(.system(size: 10, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(selected ? chosen : on.opacity(0.78))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Capsule().fill(selected ? theme.colors.accent.opacity(theme.glass ? 0.18 : 0.30) : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t(key))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /** Folded: the current tab in its bubble; a tap opens all bars again. */
    private var bubble: some View {
        let tab = Self.places.first { $0.tab == current } ?? Self.places[1]
        return Button(action: onExpand) {
            Image(systemName: tab.icon).symbolVariant(.fill).font(.system(size: 21, weight: .medium)).foregroundStyle(chosen)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t(tab.key))
        .accessibilityHint(theme.t("tab_bar_open"))
    }

    // MARK: The chapter pill

    @ViewBuilder private var pill: some View {
        if t < 0.5 {
            HStack(spacing: 0) {
                arrow("chevron.left", theme.t("reader_previous_chapter"), previous)
                middle.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 4)
                arrow("chevron.right", theme.t("reader_next_chapter"), next)
            }
            .padding(.horizontal, 4)
            .opacity(1 - 2 * t)
        } else {
            Button(action: onExpand) {
                Text(title).textRole(theme.type.labelLarge).foregroundStyle(on).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(theme.t("reader_bars_show"))
            .opacity(2 * t - 1)
        }
    }

    private func arrow(_ symbol: String, _ label: String, _ action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold))
                .foregroundStyle(on.opacity(action == nil ? 0.25 : 0.9))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var middle: some View {
        let c = theme.colors
        let label = theme.t("reader_mark_read")
        switch mode {
        case .chapter:
            Button(action: pick) {
                HStack(spacing: 4) {
                    Text(title).textRole(theme.type.labelLarge).foregroundStyle(on).lineLimit(1)
                    if isRead {
                        Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(c.accent)
                            .accessibilityLabel(theme.t("reader_read_done"))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(theme.t("reader_jump"))
            .transition(.opacity)
        case .locked:
            // Not ready yet: the words are there but faint, and a flat band fills behind them while the reader stays.
            ZStack(alignment: .leading) {
                Capsule().fill(on.opacity(0.06))
                GeometryReader { g in
                    Capsule().fill(c.accent.opacity(0.22)).frame(width: g.size.width * gate)
                }
                Text(label).textRole(theme.type.labelLarge).foregroundStyle(on.opacity(0.5)).lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
            .clipShape(Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(theme.t("reader_mark_wait"))
            .transition(.opacity)
        case .ready:
            Button(action: markRead) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold))
                    Text(label).textRole(theme.type.labelLarge).lineLimit(1)
                }
                .foregroundStyle(c.onPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Capsule().fill(c.primary))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .transition(.opacity)
        case .done:
            Text(theme.t("reader_read_done")).textRole(theme.type.labelLarge).foregroundStyle(c.accentText).lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
        }
    }
}

/**
 * "Meaning & Church Fathers" on a page of its own, opened from the "i" in the reader's top bar or from a verse
 * (ChapterMeaningScreen.kt): the explanation, the Fathers, the liturgy and where else to read.
 */
struct ChapterMeaningSheet: View {
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let title: String
    let book: String
    let chapter: Int
    let meaning: ChapterMeaning?
    let openReference: (String, Int, Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                ChapterMeaningSection(book: book, chapter: chapter, meaning: meaning) { b, ch, v in
                    dismiss()
                    openReference(b, ch, v)
                }
                .padding(.horizontal, 16).padding(.bottom, 32)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .background(theme.colors.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(theme.t("close"))
                }
            }
        }
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
    }
}
