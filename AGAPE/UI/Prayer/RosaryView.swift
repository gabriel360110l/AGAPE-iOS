import SwiftUI

/**
 * The Rosary, bead by bead (RosaryScreen.kt). Next goes on one bead at a time; tapping a bead goes to its prayer. The
 * ring stays low and holds the words of where the prayer is, so the prayer below it is read without scrolling. Where
 * the prayer is, and which mysteries are prayed, stays kept for the rest of the day, also when the page is left. The
 * count is the number of steps prayed: the step shown is the next one, and all of them prayed is the end. It opens
 * instead of the plain text of the Catholic prayer book's Rosary.
 */
struct RosaryView: View {
    static let id = "rosary"
    /** Where the mysteries prayed today are kept, next to the count. */
    private static let mysteriesKey = "rosary_set"
    /** The least time on one bead, for a reader who asked to wait on each. */
    private static let beadSeconds: TimeInterval = 10

    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var set = MysterySet.today
    @State private var counter = CounterState(Rosary.steps.count, .stop)
    /** Whole prayers instead of their first lines; it stays as chosen from bead to bead. */
    @State private var expanded = false
    @State private var quiet = false
    /** The whole screen, bars and all: the ring takes its share of that. */
    @State private var screen = CGSize(width: 393, height: 852)

    private var finished: Bool { counter.count.complete }
    private var step: Int { min(counter.count.done, Rosary.steps.count - 1) }
    private var current: RosaryStep { Rosary.steps[step] }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                mysteriesChoice
                beads
                Group {
                    if finished {
                        FinishedCard(setTitle: set.title[theme.language]) { counter.restart() }
                    } else {
                        StepCard(step: current, set: set, openPassage: { p in
                            nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                        }, expanded: $expanded)
                    }
                }
                .id(finished ? -1 : step)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: counter.count)
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 16)
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: CGSize.self) { geo in
            CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
        } action: { screen = $0 }
        .footBar {
            HStack(spacing: 12) {
                Button(theme.t("rosary_previous")) { counter.back() }
                    .quietButton()
                    .disabled(counter.count.done == 0)
                PaceButton(title: theme.t(step == Rosary.steps.count - 1 ? "rosary_amen" : "rosary_next"), counter: counter, enabled: !finished)
            }
        }
        .navigationTitle(theme.t("rosary_title"))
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
            QuietCounter(counter: counter, headline: kicker, detail: finished ? set.title[theme.language] : prayers, text: nil,
                         description: description) { quiet = false }
                .environment(\.agape, theme)
        }
        .onAppear(perform: open)
    }

    private func open() {
        if let kept = DailyCounts.text(Self.mysteriesKey).flatMap(Int.init).flatMap(MysterySet.init(rawValue:)) { set = kept }
        let total = Rosary.steps.count
        let asked = LaunchArguments.rosaryStep.map { PrayerCount(total).jump($0) }
        counter.open(model.settings, kept: asked ?? DailyCounts.load(Self.id).flatMap { $0.total == total ? $0 : nil },
                     seconds: Self.beadSeconds,
                     // A pulse at every large bead, an Our Father or a new decade, and at the end.
                     marker: { $0.complete || Rosary.kind(Rosary.steps[$0.done].bead) == .large },
                     save: { DailyCounts.save(Self.id, $0) },
                     onComplete: { [model, theme] in
                         model.progress.markHourPrayed(ref: "hour:\(Self.id)", title: theme.t("rosary_title"))
                     })
    }

    /** The four sets of mysteries, with the one that is usual today marked. */
    private var mysteriesChoice: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(MysterySet.allCases, id: \.self) { s in
                        let name = theme.t(s.shortKey) + (s == .today ? " · " + theme.t("rosary_today") : "")
                        ChoicePill(text: name, selected: s == set) {
                            withAnimation(.snappy) { set = s }
                            DailyCounts.saveText(Self.mysteriesKey, "\(s.rawValue)")
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4)
        }
        .scrollClipDisabled()
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    /** The ring gets two fifths of the screen at most, so the prayer below it is read without scrolling. */
    private var beads: some View {
        let layout = RosaryLayout.fitting(width: min(screen.width, 640) - 24, height: max(screen.height * 0.40, 200))
        return RosaryBeads(layout: layout, step: step, finished: finished) { bead in
            let to = Rosary.firstStep(on: bead)
            if to != step || finished { counter.jump(to: to) }
        } centre: {
            RingCentre(kicker: kicker, mystery: current.decade.map { Rosary.mysteries(set)[$0].title } ?? set.title,
                       prayer: finished ? "" : prayers)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: counter.count)
        .countsPrayers(counter, description)
        .padding(.horizontal, 12).padding(.vertical, 6)
    }

    /** Where the prayer is: the opening, a mystery and its Hail Mary, the closing, or the end. */
    private var kicker: String { finished ? theme.t("rosary_done_title") : current.kicker(theme) }

    /** The prayers of this bead by name. */
    private var prayers: String {
        Rosary.shown(current, fatima: model.settings.rosaryFatima).map { $0.title[theme.language] }.joined(separator: " · ")
    }

    private var description: String {
        theme.t("counter_a11y", theme.t("rosary_title") + ", " + kicker, step + 1, Rosary.steps.count)
    }
}

