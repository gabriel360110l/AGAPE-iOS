import SwiftUI
import UIKit

/**
 * A counter being prayed, the same for the prayer rope and the Rosary (CounterState in PrayerCounter.kt): a tap says one
 * prayer, but only once the wait on the bead is over, when the reader asked for one; back undoes exactly that; a bead
 * of the Rosary can be tapped to go to it. Every step is kept, and felt.
 */
@MainActor
@Observable
final class CounterState {
    private(set) var count: PrayerCount
    /** The least time on one bead before the next tap counts; 0 lets every tap count. */
    private(set) var wait: TimeInterval = 0
    /** True while quiet mode is open: the pulse at the markers then follows a switch of its own. */
    var quiet = false

    private let atEnd: AtEnd
    @ObservationIgnored private var gate = PaceGate(minSeconds: 0)
    @ObservationIgnored private var settings: SettingsStore?
    @ObservationIgnored private var marker: (PrayerCount) -> Bool = { $0.complete }
    @ObservationIgnored private var save: (PrayerCount) -> Void = { _ in }
    @ObservationIgnored private var onComplete: () -> Void = {}

    init(_ total: Int, _ atEnd: AtEnd) {
        count = PrayerCount(total)
        self.atEnd = atEnd
    }

    /**
     * Takes the counter up where it was left (`kept`), when its page opens. `seconds` is the wait on each bead for a
     * reader who asked for one; `marker` says which beads are felt as a double pulse, `save` keeps the count, and
     * `onComplete` is told each time the last prayer is said.
     */
    func open(_ settings: SettingsStore, kept: PrayerCount?, seconds: TimeInterval, marker: @escaping (PrayerCount) -> Bool,
              save: @escaping (PrayerCount) -> Void, onComplete: @escaping () -> Void) {
        if let kept { count = kept }
        self.settings = settings
        self.marker = marker
        self.save = save
        self.onComplete = onComplete
        wait = settings.paceWait ? seconds : 0
        gate = PaceGate(minSeconds: wait)
        gate.restart()
    }

    /** One prayer said. Nothing changes while the wait on the bead is not over, or at the end of the Rosary. */
    func tap() {
        guard gate.open() else { return }
        let next = count.next(atEnd)
        guard next != count else { return }
        step(to: next)
        if next.complete { onComplete() }
    }

    /** One prayer back; undoes `tap` exactly, also over the end of a round. */
    func back() {
        let before = count.back()
        guard before != count else { return }
        set(before)
    }

    /** Straight to `said` prayers said, as when a bead of the Rosary is tapped. */
    func jump(to said: Int) {
        let next = count.jump(said)
        if next != count { step(to: next) }
    }

    /** From nothing again, with `total` prayers: another size of rope, or the Rosary once more. */
    func restart(_ total: Int? = nil) { set(PrayerCount(total ?? count.total)) }

    private func step(to next: PrayerCount) {
        set(next)
        guard let settings else { return }
        CounterHaptics.buzz(buzzFor(marker: marker(next), vibration: settings.prayerVibration, quiet: quiet,
                                    quietMarkers: settings.quietMarkers))
    }

    private func set(_ next: PrayerCount) {
        count = next
        save(next)
        gate.restart()
    }
}

/**
 * What is kept only for the day it was written on: the counts of the hours and of the Rosary, and the mysteries prayed
 * (prayerProgress on Android).
 */
enum DailyCounts {
    private static func storageKey(_ key: String) -> String { "count.\(key)" }

    static func text(_ key: String, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) -> String? {
        guard let value = defaults.string(forKey: storageKey(key)) else { return nil }
        let parts = value.split(separator: "@", maxSplits: 1)
        return parts.count == 2 && String(parts[0]) == today.description ? String(parts[1]) : nil
    }

    static func saveText(_ key: String, _ text: String, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) {
        defaults.set("\(today.description)@\(text)", forKey: storageKey(key))
    }

