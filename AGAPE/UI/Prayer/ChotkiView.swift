import SwiftUI

/**
 * The prayer rope for the Jesus Prayer, with the cross of the reader's Church (PrayerRopeScreen.kt). The whole page is
 * the tap area: a tap anywhere moves one knot on, while the buttons and choices keep their own taps. It has 33, 50 or
 * 100 knots, and a larger one, felt as a double pulse, after every 10, 25 or 33, or none. On those the Mother of God is
 * asked to pray for us on the Byzantine chotki; the other traditions keep the Jesus Prayer on every knot. Counting only
 * hides the prayer and the explanation. The count is kept, so the rope can be put down and taken up again.
 */
struct ChotkiView: View {
    private static let countKey = "rope.count"
    /** The least time on one knot, for a reader who asked to wait on each. */
    private static let knotSeconds: TimeInterval = 2

    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var counter = CounterState(PrayerRope.sizes[0], .wrap)
    /** Asking before the count is cleared: the size of the rope to begin again with, or nil when not asking. */
    @State private var restartWith: Int?
    @State private var quiet = false

    private var tradition: Tradition { model.tradition }
    private var count: PrayerCount { counter.count }

    /** The prayer of this knot: on a marker of the chotki, to the Mother of God. */
    private var prayer: String {
        let marker = PrayerRope.isMarker(count.done, every: model.settings.ropeMarkers) ? PrayerRope.markerPrayer(tradition) : nil
        return (marker ?? PrayerRope.prayer)[theme.language]
    }

    private var aboutKey: String {
        switch tradition {
        case .easternOrthodox: "rope_chotki_about"
        case .orientalOrthodox: "rope_about_oo"
        case .catholic: "rope_about_ca"
        }
    }

    private var description: String { theme.t("counter_a11y", theme.t("rope_chotki"), count.done, count.total) }
    private var progress: String {
        theme.t("rope_of", count.total) + (count.rounds > 0 ? " · " + theme.t("rope_rounds", count.rounds) : "")
    }
    private var asking: Binding<Bool> { Binding { restartWith != nil } set: { if !$0 { restartWith = nil } } }

    var body: some View {
        let c = theme.colors
        let settings = model.settings
        ScrollView {
            VStack(spacing: 0) {
                Kicker(theme.t(tradition == .easternOrthodox ? "rope_chotki_sub" : "rope_sub_jesus_prayer"))
                choices.padding(.top, 12)
                ring.padding(.top, 10)
                if !settings.ropeCounterOnly {
                    Text(prayer).textRole(theme.type.scripture).foregroundStyle(c.ink)
                        .contentTransition(.opacity)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)
                }
                Text(theme.t("quiet_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).padding(.top, 8)
                PaceButton(title: theme.t("rope_next"), counter: counter).padding(.top, 14)
                HStack(spacing: 20) {
                    Button(theme.t("rosary_previous")) { counter.back() }
                        .disabled(count.done == 0 && count.rounds == 0)
                    Button(theme.t("rope_restart")) { restart(with: count.total) }
                    Button(theme.t(settings.ropeCounterOnly ? "rope_show_prayer" : "rope_counter_only")) {
                        withAnimation(.snappy) { settings.ropeCounterOnly.toggle() }
                    }
                }
                .quietButton()
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.vertical, 14)
                if !settings.ropeCounterOnly {
                    AgapeCard(tonal: true) {
                        Text(theme.t(aboutKey)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .multilineTextAlignment(.center)
            .animation(reduceMotion ? nil : .snappy, value: count)
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .contentShape(Rectangle())
        .onTapGesture { counter.tap() }
        .navigationTitle(theme.t("rope_chotki"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .hidesTabBar()
        .keepsScreenOn()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { quiet = true } label: { Image(systemName: "moon") }
                    .accessibilityLabel(theme.t("quiet_mode"))
            }
        }
        .fullScreenCover(isPresented: $quiet) {
            QuietCounter(counter: counter, headline: "\(count.done)", detail: progress, text: settings.ropeCounterOnly ? nil : prayer,
                         description: description) { quiet = false }
                .environment(\.agape, theme)
        }
        .alert(theme.t("rope_restart_title"), isPresented: asking, presenting: restartWith) { size in
            Button(theme.t("rope_restart"), role: .destructive) { counter.restart(size) }
            Button(theme.t("cancel"), role: .cancel) {}
        } message: { _ in
            Text(theme.t("rope_restart_text"))
        }
        .onAppear(perform: open)
    }

    private func open() {
        let kept = PrayerCount.decode(UserDefaults.standard.string(forKey: Self.countKey))
        counter.open(model.settings, kept: kept.flatMap { PrayerRope.sizes.contains($0.total) ? $0 : nil }, seconds: Self.knotSeconds,
                     marker: { [settings = model.settings] in PrayerRope.isMarker($0.done, every: settings.ropeMarkers) || $0.complete },
                     save: { UserDefaults.standard.set($0.encode(), forKey: Self.countKey) },
                     onComplete: { [progress = model.progress, title = theme.t("rope_chotki")] in
                         progress.markHourPrayed(ref: "prayer:chotki", title: title)
                     })
    }

    /** Begins again with `size` knots; asks first when something has been counted. */
    private func restart(with size: Int) {
        if count.done == 0 && count.rounds == 0 { counter.restart(size) } else { restartWith = size }
    }

    /** How many knots, and after how many of them a larger one. */
    private var choices: some View {
        VStack(spacing: 10) {
            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(PrayerRope.sizes, id: \.self) { size in
                        ChoicePill(text: theme.t("rope_knots", size), selected: count.total == size) {
                            if size != count.total { restart(with: size) }
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                Text(theme.t("rope_markers")).textRole(theme.type.labelMedium).foregroundStyle(theme.colors.inkMuted)
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(PrayerRope.markerChoices, id: \.self) { every in
                            ChoicePill(text: every == 0 ? theme.t("rope_markers_none") : "\(every)", selected: model.settings.ropeMarkers == every) {
                                withAnimation(.snappy) { model.settings.ropeMarkers = every }
                            }
                        }
                    }
                }
                // The numbers keep their width: a row of glass would otherwise share it with the word before it.
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.8)
    }

    private var ring: some View {
        let c = theme.colors
        return RopeRing(progress: Double(count.done), total: count.total, every: model.settings.ropeMarkers, tradition: tradition, dark: c.isDark)
            .overlay {
                // The count stands in the middle of the ring, which hangs above the middle of the picture.
                GeometryReader { g in
                    VStack(spacing: 0) {
                        Text("\(count.done)").font(AgapeFont.cinzel.font(size: theme.type.displayLarge.size, weight: 500))
                            .foregroundStyle(c.isDark ? Gold.pale : c.accentText)
                            .contentTransition(.numericText())
                        Text(theme.t("rope_of", count.total)).textRole(theme.type.labelLarge).foregroundStyle(c.inkMuted)
                        if count.rounds > 0 {
                            Text(theme.t("rope_rounds", count.rounds)).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                        }
                    }
                    .frame(width: g.size.width * 0.56)
                    .position(x: g.size.width / 2, y: g.size.width * RopeGeometry.centreY)
                }
            }
            .frame(maxWidth: 344)
            .countsPrayers(counter, description)
    }
}