private extension RosaryStep {
    private static let ordinals = ["rosary_first", "rosary_second", "rosary_third", "rosary_fourth", "rosary_fifth"]

    /** What a step is: the opening, a mystery, the n-th Hail Mary of its decade, or the closing. */
    func kicker(_ theme: AgapeTheme) -> String {
        if let decade, count > 0 { return theme.t("rosary_decade_count", theme.t(Self.ordinals[decade]), count) }
        if let decade { return theme.t("rosary_mystery_n", theme.t(Self.ordinals[decade])) }
        return theme.t(bead == Rosary.medal ? "rosary_closing" : "rosary_opening")
    }
}

/** Inside the ring: where the prayer is, the mystery, and the prayers of this bead. */
private struct RingCentre: View {
    @Environment(\.agape) private var theme
    let kicker: String
    let mystery: L10n
    let prayer: String

    var body: some View {
        let c = theme.colors
        VStack(spacing: 4) {
            Text(kicker.uppercased()).textRole(theme.type.labelSmall).foregroundStyle(c.accentText)
                .lineLimit(1).contentTransition(.numericText())
            Text(mystery[theme.language]).textRole(theme.type.titleSmall).foregroundStyle(c.ink).lineLimit(2)
            if !prayer.isEmpty {
                Text(prayer).textRole(theme.type.labelMedium).foregroundStyle(c.primary).lineLimit(1)
            }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.75)
    }
}

/**
 * The card under the ring: the intention of the bead, its prayers (their first lines, the whole prayer on request) and,
 * in a decade, the meditation: the fruit of the mystery and its scripture.
 */
private struct StepCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let step: RosaryStep
    let set: MysterySet
    let openPassage: (Passage) -> Void
    @Binding var expanded: Bool
    /** The first lines leave a part of a prayer out, so there is more to show. */
    @State private var cut = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        AgapeCard {
            if let intention = step.intention {
                Text(intention[lang]).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.bottom, 8)
            }
            ForEach(Array(Rosary.shown(step, fatima: model.settings.rosaryFatima).enumerated()), id: \.offset) { i, p in
                Text(p.title[lang]).textRole(theme.type.titleSmall).foregroundStyle(c.primary).padding(.top, i == 0 ? 0 : 14)
                PrayerText(text: p.text[lang], whole: expanded) { cut = true }.padding(.top, 4)
            }
            if expanded || cut {
                Button(theme.t(expanded ? "rosary_text_less" : "rosary_text_more")) {
                    withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
                }
                .quietButton().padding(.top, 8)
            }
            if let d = step.decade { meditation(d) }
        }
    }

    @ViewBuilder
    private func meditation(_ decade: Int) -> some View {
        let c = theme.colors
        let lang = theme.language
        let mystery = Rosary.mysteries(set)[decade]
        Hairline().padding(.vertical, 10)
        Kicker(theme.t("rosary_meditation"))
        Text(theme.t("rosary_fruit", mystery.fruit[lang])).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).padding(.top, 4)
        if let p = mystery.passage.flatMap(Passage.parse) {
            Button(theme.t("rosary_read", model.content.passageLabel(p, lang))) { openPassage(p) }
                .quietButton().padding(.top, 6)
        }
        if set == .glorious && decade == 3 {
            Text(theme.t("rosary_assumption_note")).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).padding(.top, 6)
        }
    }
}

