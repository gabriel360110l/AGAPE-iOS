import SwiftUI
import UIKit

/**
 * The Rosary, bead by bead. Tap the glowing bead (or Next) to pray on; tap any other bead to go there. The card below
 * shows the mystery and the prayer of the bead, so the beads can be followed without knowing the prayers
 * (RosaryScreen.kt). It opens instead of the plain text of the Catholic prayer book's Rosary.
 */
struct RosaryView: View {
    static let id = "rosary"

    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var set = MysterySet.today
    @State private var step = min(LaunchArguments.rosaryStep ?? 0, Rosary.steps.count - 1)
    @State private var finished = false
    /** Whole prayer texts instead of three lines; kept while stepping on, like on Android. */
    @State private var expanded = false
    @State private var quiet = false
    /** The wait on each bead when the reader asked for it in My day of prayer (10 seconds, RosaryScreen.kt). */
    @State private var pace = PaceGate(minSeconds: 0)
    @State private var praying = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let steps = Rosary.steps
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    GlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(MysterySet.allCases, id: \.self) { s in
                                ChoicePill(text: theme.t(s.shortKey), selected: s == set) { withAnimation(.snappy) { set = s } }
                            }
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4)
                }
                Text(set.title[lang] + (set == MysterySet.today ? " · " + theme.t("rosary_today") : ""))
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .padding(.horizontal, 20).padding(.vertical, 6)

                RosaryBeads(step: step, finished: finished) { bead in
                    if bead == steps[step].bead { next() } else { finished = false; go(Rosary.firstStep(on: bead)) }
                }
                .padding(.horizontal, 24)

                Group {
                    if finished {
                        FinishedCard(setTitle: set.title[lang]) { withAnimation(.snappy) { finished = false; step = 0 } }
                    } else {
                        StepCard(step: steps[step], set: set, openPassage: { p in
                            nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                        }, expanded: $expanded)
                    }
                }
                .id(finished ? -1 : step)
                .transition(.opacity)
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            .padding(.bottom, 12)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button(theme.t("rosary_previous")) { finished = false; go(step - 1) }
                    .buttonStyle(.borderless).tint(c.inkMuted)
                    .disabled(step == 0 && !finished)
                PrimaryButton(title: theme.t(praying ? "pace_praying" : step == steps.count - 1 ? "rosary_amen" : "rosary_next"), enabled: !finished, action: next)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.bar)
        }
        .navigationTitle(theme.t("rosary_title"))
        .onAppear {
            pace = PaceGate(minSeconds: model.settings.paceWait ? 10 : 0)
            pace.restart()
        }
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
            let current = steps[step]
            let kicker = StepCard.kicker(current, theme)
            QuietCounter(
                headline: finished ? theme.t("rosary_done_title") : kicker,
                detail: finished ? set.title[lang] : Rosary.shown(current, fatima: model.settings.rosaryFatima).map { $0.title[lang] }.joined(separator: " · "),
                text: nil,
                description: "\(theme.t("rosary_title")), \(kicker), \(step + 1) / \(steps.count)",
                onTap: { next(quietMode: true) },
                onBack: { finished = false; go(step - 1) },
                onExit: { quiet = false }
            )
            .environment(\.agape, theme)
        }
    }

    private func go(_ to: Int, quietMode: Bool = false) {
        guard Rosary.steps.indices.contains(to) else { return }
        withAnimation(.easeInOut(duration: 0.22)) { step = to }
        // A marker on every large bead: an Our Father, a new decade.
        let marker = Rosary.kind(Rosary.steps[to].bead) == .large
        CounterHaptics.buzz(buzzFor(marker: marker, vibration: model.settings.prayerVibration, quiet: quietMode,
                                    quietMarkers: model.settings.quietMarkers))
    }

    private func next() { next(quietMode: false) }

    /** A tap before the wait on the bead is over: a soft nudge, and Next says the prayer is still being prayed. */
    private func holdOn() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.4)
        withAnimation(.snappy) { praying = true }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(.snappy) { praying = false }
        }
    }

    private func next(quietMode: Bool) {
        guard pace.open() else { holdOn(); return }
        pace.restart()
        if step < Rosary.steps.count - 1 {
            go(step + 1, quietMode: quietMode)
        } else if !finished {
            withAnimation(.easeInOut(duration: 0.22)) { finished = true }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            model.progress.markHourPrayed(ref: "hour:\(Self.id)", title: theme.language == .dutch ? "Rozenkrans" : "Rosary")
        }
    }
}

