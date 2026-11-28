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

                rope.padding(.top, 22)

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
        let every = markers
        return ZStack {
            Circle().fill(c.surface)
            Circle().strokeBorder(c.line, lineWidth: 1)
            Canvas { ctx, size in
                let inset: CGFloat = 18
                let cx = size.width / 2, cy = size.height / 2
                let radius = min(size.width, size.height) / 2 - inset - 14
                let centre = CGPoint(x: cx, y: cy)
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)),
                           with: .color(c.line), lineWidth: 2)
                // The knots, starting from the cross at the bottom.
                for i in 1...total {
                    let angle = Double.pi / 2 + Double(i) / Double(total) * 2 * Double.pi
                    let p = CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
                    let bead = PrayerRope.isMarker(i, every: every)
                    let prayed = i <= current
                    let isCurrent = i == current
                    let r: CGFloat = isCurrent ? 7.5 : bead ? 5.8 : total == 100 ? 2.8 : 4.2
                    let color: Color = isCurrent ? c.accent
                        : prayed && bead ? c.accent
                        : prayed ? c.primary
                        : bead ? c.accent.opacity(0.45)
                        : c.inkFaint.opacity(0.35)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                }
                // The woven cross where the rope is tied.
                let crossY = cy + radius + 4
                var cross = Path()
                cross.move(to: CGPoint(x: cx, y: crossY - 8)); cross.addLine(to: CGPoint(x: cx, y: crossY + 12))
                cross.move(to: CGPoint(x: cx - 7, y: crossY)); cross.addLine(to: CGPoint(x: cx + 7, y: crossY))
                ctx.stroke(cross, with: .color(c.accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            .padding(18)
            VStack(spacing: 0) {
                CrossMark(tradition: tradition, size: 26, color: c.accent)
                Text("\(current)").font(AgapeFont.sourceSans.font(size: 36, weight: 600)).foregroundStyle(c.primary)
                    .contentTransition(.numericText()).padding(.top, 4)
                Text(theme.t("rope_of", total)).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                Text(current == 0 ? (dutch ? "Tik om te bidden" : "Tap to pray")
                     : current == total ? (dutch ? "Snoer voltooid · Tik voor nieuwe ronde" : "Rope completed · Tap for new round")
                     : theme.t("rope_next"))
                    .textRole(theme.type.labelSmall).foregroundStyle(c.accentText).multilineTextAlignment(.center).padding(.top, 8)
            }
            .padding(.horizontal, 36)
        }
        .frame(width: 286, height: 286)
        .contentShape(Circle())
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

/** A small ring of knots with a cross below, the Chotki's mark on cards. */
struct ChotkiMark: View {
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        Canvas { ctx, size in
            let r = min(size.width, size.height) * 0.36
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.44)
            for i in 0..<12 {
                let a = Double(i) * (2 * Double.pi / 12) - Double.pi / 2
                let p = CGPoint(x: centre.x + r * cos(a), y: centre.y + r * sin(a))
                let k: CGFloat = i % 4 == 0 ? 3.2 : 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - k, y: p.y - k, width: k * 2, height: k * 2)),
                         with: .color(i % 4 == 0 ? c.accent : c.primary))
            }
            let top = CGPoint(x: centre.x, y: centre.y + r + 2)
            let bottom = CGPoint(x: centre.x, y: size.height * 0.94)
            let crossY = top.y + (bottom.y - top.y) * 0.45
            var p = Path()
            p.move(to: top); p.addLine(to: bottom)
            p.move(to: CGPoint(x: centre.x - 4.5, y: crossY)); p.addLine(to: CGPoint(x: centre.x + 4.5, y: crossY))
            ctx.stroke(p, with: .color(c.accent), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}
