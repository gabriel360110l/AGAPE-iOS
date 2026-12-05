import SwiftUI

/** The fixed colours of the opening, the same in every style and mode (Fixed in Tokens.kt). */
private enum IntroColor {
    static let paleGold = Color(red: 0xF3 / 255, green: 0xD9 / 255, blue: 0x8B / 255)
    static let gold = Color(red: 0xD4 / 255, green: 0xAF / 255, blue: 0x37 / 255)
    static let deepGold = Color(red: 0xA6 / 255, green: 0x7C / 255, blue: 0x2E / 255)
    static let litGold = Color(red: 0xFF / 255, green: 0xE6 / 255, blue: 0xA8 / 255)
}

/** The moment of the day the opening greets: its glow and its words. */
enum DayMoment: Equatable {
    case morning, afternoon, evening

    /** 05:00–11:59 morning, 12:00–17:59 afternoon, the rest evening and night. */
    static func of(hour: Int) -> DayMoment {
        switch hour {
        case 5..<12: .morning
        case 12..<18: .afternoon
        default: .evening
        }
    }

    static var now: DayMoment { of(hour: Calendar.current.component(.hour, from: Date())) }

    /** "Goedemorgen · Vrede zij met u", "Vrede zij met u", "Goedenavond · Licht in de duisternis". */
    var greetingKey: String {
        switch self {
        case .morning: "intro_greeting_morning"
        case .afternoon: "intro_greeting_afternoon"
        case .evening: "intro_greeting_evening"
        }
    }

    /** The glow behind the cross: warm gold in the morning, soft warm light by day, deep evening blue at night. */
    var glow: Color {
        switch self {
        case .morning: Color(red: 0xE0 / 255, green: 0xA8 / 255, blue: 0x3C / 255)
        case .afternoon: Color(red: 0xF0 / 255, green: 0xD2 / 255, blue: 0x9C / 255)
        case .evening: Color(red: 0x24 / 255, green: 0x3A / 255, blue: 0x7A / 255)
        }
    }

    /** The dark ground of the hour that the launch screen's black turns into (DayLight in DailyOpeningScene.kt). */
    var ground: Color {
        switch self {
        case .morning: Color(red: 0x1E / 255, green: 0x13 / 255, blue: 0x06 / 255)
        case .afternoon: Color(red: 0x1B / 255, green: 0x15 / 255, blue: 0x0D / 255)
        case .evening: Color(red: 0x06 / 255, green: 0x0A / 255, blue: 0x1A / 255)
        }
    }

    /** How strongly the glow of the hour shines. */
    var glowAlpha: Double {
        switch self {
        case .morning: 0.50
        case .afternoon: 0.34
        case .evening: 0.55
        }
    }

    /** A second, outer tone of the glow. */
    var haze: Color {
        switch self {
        case .morning: Color(red: 0x5A / 255, green: 0x32 / 255, blue: 0x10 / 255)
        case .afternoon: Color(red: 0x4E / 255, green: 0x3C / 255, blue: 0x22 / 255)
        case .evening: Color(red: 0x0C / 255, green: 0x14 / 255, blue: 0x34 / 255)
        }
    }
}

/**
 * The opening on every launch after the first (about two seconds, DailyOpening.kt): from the AGAPE logo of the launch
 * screen, the glow of the moment of the day comes up, golden rays open out behind the Church's cross as it lights up
 * with a soft halo and floating motes of light, a golden dove glides past in one unhurried arc and the greeting of
 * the moment fades in; then it fades smoothly to Home. The timing is `DailyOpeningTimeline`. Home loads beneath it
 * all the while: it waits for `ready` (Home's data read in the background) at most `maxWaitMs`, and a tap anywhere
 * skips it at once. With Reduce Motion it shows the finished picture, still, and fades.
 */