/** The mystery and the prayers of one step, with the passage to read when a decade opens. */
private struct StepCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let step: RosaryStep
    let set: MysterySet
    let openPassage: (Passage) -> Void
    @Binding var expanded: Bool

    private static let ordinals = ["rosary_first", "rosary_second", "rosary_third", "rosary_fourth", "rosary_fifth"]

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        AgapeCard {
            HStack {
                Kicker(kicker)
                Spacer()
                // Five dots: the decades, filled as they are prayed.
                HStack(spacing: 5) {
                    ForEach(0..<5, id: \.self) { d in
                        let on = (step.decade.map { d <= $0 } ?? false) || step.bead == Rosary.medal
                        Circle().fill(on ? c.accent : c.line).frame(width: 7, height: 7)
                    }
                }
            }
            if let d = step.decade {
                Text(Rosary.mysteries(set)[d].title[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 8)
            }
            if let intention = step.intention {
                Text(intention[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.top, 6)
            }
            // Compact: each prayer in three lines, the whole text one tap away (RosaryScreen.kt, phase 3).
            ForEach(Array(Rosary.shown(step, fatima: model.settings.rosaryFatima).enumerated()), id: \.offset) { _, p in
                Text(p.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.primary).padding(.top, 14)
                Text(p.text[lang]).textRole(theme.type.scripture).foregroundStyle(c.ink)
                    .lineLimit(expanded ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            }
            Button(theme.t(expanded ? "rosary_text_less" : "rosary_text_more")) {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            }
            .buttonStyle(.borderless).tint(c.primary).padding(.top, 6)
            // In a decade, the meditation: the fruit of the mystery and its scripture.
            if let d = step.decade {
                let mystery = Rosary.mysteries(set)[d]
                Hairline().padding(.vertical, 10)
                Kicker(theme.t("rosary_meditation"))
                Text(theme.t("rosary_fruit", mystery.fruit[lang])).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).padding(.top, 4)
                if let p = mystery.passage.flatMap(Passage.parse) {
                    Button(theme.t("rosary_read", model.content.passageLabel(p, lang))) { openPassage(p) }
                        .buttonStyle(.borderless).tint(c.primary).padding(.top, 6)
                }
                if set == .glorious && d == 3 {
                    Text(theme.t("rosary_assumption_note")).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).padding(.top, 6)
                }
            }
        }
    }

    private var kicker: String { Self.kicker(step, theme) }

    /** Where a step is in the Rosary: the opening, a mystery and its Hail Mary, or the closing. */
    static func kicker(_ step: RosaryStep, _ theme: AgapeTheme) -> String {
        if let d = step.decade, step.count > 0 { return theme.t("rosary_decade_count", theme.t(ordinals[d]), step.count) }
        if let d = step.decade { return theme.t("rosary_mystery_n", theme.t(ordinals[d])) }
        return theme.t(step.bead == Rosary.medal ? "rosary_closing" : "rosary_opening")
    }
}

private struct FinishedCard: View {
    @Environment(\.agape) private var theme
    let setTitle: String
    let onAgain: () -> Void