/** A prayer, `whole` or its first three lines. */
private struct PrayerText: View {
    @Environment(\.agape) private var theme
    let text: String
    let whole: Bool
    /** Called when those three lines leave a part of it out. */
    let onCut: () -> Void

    var body: some View {
        let all = Text(text).textRole(theme.type.scripture).foregroundStyle(theme.colors.ink)
        all
            .lineLimit(whole ? nil : 3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // Does all of it fit in the room of what is shown?
                ViewThatFits(in: .vertical) {
                    all.hidden()
                    Color.clear.onAppear(perform: onCut)
                }
            }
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
                Button(theme.t("rosary_again"), action: onAgain).quietButton().padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }
}

/**
 * Where each bead sits in a box `width` wide: the loop as an oval of half-width `rx`, wider than high, so it leaves room
 * inside for the words and stays low; the medal at its foot, and the pendant with the crucifix hanging below. Every
 * size follows `rx`, so a smaller ring is the same rosary, only smaller (BeadLayout in RosaryScreen.kt).
 */
struct RosaryLayout {
    let rx: CGFloat
    let ry: CGFloat
    let small: CGFloat
    let large: CGFloat
    /** The middle of the loop. */
    let centre: CGPoint
    let beads: [CGPoint]
    let height: CGFloat

    init(width: CGFloat, rx: CGFloat) {
        let ry = rx * 0.66
        let small = rx * 0.030, large = rx * 0.048
        let centre = CGPoint(x: width / 2, y: ry + large * 1.6)
        var beads = Array(repeating: CGPoint.zero, count: Rosary.beadCount)

        // The loop: the medal at the foot, then the five decades going round clockwise on the screen, to the left.
        // They are spaced evenly along the oval, by length and not by angle, so the beads at the sides do not crowd.
        let oval = Oval(centre: centre, rx: rx, ry: ry)
        let loop = Array(Rosary.loopStart..<Rosary.beadCount)
        func weight(_ b: Int) -> CGFloat { Rosary.kind(b) == .large ? 1.8 : 1 }
        let medalWeight: CGFloat = 2.8
        let total = loop.reduce(medalWeight) { $0 + weight($1) }
        beads[Rosary.medal] = oval.point(0)
        var passed = medalWeight / 2
        for b in loop {
            passed += weight(b) / 2
            beads[b] = oval.point(passed / total)
            passed += weight(b) / 2
        }

        // The pendant hangs from the medal: Our Father bead 5, Hail Marys 4–2, Our Father bead 1, crucifix.
        var y = centre.y + ry + large * 2.2
        for b in [5, 4, 3, 2, 1] {
            let r = Rosary.kind(b) == .large ? large : small
            y += r
            beads[b] = CGPoint(x: centre.x, y: y)
            y += r + small * 1.1
        }
        y += large * 2.4
        beads[Rosary.crucifix] = CGPoint(x: centre.x, y: y)

        self.rx = rx
        self.ry = ry
        self.small = small
        self.large = large
        self.centre = centre
        self.beads = beads
        height = y + large * 3.6
    }

    /** The largest ring that fits; its height grows in step with `rx`. */
    static func fitting(width: CGFloat, height: CGFloat) -> RosaryLayout {
        let wide = RosaryLayout(width: width, rx: width * 0.45)
        return wide.height <= height ? wide : RosaryLayout(width: width, rx: wide.rx * height / wide.height)
    }

    func radius(_ b: Int) -> CGFloat {
        switch Rosary.kind(b) {
        case .small: small
        case .large: large
        case .medal: large * 1.2
        case .crucifix: large * 2
        }
    }

    /** The bead under `point`: the nearest within `touch` of its edge, or nil when none is that close. */
    func bead(at point: CGPoint, touch: CGFloat) -> Int? {
        let gaps = beads.enumerated().map { b, p in (bead: b, gap: hypot(p.x - point.x, p.y - point.y) - radius(b)) }
        guard let nearest = gaps.min(by: { $0.gap < $1.gap }), nearest.gap <= touch else { return nil }
        return nearest.bead
    }

