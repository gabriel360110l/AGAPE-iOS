import SwiftUI
import UIKit

/**
 * The prayer rope for the Jesus Prayer: 33, 50 or 100 knots round a circle, a marker knot every 10, 25 or 33 knots
 * (or none) and the cross of the user's Church below (PrayerRopeScreen.kt). Each tap moves one knot on with a light
 * tap of the phone, a firmer one on a marker and at the end; a finished round counts as prayed. The count is kept, so
 * the rope can be put down and picked up again. On the Byzantine chotki the Mother of God is asked to pray for us on
 * each marker; the other traditions keep the Jesus Prayer on every knot.
 */
struct ChotkiView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("rope.count") private var saved = ""
    @AppStorage("rope.markers") private var markers = 10
    @State private var count = PrayerCount(33)
    @State private var confirmRestart = false
    @State private var quiet = false
    /** The wait on each knot when the reader asked for it in My day of prayer (2 seconds, PrayerRopeScreen.kt). */
    @State private var pace = PaceGate(minSeconds: 0)
    @State private var praying = false

    private var tradition: Tradition { model.tradition }
    private var lang: AppLanguage { theme.language }
    private var jesusPrayer: String { PrayerRope.prayer[lang] }
    private var markerPrayer: String? { PrayerRope.markerPrayer(tradition)?[lang] }
    private var totalKnots: Int { count.total }
    private var knot: Int { count.done }
    private func isMarker(_ i: Int) -> Bool { PrayerRope.isMarker(i, every: markers) }

    private var aboutKey: String {
        switch tradition {
        case .easternOrthodox: "rope_chotki_about"
        case .orientalOrthodox: "rope_about_oo"
        case .catholic: "rope_about_ca"
        }
    }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 0) {
                Kicker(theme.t(tradition == .easternOrthodox ? "rope_chotki_sub" : "rope_sub_jesus_prayer"))
                Text(theme.t("rope_chotki"))
                    .textRole(theme.type.headlineMedium).foregroundStyle(c.primary).multilineTextAlignment(.center)
                    .padding(.top, 6)

                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(PrayerRope.sizes, id: \.self) { size in
                            ChoicePill(text: theme.t("rope_knots", size), selected: totalKnots == size) {
                                withAnimation(.snappy) { setCount(PrayerCount(size)) }
                            }
                        }
                    }
                }
                .padding(.top, 12)

                rope.padding(.top, 14)

                if count.rounds > 0 {
                    Text(theme.t("rope_rounds", count.rounds))
                        .textRole(theme.type.labelMedium).foregroundStyle(c.accentText).padding(.top, 10)
                }

                HStack(spacing: 10) {
                    Button {
                        withAnimation(.snappy) { setCount(count.back()) }
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(c.ink)
                            .frame(width: 50, height: 50)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .agapeGlass(.surface, in: Circle(), interactive: true)
                    .accessibilityLabel(theme.t("rosary_previous"))
                    .disabled(knot == 0 && count.rounds == 0)
                    PrimaryButton(title: theme.t(praying ? "pace_praying" : "rope_next"), action: advance)
                }
                .padding(.top, 16)

                Button {
                    withAnimation(.snappy) { model.settings.ropeCounterOnly.toggle() }
                } label: {
                    Text(theme.t(model.settings.ropeCounterOnly ? "rope_show_prayer" : "rope_counter_only"))
                        .textRole(theme.type.labelLarge).foregroundStyle(c.primary).padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)

                if !model.settings.ropeCounterOnly { AgapeCard {
                    VStack(spacing: 0) {
                        Kicker(theme.t("rope_sub_jesus_prayer"))
                        Text(jesusPrayer)
                            .font(theme.type.scripture.family.font(size: theme.type.scripture.size * 1.15, weight: theme.type.scripture.weight))
                            .foregroundStyle(c.ink).padding(.top, 10)
                        if tradition == .easternOrthodox {
                            Text("Κύριε Ἰησοῦ Χριστέ, Υἱὲ τοῦ Θεοῦ, ἐλέησόν με τὸν ἁμαρτωλόν.")
                                .textRole(theme.type.bodySmall).italic().foregroundStyle(c.inkMuted).padding(.top, 8)
                        }
                        if isMarker(knot), let markerPrayer {
                            Ornament(width: 72).padding(.top, 12)
                            Text(markerPrayer).textRole(theme.type.titleSmall).italic().foregroundStyle(c.accentText).padding(.top, 8)
                                .transition(.opacity)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                }
                .padding(.top, 12) }

                AgapeCard {
                    Kicker(theme.t("rope_markers")).padding(.bottom, 8)
                    HStack(spacing: 8) {
                        ForEach(PrayerRope.markerChoices, id: \.self) { every in
                            ChoicePill(text: every == 0 ? theme.t("rope_markers_none") : "\(every)", selected: markers == every) {
                                withAnimation(.snappy) { markers = every }
                            }
                        }
                    }
                    Text(theme.t(aboutKey)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 12)
                }
                .padding(.top, 14)

                if knot > 0 || count.rounds > 0 {
                    Button(theme.t("rope_restart")) { confirmRestart = true }
                        .buttonStyle(.borderless).tint(c.inkMuted).padding(.top, 12)
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 12).padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(theme.t("rope_chotki"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { quiet = true } label: { Image(systemName: "moon") }
                    .accessibilityLabel(theme.t("quiet_mode"))
            }
        }
        .fullScreenCover(isPresented: $quiet) {
            QuietCounter(
                headline: "\(knot)",
                detail: theme.t("rope_of", totalKnots) + (count.rounds > 0 ? " · " + theme.t("rope_rounds", count.rounds) : ""),
                text: model.settings.ropeCounterOnly ? nil : isMarker(knot) ? (markerPrayer ?? jesusPrayer) : jesusPrayer,
                description: lang == .dutch ? "Gebedssnoer, knoop \(knot) van \(totalKnots)" : "Prayer rope, knot \(knot) of \(totalKnots)",
                onTap: { advance(quietMode: true) },
                onBack: { withAnimation(.snappy) { setCount(count.back()) } },
                onExit: { quiet = false }
            )
            .environment(\.agape, theme)
            // The rope screen underneath keeps the screen on when quiet mode closes.
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .alert(theme.t("rope_restart_title"), isPresented: $confirmRestart) {
            Button(theme.t("rope_restart"), role: .destructive) { withAnimation(.snappy) { setCount(PrayerCount(totalKnots)) } }
            Button(lang == .dutch ? "Annuleer" : "Cancel", role: .cancel) {}
        } message: {
            Text(theme.t("rope_restart_text"))
        }
        .onAppear {
            if let restored = PrayerCount.decode(saved) { count = restored }
            pace = PaceGate(minSeconds: model.settings.paceWait ? 2 : 0)
            pace.restart()
            // Keep the screen awake while praying (IOS_PORT.md 5.12).
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    /** A tap before the wait on the knot is over: a soft nudge, and Next says the prayer is still being prayed. */
    private func holdOn() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.4)
        withAnimation(.snappy) { praying = true }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(.snappy) { praying = false }
        }
    }

    private func setCount(_ new: PrayerCount) {
        count = new
        saved = new.encode()
    }

    private var rope: some View {
        let c = theme.colors
        let dutch = lang == .dutch
        let total = totalKnots
        let current = knot
        return RopeRing(progress: Double(current), total: total, every: markers, tradition: tradition, dark: c.isDark)
            .transaction { if reduceMotion { $0.animation = nil } }
            .overlay {
                // The count stands in the middle of the ring, which hangs above the middle of the picture.
                GeometryReader { g in
                    VStack(spacing: 0) {
                        Text("\(current)").font(AgapeFont.cinzel.font(size: theme.type.displayLarge.size, weight: 500))
                            .foregroundStyle(c.isDark ? Gold.pale : c.accentText)
                            .contentTransition(.numericText())
                        Text(theme.t("rope_of", total)).textRole(theme.type.labelLarge).foregroundStyle(c.inkMuted)
                        if current == 0 || current == total {
                            Text(current == 0 ? (dutch ? "Tik om te bidden" : "Tap to pray")
                                 : (dutch ? "Snoer voltooid · Tik voor nieuwe ronde" : "Rope completed · Tap for new round"))
                                .textRole(theme.type.labelSmall).foregroundStyle(c.accentText).padding(.top, 6)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(width: g.size.width * 0.52)
                    .position(x: g.size.width / 2, y: g.size.width * RopeGeometry.centreY)
                }
            }
            .frame(maxWidth: 350)
            .contentShape(Rectangle())
            .onTapGesture(perform: advance)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(dutch ? "Gebedssnoer, knoop \(current) van \(total)" : "Prayer rope, knot \(current) of \(total)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, advance)
    }

    private func advance() { advance(quietMode: false) }

    private func advance(quietMode: Bool) {
        guard pace.open() else { holdOn(); return }
        pace.restart()
        withAnimation(.snappy) { setCount(count.next(.wrap)) }
        let marker = isMarker(knot) || count.complete
        CounterHaptics.buzz(buzzFor(marker: marker, vibration: model.settings.prayerVibration, quiet: quietMode,
                                    quietMarkers: model.settings.quietMarkers))
        if count.complete {
            model.progress.markHourPrayed(ref: "prayer:chotki", title: theme.t("rope_chotki"))
        }
    }
}