    var body: some View {
        let c = theme.colors
        AgapeCard {
            VStack(spacing: 6) {
                Ornament()
                Text(theme.t("rosary_done_title")).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 4)
                Text(theme.t("rosary_done_body", setTitle)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                Button(theme.t("rosary_again"), action: onAgain).buttonStyle(.borderless).tint(c.primary).padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }
}

/** Where each bead sits in a box of width `w`: the loop above, the pendant and crucifix below. */
private struct BeadLayout {
    let small: CGFloat
    let large: CGFloat
    let loopCentre: CGPoint
    let loopRadius: CGFloat
    var centers: [CGPoint]
    let height: CGFloat

    init(width w: CGFloat) {
        small = w * 0.017
        large = w * 0.028
        let cx = w / 2
        let radius = w * 0.40
        let cy = radius + large * 2
        loopCentre = CGPoint(x: cx, y: cy)
        loopRadius = radius
        var centers = Array(repeating: CGPoint.zero, count: Rosary.beadCount)
        // The loop: the medal at the bottom, then the five decades going round.
        let loop = Array(Rosary.loopStart..<Rosary.beadCount)
        func weight(_ b: Int) -> CGFloat { Rosary.kind(b) == .large ? 1.7 : 1 }
        let medalWeight: CGFloat = 2.6
        let total = loop.reduce(medalWeight) { $0 + weight($1) }
        var acc = medalWeight / 2
        let start = CGFloat.pi / 2
        centers[Rosary.medal] = CGPoint(x: cx, y: cy + radius)
        for b in loop {
            acc += weight(b) / 2
            let a = start + acc / total * 2 * .pi
            centers[b] = CGPoint(x: cx + cos(a) * radius, y: cy + sin(a) * radius)
            acc += weight(b) / 2
        }
        // The pendant hangs from the medal: Our Father bead 5, Hail Marys 4–2, Our Father bead 1, crucifix.
        var y = cy + radius + large * 2.6
        for b in [5, 4, 3, 2, 1] {
            let r = Rosary.kind(b) == .large ? large : small
            y += r
            centers[b] = CGPoint(x: cx, y: y)
            y += r + small * 1.6
        }
        y += w * 0.07
        centers[Rosary.crucifix] = CGPoint(x: cx, y: y)
        height = y + w * 0.11
        self.centers = centers
    }

    func radius(_ b: Int) -> CGFloat {
        switch Rosary.kind(b) {
        case .small: small
        case .large: large
        case .medal: large * 1.2
        case .crucifix: large * 2
        }
    }

    func nearest(_ p: CGPoint, slop: CGFloat) -> Int? {
        let d = { (b: Int) in hypot(centers[b].x - p.x, centers[b].y - p.y) }
        guard let b = centers.indices.min(by: { d($0) < d($1) }), d(b) <= radius(b) + slop else { return nil }
        return b
    }
}

/** The beads: walnut or olive wood that turns to antique gold as it is prayed, on a chain that gleams with it. */
private struct RosaryBeads: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let step: Int
    let finished: Bool
    let onTapBead: (Int) -> Void

    @State private var width: CGFloat = 340
    @State private var pulse = false

    var body: some View {
        let dark = theme.colors.isDark
        let layout = BeadLayout(width: width)
        let currentBead = Rosary.steps[step].bead
        let prayed = prayedBeads(currentBead)
        let current = finished ? nil : currentBead
        ZStack(alignment: .topLeading) {
            RadialGradient(stops: [
                .init(color: Gold.gold.opacity(dark ? 0.14 : 0.09), location: 0),
                .init(color: Gold.deep.opacity(dark ? 0.05 : 0.03), location: 0.6),
                .init(color: Gold.deep.opacity(0), location: 1),
            ], center: .center, startRadius: 0, endRadius: layout.loopRadius * 1.18)
                .frame(width: layout.loopRadius * 2.36, height: layout.loopRadius * 2.36)
                .position(layout.loopCentre)
            if let current { halo(layout, current) }
            Canvas { ctx, _ in
                Self.chain(ctx, layout, prayed: prayed, current: current, dark: dark)
                for b in 0..<Rosary.beadCount {
                    let center = layout.centers[b]
                    let r = layout.radius(b)
                    let isCurrent = b == current
                    let lit = isCurrent || prayed.contains(b)
                    switch Rosary.kind(b) {
                    case .crucifix: Self.crucifix(ctx, center, r, lit: lit, dark: dark)
                    case .medal: Self.medal(ctx, center, r, lit: lit, dark: dark)
                    case .large: Self.bead(ctx, center, isCurrent ? r * 1.32 : r, done: lit, current: isCurrent, pater: true, dark: dark)
                    case .small: Self.bead(ctx, center, isCurrent ? r * 1.32 : r, done: lit, current: isCurrent, pater: false, dark: dark)
                    }
                }
            }
        }
        .frame(height: layout.height)
        .frame(maxWidth: .infinity)
        .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { _, w in width = w } })
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in
            if let b = layout.nearest(p, slop: 14) { onTapBead(b) }
        }
        .onAppear { pulse = true }
        .accessibilityElement()
        .accessibilityLabel(theme.t("rosary_beads_description"))
    }

    /** Candlelight behind the bead being prayed: it breathes, and glides on to the next bead. */
    private func halo(_ layout: BeadLayout, _ bead: Int) -> some View {
        let r = layout.radius(bead) * 4.2
        return Circle()
            .fill(RadialGradient(stops: [
                .init(color: Gold.pale.opacity(0.58), location: 0),
                .init(color: Gold.gold.opacity(0.25), location: 0.45),
                .init(color: Gold.gold.opacity(0), location: 1),
            ], center: .center, startRadius: 0, endRadius: r))
            .frame(width: r * 2, height: r * 2)
            .opacity(pulse || reduceMotion ? 1 : 0.55)
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
            .position(layout.centers[bead])
    }

    /** Beads already prayed: every bead of an earlier step, but not the current one until the Rosary is done. */
    private func prayedBeads(_ currentBead: Int) -> Set<Int> {
        var beads = Set(Rosary.steps.prefix(finished ? Rosary.steps.count : step).map(\.bead))
        if !finished { beads.remove(currentBead) }
        return beads
    }

    // MARK: Drawing

    private static func oval(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    /** The chain round the loop and down the pendant; the prayed part gleams. */
    private static func chain(_ ctx: GraphicsContext, _ layout: BeadLayout, prayed: Set<Int>, current: Int?, dark: Bool) {
        let loop = [Rosary.medal] + Array(Rosary.loopStart..<Rosary.beadCount) + [Rosary.medal]
        let pendant = [Rosary.medal, 5, 4, 3, 2, 1, Rosary.crucifix]
        var plain = Path(), lit = Path()
        for order in [loop, pendant] {
            for (a, b) in zip(order, order.dropFirst()) {
                let (from, to) = (layout.centers[a], layout.centers[b])
                let on = prayed.contains(a) && (prayed.contains(b) || b == current)
                if on { lit.move(to: from); lit.addLine(to: to) } else { plain.move(to: from); plain.addLine(to: to) }
            }
        }
        ctx.stroke(plain, with: .color(Color(argb: dark ? 0xFF5A482F : 0xFF9C8460).opacity(0.55)), lineWidth: 2)
        ctx.stroke(plain, with: .color(Gold.pale.opacity(0.18)), lineWidth: 0.96)
        ctx.stroke(lit, with: .color(Gold.deep.opacity(0.65)), lineWidth: 2)
        ctx.stroke(lit, with: .color(Gold.gold.opacity(0.85)), lineWidth: 0.96)
    }

    private static func bead(_ ctx: GraphicsContext, _ center: CGPoint, _ r: CGFloat, done: Bool, current: Bool, pater: Bool, dark: Bool) {
        ctx.fill(oval(CGPoint(x: center.x, y: center.y + r * 0.22), r * 1.04), with: .color(.black.opacity(dark ? 0.42 : 0.16)))
        let light = CGPoint(x: center.x - r * 0.32, y: center.y - r * 0.34)
        ctx.fill(oval(center, r), with: .radialGradient(material(done: done, current: current, pater: pater, dark: dark),
                                                        center: light, startRadius: 0, endRadius: r * 1.75))
        // A carved ring on the Our Fathers, so a new decade stands out.
        if pater { ctx.stroke(oval(center, r * 0.72), with: .color(Gold.pale.opacity(done ? 0.72 : 0.42)), lineWidth: 0.75) }
        if current {
            ctx.stroke(oval(center, r + 1.8), with: .color(Gold.pale.opacity(0.90)), lineWidth: 1.2)
        } else {
            ctx.stroke(oval(center, r), with: .color(.black.opacity(0.28)), lineWidth: 0.4)
        }
    }

    /** Lit gold for the bead being prayed, antique gold once prayed, dull gold for an Our Father, wood for the rest. */
    private static func material(done: Bool, current: Bool, pater: Bool, dark: Bool) -> Gradient {
        func stops(_ list: [(Color, CGFloat)]) -> Gradient { Gradient(stops: list.map { .init(color: $0.0, location: $0.1) }) }
        if current { return stops([(.white, 0), (Gold.lit, 0.35), (Gold.gold, 0.78), (Gold.deep, 1)]) }
        let shade = Color(argb: 0xFF4F3814)
        if done { return stops([(Gold.pale, 0), (Gold.gold, 0.42), (Gold.deep, 0.88), (shade, 1)]) }
        if pater { return stops([(Gold.pale, 0), (Color(argb: 0xFFB8924C), 0.42), (Color(argb: 0xFF7D5D28), 0.88), (shade, 1)]) }
        // Walnut in the dark, olive wood in the light.
        return dark
            ? stops([(Color(argb: 0xFF6A5446), 0), (Color(argb: 0xFF3E2F26), 0.52), (Color(argb: 0xFF1A130F), 1)])
            : stops([(Color(argb: 0xFF9C846E), 0), (Color(argb: 0xFF6E5845), 0.52), (Color(argb: 0xFF3F3124), 1)])
    }

    /** The medal: blue enamel in a frame of antique gold, with a small cross. */
    private static func medal(_ ctx: GraphicsContext, _ center: CGPoint, _ r: CGFloat, lit: Bool, dark: Bool) {
        let rect = CGRect(x: center.x - r, y: center.y - r * 1.25, width: r * 2, height: r * 2.5)
        let rim = lit ? Gold.pale : Color(argb: 0xFFCBB17D)
        let rimDark = lit ? Gold.deep : Color(argb: 0xFF6E5630)
        ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: r * 0.2)), with: .color(.black.opacity(dark ? 0.46 : 0.18)))
        ctx.fill(Path(ellipseIn: rect), with: .linearGradient(Gradient(colors: [rim, Gold.gold, rimDark]),
                                                              startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
        let enamel = Path(ellipseIn: rect.insetBy(dx: r * 0.26, dy: r * 0.26))
        ctx.fill(enamel, with: .color(Color(argb: dark ? 0xFF141D2F : 0xFF22304C)))
        ctx.stroke(enamel, with: .color(rim.opacity(0.65)), lineWidth: 0.8)
        let arm = r * 0.56, w = r * 0.17
        ctx.fill(Path(CGRect(x: center.x - w / 2, y: center.y - arm, width: w, height: arm * 2)), with: .color(rim))
        ctx.fill(Path(CGRect(x: center.x - arm * 0.72, y: center.y - arm * 0.32 - w / 2, width: arm * 1.44, height: w)), with: .color(rim))
    }

    /** A Latin cross with rounded ends and a ring round the crossing, hanging from its bail. */
    private static func crucifix(_ ctx: GraphicsContext, _ center: CGPoint, _ r: CGFloat, lit: Bool, dark: Bool) {
        let h = r * 2.7, w = r * 0.32
        let top = center.y - h * 0.38
        let arm = r * 0.96
        let armY = top + h * 0.30
        let high = lit ? Gold.pale : Color(argb: 0xFFD5BE8A)
        let mid = lit ? Gold.gold : Color(argb: 0xFFB39151)
        let low = lit ? Gold.deep : Color(argb: 0xFF6B5228)
        let metal = Gradient(colors: [high, mid, low])

        let bail = w * 0.85
        ctx.stroke(oval(CGPoint(x: center.x, y: top - bail * 0.8), bail), with: .color(mid), lineWidth: w * 0.32)
        let upright = Path(CGRect(x: center.x - w / 2, y: top, width: w, height: h))
        let bar = Path(CGRect(x: center.x - arm, y: armY - w / 2, width: arm * 2, height: w))
        let cross = upright.union(bar)
        ctx.fill(cross.offsetBy(dx: 0, dy: w * 0.35), with: .color(.black.opacity(dark ? 0.45 : 0.18)))
        ctx.fill(cross, with: .linearGradient(metal, startPoint: CGPoint(x: center.x, y: top), endPoint: CGPoint(x: center.x, y: top + h)))
        let tips = [CGPoint(x: center.x, y: top), CGPoint(x: center.x, y: top + h),
                    CGPoint(x: center.x - arm, y: armY), CGPoint(x: center.x + arm, y: armY)]
        for p in tips {
            let light = CGPoint(x: p.x - w * 0.25, y: p.y - w * 0.25)
            ctx.fill(oval(p, w * 0.82), with: .radialGradient(metal, center: light, startRadius: 0, endRadius: w * 1.4))
        }
        let crossing = CGPoint(x: center.x, y: armY)
        ctx.stroke(oval(crossing, w * 1.25), with: .color(high.opacity(0.85)), lineWidth: w * 0.30)
        ctx.fill(oval(crossing, w * 0.36), with: .color(high))
    }
}
