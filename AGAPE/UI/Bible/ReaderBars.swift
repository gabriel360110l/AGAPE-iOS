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
}

/** What the middle of the chapter pill shows. */
enum PillMode: Equatable { case chapter, locked, ready, done }

func pillMode(atEnd: Bool, isRead: Bool, gateOpen: Bool, justMarked: Bool) -> PillMode {
    if justMarked { return .done }
    if !atEnd || isRead { return .chapter }
    return gateOpen ? .ready : .locked
}

/**
 * The reader's foot (ReaderBottomBar in ReaderBars.kt): a round button on the left for "Meaning & Church Fathers" and
 * the chapter pill on the right (previous chapter, the chapter's name, next chapter). At the end of the chapter the
 * name gives way to "Mark as read", which fills while the reader stays and is only ready once the gate reaches 1.
 * Folded, the round button tucks away and the pill narrows to the chapter's name. With Liquid Glass on, the pill and
 * the button are glass; with it off they are flat, one solid colour and a hairline, as on Android.
 */
struct ReaderBottomBar: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = 56
    static let foldedHeight: CGFloat = 44

    let title: String
    let folded: Bool
    let mode: PillMode
    let gate: Double
    let isRead: Bool
    let showMeaning: Bool
    let openMeaning: () -> Void
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let pick: () -> Void
    let markRead: () -> Void
    let onExpand: () -> Void

    /** The flat colours of the bar with glass off: dark ink on light pages, a raised surface on dark ones. */
    private var bar: Color { theme.colors.isDark ? theme.colors.surfaceRaised : theme.colors.ink }
    private var on: Color {
        if theme.glass { return theme.colors.ink }
        return theme.colors.isDark ? theme.colors.ink : theme.colors.background
    }

    var body: some View {
        HStack(spacing: folded ? 0 : 12) {
            if showMeaning && !folded {
                meaningButton.transition(.scale.combined(with: .opacity))
            }
            pill.frame(maxWidth: folded ? 220 : .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.85), value: folded)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: mode)
    }

    private var meaningButton: some View {
        Button(action: openMeaning) {
            Image(systemName: "book.pages")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(theme.colors.accentText)
                .frame(width: Self.height, height: Self.height)
                .background(surface(Circle()))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(theme.t("meaning_title"))
        .accessibilityHint(theme.t("meaning_open"))
    }

    @ViewBuilder private func surface<S: Shape>(_ shape: S) -> some View {
        if theme.glass {
            Color.clear.agapeGlass(.clear, in: shape, interactive: true)
        } else {
            shape.fill(bar).overlay(shape.stroke(on.opacity(0.12), lineWidth: 0.8))
        }
    }

    private var pill: some View {
        ZStack {
            if folded {
                Button(action: onExpand) {
                    Text(title).textRole(theme.type.labelLarge).foregroundStyle(on).lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint(theme.t("reader_bars_show"))
            } else {
                HStack(spacing: 0) {
                    arrow("chevron.left", theme.t("reader_previous_chapter"), previous)
                    middle.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 4)
                    arrow("chevron.right", theme.t("reader_next_chapter"), next)
                }
                .padding(.horizontal, 2)
            }
        }
        .frame(height: folded ? Self.foldedHeight : Self.height)
        .background(surface(Capsule()))
        .shadow(color: theme.glass ? .black.opacity(theme.colors.isDark ? 0.3 : 0.12) : .clear, radius: 14, y: 6)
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
 * "Meaning & Church Fathers" on a page of its own, opened from the round button at the reader's foot or from a verse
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