struct StartupIntro: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tradition: Tradition
    /** Home's data has been read; the intro waits for it, up to `DailyOpeningTimeline.maxWaitMs`. */
    let ready: Bool
    /** Called once the intro has faded away completely; the caller removes it. */
    let onFinished: () -> Void

    @State private var start = Date()
    /** When the fade to Home began, in ms since `start`, and how long it lasts. */
    @State private var leaveAt: Double?
    @State private var leaveMs = DailyOpeningTimeline.leaveMs
    /** `ready` as last seen, readable from the running task (which keeps the view value it started with). */
    @State private var isReady = false
    @State private var finished = false
    @State private var moment = DayMoment.now

    private typealias T = DailyOpeningTimeline

    var body: some View {
        let greeting = L(moment.greetingKey, theme.language)
        TimelineView(.animation(paused: finished)) { context in
            let ms = context.date.timeIntervalSince(start) * 1000
            let f = T.frame(ms, leaveAt: leaveAt, leaveMs: leaveMs, still: reduceMotion)
            scene(f, greeting: greeting)
                .opacity(f.overlayAlpha)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { leave(T.skipMs) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AGAPE · \(greeting)")
        .accessibilityAddTraits(.isButton)
        .task {
            start = Date()
            // Wait until the animation has played and Home is ready, or long enough; Home never waits on us.
            while !Task.isCancelled && leaveAt == nil {
                if T.mayLeave(elapsed, homeReady: isReady, still: reduceMotion) {
                    leave(reduceMotion ? T.stillFadeMs : T.leaveMs)
                    break
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
        .onAppear { isReady = ready }
        .onChange(of: ready) { _, now in isReady = now }
    }

    private var elapsed: Double { Date().timeIntervalSince(start) * 1000 }

    /** Starts the fade to Home (once), and hands over when it has run. */
    private func leave(_ duration: Double) {
        guard leaveAt == nil else { return }
        leaveMs = duration
        leaveAt = elapsed
        Task {
            try? await Task.sleep(for: .milliseconds(Int(duration)))
            guard !finished else { return }
            finished = true
            onFinished()
        }
    }

    // MARK: Drawing

    private func scene(_ f: DailyFrame, greeting: String) -> some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let center = CGPoint(x: w / 2, y: h * 0.44)
            let side = min(w, h) * 0.28
            ZStack {
                Canvas { ctx, size in
                    DailyOpeningArt.draw(ctx, size, f, moment: moment, center: center, side: side)
                }
                launchLogo(f, w: w, h: h)
                cross(f, center: center, side: side)
                dove(f, center: center, side: side)
                greetingText(greeting, f, w: w, h: h)
            }
            .frame(width: w, height: h)
        }
    }

    /** The logo of the launch screen, in the same place, giving way to the cross. */
    private func launchLogo(_ f: DailyFrame, w: CGFloat, h: CGFloat) -> some View {
        Image("AgapeLogo")
            .resizable()
            .interpolation(.high)
            .frame(width: 152, height: 152)
            .opacity(f.splashLogo)
            .position(x: w / 2, y: h / 2)
    }

    /** The cross lights up in gold, growing very slightly into place. */
    private func cross(_ f: DailyFrame, center: CGPoint, side: CGFloat) -> some View {
        let gold = LinearGradient(colors: [IntroColor.litGold, IntroColor.paleGold, IntroColor.gold, IntroColor.deepGold],
                                  startPoint: .top, endPoint: .bottom)
        let size = tradition == .orientalOrthodox ? side * 1.1 : side * 4 / 3
        return CrossShape(tradition: tradition)
            .fill(gold)
            .frame(width: size, height: size)
            .shadow(color: IntroColor.gold.opacity(0.6 * f.cross * f.breathe), radius: 18)
            .scaleEffect(CGFloat(0.94 + 0.06 * f.cross))
            .opacity(f.cross)
            .position(center)
    }

    /** The dove: one arc from low on the left, up past the cross, coming to rest above it. */
    private func dove(_ f: DailyFrame, center c: CGPoint, side: CGFloat) -> some View {
        let boxH = tradition == .orientalOrthodox ? side * 1.1 : side * 4 / 3
        let top = c.y - boxH / 2
        let p0 = CGPoint(x: c.x - side * 1.35, y: c.y + boxH * 0.45)
        let p1 = CGPoint(x: c.x - side * 1.05, y: top - boxH * 0.95)
        let p2 = CGPoint(x: c.x, y: top - boxH * 0.36)
        let t = CGFloat(f.dove)
        let at = Self.bezier(p0, p1, p2, f.dove)
        let tx = (p1.x - p0.x) * 2 * (1 - t) + (p2.x - p1.x) * 2 * t
        let ty = (p1.y - p0.y) * 2 * (1 - t) + (p2.y - p1.y) * 2 * t
        // Heading along the arc, but levelling out as it arrives.
        let heading = Double(atan2(ty, tx)) * (1 - 0.6 * f.dove)
        let gold = LinearGradient(colors: [IntroColor.litGold, IntroColor.paleGold, IntroColor.gold], startPoint: .top, endPoint: .bottom)
        let span = side * 1.15
        return DoveShape()
            .fill(gold)
            .frame(width: span, height: span * 0.8)
            // The wings beat: the silhouette stretches up on the upstroke and flattens on the downstroke.
            .scaleEffect(x: 1, y: CGFloat(0.86 + 0.14 * f.flap), anchor: .center)
            .rotationEffect(.radians(heading))
            .shadow(color: IntroColor.litGold.opacity(0.55 * f.doveAlpha), radius: 10)
            .opacity(f.doveAlpha)
            .position(at)
    }

    private func greetingText(_ greeting: String, _ f: DailyFrame, w: CGFloat, h: CGFloat) -> some View {
        Text(greeting)
            .font(AgapeFont.cinzel.font(size: 17, weight: 400))
            .kerning(17 * 0.1)
            .foregroundStyle(IntroColor.paleGold.opacity(0.92))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .frame(width: w)
            .opacity(f.greeting)
            .position(x: w / 2, y: h * 0.80 + CGFloat(1 - f.greeting) * 10)
    }

    // MARK: Curves

    /** FastOutSlowIn-like ease, clamped to 0…1. */
    static func ease(_ x: Double) -> Double {
        let c = min(max(x, 0), 1)
        return 1 - pow(1 - c, 3)
    }

    static func bezier(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ progress: Double) -> CGPoint {
        let t = CGFloat(progress)
        let u = 1 - t
        let wa: CGFloat = u * u, wc: CGFloat = 2 * u * t, wb: CGFloat = t * t
        return CGPoint(x: wa * a.x + wc * c.x + wb * b.x, y: wa * a.y + wc * c.y + wb * b.y)
    }
}

/** The light behind the cross (DailyOpeningScene.kt): the hour's glow, the golden rays, the halo and the motes. */
private enum DailyOpeningArt {
    /** The fan of rays behind the cross, in degrees from straight up. */
    static let rayAngles: [Double] = [-64, -40, -18, 18, 40, 64]

    private struct Mote {
        let x0, y0, speed, size, phase: Double
    }

    /** Fourteen motes, fixed so every launch looks the same. */
    private static let motes: [Mote] = (0..<14).map { i in
        let d = Double(i)
        let g = (d * 0.618034).truncatingRemainder(dividingBy: 1)
        return Mote(x0: 0.08 + 0.84 * g, y0: (d * 0.37).truncatingRemainder(dividingBy: 1),
                    speed: 0.10 + 0.06 * Double((i * 7) % 5) / 4, size: 0.012 + 0.010 * Double((i * 3) % 4) / 3, phase: d * 1.7)
    }

    static func draw(_ ctx: GraphicsContext, _ size: CGSize, _ f: DailyFrame, moment: DayMoment, center c: CGPoint, side: CGFloat) {
        let full = Path(CGRect(origin: .zero, size: size))
        let reach = max(size.width, size.height)
        // The ground: from the launch screen's black into the colour of the hour.
        ctx.fill(full, with: .color(.black))
        ctx.fill(full, with: .color(moment.ground.opacity(f.dawn)))
        // The glow of the hour, round the cross.
        let glowA = moment.glowAlpha * f.dawn * f.breathe
        ctx.fill(full, with: .radialGradient(
            Gradient(stops: [.init(color: moment.glow.opacity(glowA), location: 0),
                             .init(color: moment.glow.opacity(glowA * 0.35), location: 0.45),
                             .init(color: .clear, location: 1)]),
            center: c, startRadius: 0, endRadius: reach * 0.75))
        // In the evening the cross still gives a little warm light of its own.
        if moment == .evening {
            circleGlow(ctx, c, side * 1.6, IntroColor.gold.opacity(0.16 * f.cross))
        }

        // Golden rays opening out behind the cross: one long beam from above and a soft fan round it.
        if f.ray > 0 {
            let beam = CGPoint(x: c.x, y: c.y - side * 0.45)
            stretchedGlow(ctx, at: beam, radius: size.height * 0.62, squeeze: 0.13, angle: 0,
                          color: IntroColor.litGold.opacity(0.34 * f.ray * f.breathe))
            let fan = side * (1.2 + 1.5 * f.ray)
            for (i, angle) in rayAngles.enumerated() {
                let a = 0.10 * f.ray * (i % 2 == 0 ? 1 : 0.7) * f.breathe
                stretchedGlow(ctx, at: c, radius: fan, squeeze: 0.06, angle: angle, color: IntroColor.litGold.opacity(a))
            }
        }

        // Motes of light floating slowly upwards round the cross, each twinkling at its own pace.
        if f.motes > 0 {
            for m in motes {
                let rise = (m.y0 + f.drift * m.speed).truncatingRemainder(dividingBy: 1)
                let x = c.x + CGFloat(m.x0 - 0.5) * side * 3.2 + CGFloat(sin(f.drift * 0.9 + m.phase)) * side * 0.06
                let y = c.y + side * CGFloat(1.2 - 2.6 * rise)
                // Fading in at the bottom of their climb and out at the top, so none pops in or out.
                let edge = DailyOpeningTimeline.smoothstep(0, 0.15, rise) * (1 - DailyOpeningTimeline.smoothstep(0.8, 1, rise))
                let twinkle = 0.65 + 0.35 * sin(f.drift * m.speed * 9 + m.phase)
                let alpha = 0.55 * f.motes * edge * twinkle
                guard alpha > 0.01 else { continue }
                let r = side * CGFloat(m.size)
                circleGlow(ctx, CGPoint(x: x, y: y), r * 3, IntroColor.litGold.opacity(alpha))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.6, y: y - r * 0.6, width: r * 1.2, height: r * 1.2)),
                         with: .color(IntroColor.paleGold.opacity(alpha)))
            }
        }

        // The halo: a soft glow, then a warm ring that shimmers, slower than breathing.
        circleGlow(ctx, c, side * 1.15, IntroColor.litGold.opacity(0.30 * f.cross * f.breathe))
        if f.halo > 0 {
            let shimmer = 0.8 + 0.2 * sin(f.drift * 2.4)
            let hr = side * 1.04
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - hr, y: c.y - hr, width: hr * 2, height: hr * 2)), with: .radialGradient(
                Gradient(stops: [.init(color: .clear, location: 0.55),
                                 .init(color: IntroColor.litGold.opacity(0.22 * f.halo * shimmer), location: 0.78),
                                 .init(color: .clear, location: 1)]),
                center: c, startRadius: 0, endRadius: hr))
        }
    }

    private static func circleGlow(_ ctx: GraphicsContext, _ at: CGPoint, _ r: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [color, .clear]), center: at, startRadius: 0, endRadius: r))
    }

    /** A narrow radial glow: a circle of light squeezed to a beam, turned `angle` degrees from straight up. */
    private static func stretchedGlow(_ ctx: GraphicsContext, at: CGPoint, radius: CGFloat, squeeze: CGFloat, angle: Double, color: Color) {
        var g = ctx
        g.translateBy(x: at.x, y: at.y)
        g.rotate(by: .degrees(angle))
        g.scaleBy(x: squeeze, y: 1)
        let box = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
        g.fill(Path(ellipseIn: box), with: .radialGradient(
            Gradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.3), location: 0.6), .init(color: .clear, location: 1)]),
            center: .zero, startRadius: 0, endRadius: radius))
    }
}

/** A light dove silhouette facing right with its wings raised, drawn in its frame. */
struct DoveShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height) }
        var path = Path()
        path.move(to: p(0.04, 0.60))
        path.addQuadCurve(to: p(0.32, 0.58), control: p(0.18, 0.54))
        path.addQuadCurve(to: p(0.36, 0.04), control: p(0.20, 0.26))
        path.addQuadCurve(to: p(0.58, 0.50), control: p(0.54, 0.20))
        path.addQuadCurve(to: p(0.80, 0.38), control: p(0.68, 0.40))
        path.addQuadCurve(to: p(0.97, 0.42), control: p(0.92, 0.33))
        path.addQuadCurve(to: p(0.82, 0.49), control: p(0.89, 0.48))
        path.addQuadCurve(to: p(0.50, 0.72), control: p(0.72, 0.70))
        path.addQuadCurve(to: p(0.04, 0.70), control: p(0.24, 0.76))
        path.closeSubpath()
        return path
    }
}