    static func load(_ key: String, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) -> PrayerCount? {
        PrayerCount.decode(text(key, today: today, defaults: defaults))
    }

    static func save(_ key: String, _ count: PrayerCount, today: CivilDate = CivilDate(), defaults: UserDefaults = .standard) {
        saveText(key, count.encode(), today: today, defaults: defaults)
    }
}

/**
 * Next on a counter. For a reader who asked to wait on each bead it fills while the prayer is said, and opens once it
 * is full; without a wait it is simply the main button (PaceButton.kt).
 */
struct PaceButton: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let counter: CounterState
    var enabled = true

    @State private var ready = true
    @State private var filled: CGFloat = 0

    /** Every step begins the wait anew. */
    private struct Hold: Hashable {
        let count: PrayerCount
        let wait: TimeInterval
    }

    var body: some View {
        // The button itself keeps its place and size while it is covered.
        PrimaryButton(title: title, enabled: enabled) { counter.tap() }
            .opacity(ready ? 1 : 0)
            .accessibilityHidden(!ready)
            .overlay { if !ready { filling } }
            .task(id: Hold(count: counter.count, wait: counter.wait)) { await hold() }
    }

    private var filling: some View {
        let c = theme.colors
        let words = Text(theme.t("pace_praying")).textRole(theme.type.labelLarge).frame(maxWidth: .infinity, maxHeight: .infinity)
        return ZStack {
            c.primary.opacity(0.16)
            words.foregroundStyle(c.primary)
            // The same words in the ink of the button, coming in with its colour.
            words.foregroundStyle(c.onPrimary)
                .background(c.primary.opacity(0.82))
                .mask(alignment: .leading) { Rectangle().scaleEffect(x: max(filled, 0.001), anchor: .leading) }
                .accessibilityHidden(true)
        }
        .clipShape(Capsule())
        .overlay(Capsule().stroke(c.primary.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func hold() async {
        guard counter.wait > 0, enabled else { ready = true; return }
        ready = false
        filled = 0
        // One frame empty, so the filling starts there.
        try? await Task.sleep(for: .milliseconds(30))
        guard !Task.isCancelled else { return }
        // Without animations it does not fill: it waits, and then opens at once.
        if !reduceMotion { withAnimation(.linear(duration: counter.wait)) { filled = 1 } }
        try? await Task.sleep(for: .seconds(counter.wait))
        if !Task.isCancelled { ready = true }
    }
}

extension View {
    /**
     * What VoiceOver says of a counter: `description`, the prayer and how far; a double tap counts, and there is an
     * action to go one back (counterSemantics in PrayerCounter.kt).
     */
    func countsPrayers(_ counter: CounterState, _ description: String) -> some View {
        modifier(CountsPrayers(counter: counter, description: description))
    }

    /** The screen stays on for as long as this page is open: a prayer is not touched for minutes (QuietWhilePraying). */
    func keepsScreenOn() -> some View { modifier(KeepsScreenOn()) }
}

private struct CountsPrayers: ViewModifier {
    @Environment(\.agape) private var theme
    let counter: CounterState
    let description: String

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(description)
            .accessibilityHint(theme.t("counter_tap"))
            .accessibilityAddTraits([.isButton, .updatesFrequently])
            .accessibilityAction(.default) { counter.tap() }
            .accessibilityAction(named: theme.t("counter_back")) { counter.back() }
    }
}

private struct KeepsScreenOn: ViewModifier {
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { ScreenOn.hold(id) }
            .onDisappear { ScreenOn.release(id) }
    }
}

/** Who asks for the screen to stay on; one page can lie over another, and it goes off again after the last. */
@MainActor
private enum ScreenOn {
    private static var holders: Set<UUID> = []

    static func hold(_ id: UUID) { holders.insert(id); update() }
    static func release(_ id: UUID) { holders.remove(id); update() }

    private static func update() { UIApplication.shared.isIdleTimerDisabled = !holders.isEmpty }
}
