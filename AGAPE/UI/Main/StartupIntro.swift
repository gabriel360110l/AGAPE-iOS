import SwiftUI

/** The fixed colours of the opening, the same in every style and mode (Fixed in Tokens.kt). */
private enum IntroColor {
    static let paleGold = Color(red: 0xF3 / 255, green: 0xD9 / 255, blue: 0x8B / 255)
    static let gold = Color(red: 0xD4 / 255, green: 0xAF / 255, blue: 0x37 / 255)
    static let deepGold = Color(red: 0xA6 / 255, green: 0x7C / 255, blue: 0x2E / 255)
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
 * The short opening on every launch after the first (about one second): from the AGAPE logo of the launch screen, a
 * dark glow that follows the time of day, the Church's cross lighting up in gold with one soft ray of light behind
 * it, a golden dove rising past it in one arc, and the greeting of the moment of the day. A tap skips it. It ends
 * once the animation has played and `ready` (Home's data read in the background) is true; the caller fades it out.
 * With Reduce Motion it shows still and ends at once.
 */
struct StartupIntro: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tradition: Tradition
    /** Home's data has been read; the intro waits for it, up to `longestWait`. */
    let ready: Bool
    let onFinished: () -> Void

    @State private var start = Date()
    @State private var played = false
    /** `ready` as last seen, readable from the running task (which keeps the view value it started with). */
    @State private var isReady = false
    @State private var finished = false
    @State private var moment = DayMoment.now

    /** The animation, in seconds. */
    static let length = 0.85
    /** Never longer than this, even when the data is slow. */
    static let longestWait = 2.5

    var body: some View {
        let greeting = L(moment.greetingKey, theme.language)
        TimelineView(.animation(paused: finished || reduceMotion)) { context in
            let t = reduceMotion ? Self.length : context.date.timeIntervalSince(start)
            scene(t: t, greeting: greeting)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AGAPE · \(greeting)")
        .accessibilityAddTraits(.isButton)
        .task {
            start = Date()
            if !reduceMotion { try? await Task.sleep(for: .seconds(Self.length)) }
            guard !Task.isCancelled else { return }
            played = true
            if isReady { finish() }
            try? await Task.sleep(for: .seconds(Self.longestWait - Self.length))
            guard !Task.isCancelled else { return }
            finish()
        }
        .onAppear { isReady = ready }
        .onChange(of: ready) { _, now in
            isReady = now
            if now && played { finish() }
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinished()
    }

    // MARK: Drawing

    private func scene(t: Double, greeting: String) -> some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let center = CGPoint(x: w / 2, y: h * 0.44)
            ZStack {
                Color.black
                glow(t: t, w: w, h: h)
                ray(t: t, center: center, h: h)
                launchLogo(t: t, w: w, h: h)
                cross(t: t, center: center)
                dove(t: t, w: w, h: h, center: center)
                greetingText(greeting, t: t, w: w, h: h)
            }
            .frame(width: w, height: h)
        }
    }

    /** The glow of the moment of the day, drifting up with the cross as it lights. */
    private func glow(t: Double, w: CGFloat, h: CGFloat) -> some View {
        let p = Self.ease(t / 0.6)
        let grow = CGFloat(0.55 + 0.1 * p)
        let reach = max(w, h) * grow
        let y = CGFloat(0.5 - 0.06 * p)
        let stops: [Gradient.Stop] = [
            .init(color: moment.glow.opacity(0.10 + 0.22 * p), location: 0),
            .init(color: moment.haze.opacity(0.35 * p), location: 0.45),
            .init(color: .clear, location: 1),
        ]
        return RadialGradient(stops: stops, center: UnitPoint(x: 0.5, y: y), startRadius: 0, endRadius: reach)
    }

    /** One soft ray of golden light behind the cross. */
    private func ray(t: Double, center: CGPoint, h: CGFloat) -> some View {
        let p = Self.ease((t - 0.1) / 0.45)
        let gradient = LinearGradient(
            colors: [IntroColor.gold.opacity(0), IntroColor.paleGold.opacity(0.32), IntroColor.gold.opacity(0)],
            startPoint: .top, endPoint: .bottom
        )
        return Rectangle()
            .fill(gradient)
            .frame(width: 46, height: h * 0.62 * CGFloat(0.4 + 0.6 * p))
            .blur(radius: 18)
            .opacity(p)
            .position(center)
    }

    /** The logo of the launch screen, in the same place, giving way to the cross. */
    private func launchLogo(t: Double, w: CGFloat, h: CGFloat) -> some View {
        let fade = reduceMotion ? 0 : 1 - Self.ease(t / 0.28)
        return Image("AgapeLogo")
            .resizable()
            .interpolation(.high)
            .frame(width: 152, height: 152)
            .opacity(fade)
            .position(x: w / 2, y: h / 2)
    }

    private func cross(t: Double, center: CGPoint) -> some View {
        let p = Self.ease((t - 0.08) / 0.4)
        let gold = LinearGradient(colors: [IntroColor.paleGold, IntroColor.gold, IntroColor.deepGold], startPoint: .top, endPoint: .bottom)
        return CrossShape(tradition: tradition)
            .fill(gold)
            .frame(width: 92, height: 92)
            .shadow(color: IntroColor.gold.opacity(0.65 * p), radius: 18)
            .scaleEffect(CGFloat(0.9 + 0.1 * p))
            .opacity(p)
            .position(center)
    }

    /** The dove rising in one arc, from low on the left past the cross to high on the right. */
    private func dove(t: Double, w: CGFloat, h: CGFloat, center: CGPoint) -> some View {
        let p = Self.ease((t - 0.12) / 0.72)
        let fadeIn = Self.ease((t - 0.12) / 0.15)
        let fadeOut = 1 - Self.ease((t - 0.7) / 0.18)
        let from = CGPoint(x: center.x - w * 0.30, y: center.y + h * 0.16)
        let control = CGPoint(x: center.x - w * 0.12, y: center.y - h * 0.20)
        let to = CGPoint(x: center.x + w * 0.24, y: center.y - h * 0.22)
        let at = Self.bezier(from, control, to, p)
        let ahead = Self.bezier(from, control, to, min(p + 0.02, 1))
        let heading = Double(atan2(ahead.y - at.y, ahead.x - at.x))
        let lean = max(-0.6, min(0.2, heading * 0.5))
        let gold = LinearGradient(colors: [IntroColor.paleGold, IntroColor.gold], startPoint: .top, endPoint: .bottom)
        return DoveShape()
            .fill(gold)
            .frame(width: 58, height: 46)
            // Leaning into the climb, at most a little.
            .rotationEffect(.radians(lean))
            .scaleEffect(CGFloat(0.85 + 0.25 * p))
            .shadow(color: IntroColor.gold.opacity(0.5), radius: 8)
            .opacity(reduceMotion ? 0 : fadeIn * fadeOut)
            .position(at)
    }

    private func greetingText(_ greeting: String, t: Double, w: CGFloat, h: CGFloat) -> some View {
        let p = Self.ease((t - 0.18) / 0.35)
        return Text(greeting)
            .font(AgapeFont.cinzel.font(size: 17, weight: 400))
            .kerning(17 * 0.1)
            .foregroundStyle(IntroColor.paleGold.opacity(0.92))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .frame(width: w)
            .opacity(p)
            .position(x: w / 2, y: h * 0.80 + CGFloat(1 - p) * 8)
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