    /** An oval measured by length, from its foot, clockwise on the screen. */
    private struct Oval {
        private let points: [CGPoint]
        private let lengths: [CGFloat]

        init(centre: CGPoint, rx: CGFloat, ry: CGFloat) {
            let samples = 720
            let points = (0...samples).map { i -> CGPoint in
                let a = CGFloat.pi / 2 + CGFloat(i) / CGFloat(samples) * 2 * .pi
                return CGPoint(x: centre.x + cos(a) * rx, y: centre.y + sin(a) * ry)
            }
            var lengths: [CGFloat] = [0]
            for (a, b) in zip(points, points.dropFirst()) {
                lengths.append((lengths.last ?? 0) + hypot(b.x - a.x, b.y - a.y))
            }
            self.points = points
            self.lengths = lengths
        }

        /** The point at `share` of the way round. */
        func point(_ share: CGFloat) -> CGPoint {
            let last = points.count - 1
            let target = share * lengths[last]
            let i = min(max(lengths.firstIndex { $0 >= target } ?? last, 1), last)
            let t = (target - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 0.001)
            let a = points[i - 1], b = points[i]
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
    }
}

/**
 * Candlelight behind the bead being prayed: it breathes, and glides on to the next bead. Only its brightness goes up and
 * down without end; if its place shared that animation, the light would swing to and fro between two beads.
 */
private struct Candlelight: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let radius: CGFloat

    var body: some View {
        let light = Circle()
            .fill(RadialGradient(stops: [
                .init(color: Gold.pale.opacity(0.58), location: 0),
                .init(color: Gold.gold.opacity(0.25), location: 0.45),
                .init(color: Gold.gold.opacity(0), location: 1),
            ], center: .center, startRadius: 0, endRadius: radius))
            .frame(width: radius * 2, height: radius * 2)
        if reduceMotion {
            light
        } else {
            light.phaseAnimator([1, 0.55]) { view, glow in view.opacity(glow) } animation: { _ in .easeInOut(duration: 1.1) }
        }
    }
}

/**
 * The beads: walnut or olive wood that turns to antique gold as it is prayed, on a chain that gleams with it, and the
 * words inside the ring.
 */
private struct RosaryBeads<Centre: View>: View {
    @Environment(\.agape) private var theme
    let layout: RosaryLayout
    let step: Int
    let finished: Bool
    let onTapBead: (Int) -> Void
    @ViewBuilder let centre: Centre

    var body: some View {
        let dark = theme.colors.isDark
        let currentBead = Rosary.steps[step].bead
        let prayed = prayedBeads(currentBead)
        let current = finished ? nil : currentBead
        ZStack(alignment: .topLeading) {
            RadialGradient(stops: [
                .init(color: Gold.gold.opacity(dark ? 0.14 : 0.09), location: 0),
                .init(color: Gold.deep.opacity(dark ? 0.05 : 0.03), location: 0.6),
                .init(color: Gold.deep.opacity(0), location: 1),
            ], center: .center, startRadius: 0, endRadius: layout.rx * 1.18)
                .frame(width: layout.rx * 2.36, height: layout.rx * 2.36)
                .position(layout.centre)
            if let current { Candlelight(radius: layout.radius(current) * 4.2).position(layout.beads[current]) }
            Canvas { ctx, _ in
                Self.chain(ctx, layout, prayed: prayed, current: current, dark: dark)
                for b in 0..<Rosary.beadCount {
                    let center = layout.beads[b]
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
            // The words, clear of the beads.
            centre
                .frame(width: layout.rx * 1.45, height: layout.ry * 1.45)
                .position(layout.centre)
        }
        .frame(height: layout.height)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in
            if let b = layout.bead(at: p, touch: 16) { onTapBead(b) }
        }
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
    private static func chain(_ ctx: GraphicsContext, _ layout: RosaryLayout, prayed: Set<Int>, current: Int?, dark: Bool) {
        let loop = [Rosary.medal] + Array(Rosary.loopStart..<Rosary.beadCount) + [Rosary.medal]
        let pendant = [Rosary.medal, 5, 4, 3, 2, 1, Rosary.crucifix]
        var plain = Path(), lit = Path()
        for order in [loop, pendant] {
            for (a, b) in zip(order, order.dropFirst()) {
                let (from, to) = (layout.beads[a], layout.beads[b])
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
