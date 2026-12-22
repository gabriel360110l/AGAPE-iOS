import SwiftUI
import UIKit

/**
 * The AGAPE opening (AgapeOpening.kt): a calm golden medallion of the reader's own Church over a deep lapis night.
 * Byzantine rays and the three-bar cross, the Coptic octagram and trefoil cross, or the Catholic rose window and Latin
 * cross; a plain cross before a Church is chosen. Home loads beneath it: it waits for `ready` at most
 * `EmblemTimeline.maxWaitMs`, and a tap anywhere skips it. With Reduce Motion the finished picture stands still.
 */
struct AgapeOpening: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var still
    let version: OpeningVersion
    let tradition: Tradition?
    let ready: Bool
    /** Called once the opening has faded away completely; the caller removes it. */
    let onDone: () -> Void

    @State private var start = Date()
    /** When the fade to Home began, in ms since `start`, and how long it lasts. */
    @State private var leaveAt: Double?
    @State private var leaveMs = 450.0
    /** `ready` as last seen, readable from the running task (which keeps the view value it started with). */
    @State private var isReady = false
    @State private var finished = false

    private typealias T = EmblemTimeline

    var body: some View {
        TimelineView(.animation(paused: finished)) { context in
            let ms = LaunchArguments.holdOpeningMs ?? context.date.timeIntervalSince(start) * 1000
            ZStack {
                Canvas { ctx, size in
                    EmblemArt.draw(ctx, size, tradition: tradition, subtitle: subtitle,
                                   progress: T.progress(version, ms, still: still), seconds: still ? 0 : ms / 1000)
                }
                Color.black.opacity(T.black(ms, still: still))
                hint(T.hint(version, ms, leaving: leaveAt != nil, still: still))
            }
            .opacity(T.overlayAlpha(ms, leaveAt: leaveAt, leaveMs: leaveMs))
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { leave(T.skipMs) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(subtitle.map { "AGAPE · \($0)" } ?? "AGAPE")
        .accessibilityHint(theme.t("opening_skip"))
        .accessibilityAddTraits(.isButton)
        .task { await run() }
        .onAppear { isReady = ready }
        .onChange(of: ready) { _, now in isReady = now }
    }

    private var subtitle: String? { tradition.map { theme.t($0.nameKey) } }

    private func hint(_ alpha: Double) -> some View {
        VStack {
            Spacer()
            Text(theme.t("opening_skip"))
                .font(.system(size: 12))
                .kerning(1)
                .foregroundStyle(EmblemArt.paleGold.opacity(0.55))
                .padding(.bottom, 54)
        }
        .opacity(alpha)
        .allowsHitTesting(false)
    }

    private var elapsed: Double { Date().timeIntervalSince(start) * 1000 }

    private func run() async {
        start = Date()
        var clicked = version != .long || still
        while !Task.isCancelled && leaveAt == nil {
            let ms = elapsed
            if !clicked && ms >= T.playMs(version, still: false) * 0.45 {
                // The cross has settled: one firm click.
                clicked = true
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            }
            if LaunchArguments.holdOpeningMs == nil, T.mayLeave(version, ms, homeReady: isReady, still: still) {
                leave(T.leaveMs(version, still: still))
                break
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
    }

    /** Starts the fade to Home (once), and hands over when it has run. */
    private func leave(_ duration: Double) {
        guard leaveAt == nil else { return }
        leaveMs = duration
        leaveAt = elapsed
        Task {
            try? await Task.sleep(for: .milliseconds(Int(duration)))
            guard !finished else { return }
            finished = true
            onDone()
        }
    }
}

/** The picture of the opening (SacredEmblemOpening.kt), drawn from `progress` (0 to 1) and the running `seconds`. */
enum EmblemArt {
    static let paleGold = rgb(0xF3D98B)
    private static let gold = rgb(0xD4AF37)
    private static let deepGold = rgb(0xA67C2E)
    private static let lapisMid = rgb(0x162441)
    private static let lapisDeep = rgb(0x0B1324)
    private static let nightEdge = rgb(0x050810)
    private static let lapisGlow = rgb(0x4C6DAA)
    private static let warmGold = rgb(0xFFE2A0)
    private static let ivory = rgb(0xF4EFE0)

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /** Where `p` is in the stretch that starts at `from` and lasts `length`, 0 to 1. */
    private static func part(_ p: Double, _ from: Double, _ length: Double) -> Double { min(max((p - from) / length, 0), 1) }

    static func draw(_ ctx: GraphicsContext, _ size: CGSize, tradition: Tradition?, subtitle: String?, progress p: Double, seconds: Double) {
        let c = CGPoint(x: size.width / 2, y: size.height * 0.43)
        let side = min(size.width, size.height)
        let radius = min(max(side * 0.255, 72), 138)
        let breathe = 0.94 + 0.06 * sin(seconds * 1.9)

        night(ctx, size, c)
        let shown = Ease.outCubic(part(p, 0, 0.22))
        drawStars(ctx, size, alpha: shown * (0.85 + 0.15 * sin(seconds * 1.3)))
        aura(ctx, c, radius * 2.35 * breathe, Ease.outCubic(part(p, 0.04, 0.50)))
        drawMotes(ctx, c, radius, seconds, Ease.outCubic(part(p, 0.12, 0.40)))
        rings(ctx, c, radius, Ease.inOutCubic(part(p, 0.06, 0.52)))

        let halo = Ease.outCubic(part(p, 0.18, 0.44))
        if halo > 0 {
            switch tradition {
            case .easternOrthodox: byzantineHalo(ctx, c, radius, halo, seconds)
            case .orientalOrthodox: copticHalo(ctx, c, radius, halo, seconds)
            case .catholic: catholicHalo(ctx, c, radius, halo, seconds)
            case nil: plainHalo(ctx, c, radius, halo)
            }
        }
        cross(ctx, c, radius, tradition, shown: Ease.outCubic(part(p, 0.14, 0.42)), sheen: (p - 0.50) / 0.34, breathe: breathe)
        words(ctx, c, top: c.y + radius + 34, side: side, subtitle: subtitle, p)
    }

    // MARK: Night

    private static func night(_ ctx: GraphicsContext, _ size: CGSize, _ c: CGPoint) {
        let g = Gradient(stops: [.init(color: lapisMid, location: 0), .init(color: lapisDeep, location: 0.55), .init(color: nightEdge, location: 1)])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .radialGradient(g, center: c, startRadius: 0, endRadius: max(size.width, size.height) * 0.78))
    }

    private struct Star { let x, y, r, a: Double }

    /** Thirty-six quiet stars, the same on every start. */
    private static let stars: [Star] = {
        var seed: Int64 = 42
        func next() -> Int64 {
            seed = (seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407) & Int64.max
            return seed
        }
        return (0..<36).map { _ in
            let x = Double(next() % 10_000) / 10_000
            let y = Double(next() % 10_000) / 10_000 * 0.78
            return Star(x: x, y: y, r: 0.5 + Double(seed % 3) * 0.25, a: 0.10 + Double(seed % 5) * 0.04)
        }
    }()

    private static func drawStars(_ ctx: GraphicsContext, _ size: CGSize, alpha: Double) {
        for s in stars {
            ctx.fill(circle(CGPoint(x: s.x * size.width, y: s.y * size.height), s.r), with: .color(ivory.opacity(s.a * alpha)))
        }
    }

    /** The soft candlelight behind the medallion. */
    private static func aura(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double, _ a: Double) {
        guard a > 0 else { return }
        var light = ctx
        light.blendMode = .plusLighter
        let g = Gradient(stops: [
            .init(color: warmGold.opacity(0.26 * a), location: 0),
            .init(color: gold.opacity(0.12 * a), location: 0.35),
            .init(color: lapisGlow.opacity(0.06 * a), location: 0.7),
            .init(color: lapisGlow.opacity(0), location: 1),
        ])
        light.fill(circle(c, r), with: .radialGradient(g, center: c, startRadius: 0, endRadius: r))
    }

    private struct Mote { let angle, dist: Double }

    private static let motes: [Mote] = {
        var seed: Int64 = 1337
        func next() -> Int64 {
            seed = (seed &* 1_103_515_245 &+ 12_345) & 0x7FFF_FFFF
            return seed
        }
        return (0..<18).map { _ in
            let angle = Double(next() % 360) * .pi / 180
            return Mote(angle: angle, dist: 0.55 + Double(next() % 100) / 100 * 0.95)
        }
    }()

    /** Gold dust rising slowly round the medallion. */
    private static func drawMotes(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ seconds: Double, _ alpha: Double) {
        guard alpha > 0 else { return }
        var light = ctx
        light.blendMode = .plusLighter
        for (i, m) in motes.enumerated() {
            let n = Double(i)
            let speed = 0.14 + Double(i % 4) * 0.05
            let risen = (seconds * speed * radius * 0.6 + n * 7).truncatingRemainder(dividingBy: radius * 1.1)
            let drift = radius * 0.45 - risen
            let sway = sin(seconds * 0.9 + n * 1.7) * 8
            let x = c.x + cos(m.angle) * m.dist * radius + sway
            let y = c.y + sin(m.angle) * m.dist * radius * 0.55 + drift
            let life = min(max(1 - abs(drift) / (radius * 0.75), 0), 1)
            light.fill(circle(CGPoint(x: x, y: y), 1.1 + Double(i % 3) * 0.55), with: .color(warmGold.opacity(0.5 * life * alpha)))
        }
    }

    // MARK: Medallion

    /** Two rings that draw themselves, the outer from the top and the inner from the foot. */
    private static func rings(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ sweep: Double) {
        guard sweep > 0 else { return }
        var outer = Path()
        outer.addArc(center: c, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * sweep), clockwise: false)
        var o = ctx
        o.opacity = 0.85
        o.stroke(outer, with: .linearGradient(Gradient(colors: [paleGold, gold, deepGold]),
                                              startPoint: CGPoint(x: c.x - radius, y: c.y - radius),
                                              endPoint: CGPoint(x: c.x + radius, y: c.y + radius)),
                 style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        var inner = Path()
        inner.addArc(center: c, radius: radius * 0.89, startAngle: .degrees(90), endAngle: .degrees(90 + 360 * sweep), clockwise: false)
        ctx.stroke(inner, with: .color(paleGold.opacity(0.38)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
    }

    private static func at(_ c: CGPoint, _ r: Double, _ degrees: Double) -> CGPoint {
        let a = degrees * .pi / 180
        return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
    }

    private static func ray(_ ctx: GraphicsContext, _ from: CGPoint, _ to: CGPoint, _ shading: GraphicsContext.Shading, _ width: Double) {
        var line = Path()
        line.move(to: from)
        line.addLine(to: to)
        ctx.stroke(line, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    /** Eastern Orthodox: slowly turning compass rays and four diamond studs on the ring. */
    private static func byzantineHalo(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ alpha: Double, _ seconds: Double) {
        for i in 0..<12 {
            let angle = Double(i) * 30 + seconds * 3.5
            let major = i % 3 == 0
            ray(ctx, at(c, radius * (major ? 0.54 : 0.62), angle), at(c, radius * (major ? 0.86 : 0.78), angle),
                .color(gold.opacity((major ? 0.42 : 0.24) * alpha)), major ? 1.3 : 0.9)
        }
        let d = 4.2
        for angle in [0.0, 90, 180, 270] {
            let p = at(c, radius, angle)
            var diamond = Path()
            diamond.addLines([CGPoint(x: p.x, y: p.y - d), CGPoint(x: p.x + d * 0.72, y: p.y),
                              CGPoint(x: p.x, y: p.y + d), CGPoint(x: p.x - d * 0.72, y: p.y)])
            diamond.closeSubpath()
            ctx.fill(diamond, with: .color(paleGold.opacity(0.92 * alpha)))
        }
    }

    /** Oriental Orthodox: the Coptic octagram of two squares, and twelve beads on the ring. */
    private static func copticHalo(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ alpha: Double, _ seconds: Double) {
        let half = radius * 0.59
        let square = Path(roundedRect: CGRect(x: -half, y: -half, width: half * 2, height: half * 2), cornerRadius: 4)
        for turn in [0.0, 45] {
            var g = ctx
            g.translateBy(x: c.x, y: c.y)
            g.rotate(by: .degrees(turn + seconds * 2.5))
            g.stroke(square, with: .color(gold.opacity(0.40 * alpha)), lineWidth: 1.05)
        }
        for i in 0..<12 {
            ctx.fill(circle(at(c, radius, Double(i) * 30 + 15), 1.9), with: .color(paleGold.opacity(0.65 * alpha)))
        }
    }

    /** Catholic: the rays and petals of a rose window, and one light at the top of the ring. */
    private static func catholicHalo(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ alpha: Double, _ seconds: Double) {
        let turn = -seconds * 2.8
        let glow = Gradient(colors: [paleGold.opacity(0), paleGold.opacity(0.36 * alpha), paleGold.opacity(0)])
        for i in 0..<8 {
            let angle = Double(i) * 45 + turn
            let from = at(c, radius * 0.48, angle), to = at(c, radius * 0.87, angle)
            ray(ctx, from, to, .linearGradient(glow, startPoint: from, endPoint: to), 1.25)
            ctx.fill(circle(at(c, radius * 0.89, angle + 22.5), 2), with: .color(gold.opacity(0.48 * alpha)))
        }
        ctx.fill(circle(CGPoint(x: c.x, y: c.y - radius), 2.8), with: .color(paleGold.opacity(0.90 * alpha)))
    }

    private static func plainHalo(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ alpha: Double) {
        for i in 0..<8 {
            let angle = Double(i) * 45
            ray(ctx, at(c, radius * 0.60, angle), at(c, radius * 0.84, angle), .color(gold.opacity(0.30 * alpha)), 1)
        }
    }

    // MARK: Cross

    /** The golden cross with its glow, a dark rim, and one sheen of light that passes over it (`sheen` 0 to 1). */
    private static func cross(_ ctx: GraphicsContext, _ c: CGPoint, _ radius: Double, _ tradition: Tradition?,
                              shown: Double, sheen: Double, breathe: Double) {
        guard shown > 0 else { return }
        let outline = EmblemCross.outline(tradition)
        let box = EmblemCross.box(tradition)
        let w = box.width * radius, h = box.height * radius
        let grow = 0.90 + 0.10 * shown
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.scaleBy(x: grow, y: grow)

        var light = g
        light.blendMode = .plusLighter
        let glow = Gradient(colors: [warmGold.opacity(0.34 * shown * breathe), warmGold.opacity(0)])
        light.fill(circle(.zero, h * 0.72), with: .radialGradient(glow, center: .zero, startRadius: 0, endRadius: h * 0.72))

        let path = outline.applying(CGAffineTransform(scaleX: radius, y: radius))
        let metal = Gradient(stops: [.init(color: paleGold, location: 0), .init(color: gold, location: 0.48), .init(color: deepGold, location: 1)])
        var solid = g
        solid.opacity = shown
        solid.fill(path, with: .linearGradient(metal, startPoint: CGPoint(x: 0, y: -h / 2), endPoint: CGPoint(x: 0, y: h / 2)))
        g.stroke(path, with: .color(deepGold.opacity(0.5 * shown)), lineWidth: 0.7)

        if sheen > -0.2 && sheen < 1.2 {
            let x = sheen * (w + h) - h * 0.5 - w / 2
            var s = g
            s.clip(to: path)
            s.blendMode = .plusLighter
            let shine = Gradient(colors: [.white.opacity(0), .white.opacity(0.42 * shown), .white.opacity(0)])
            s.fill(Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)),
                   with: .linearGradient(shine, startPoint: CGPoint(x: x - w * 0.45, y: -h / 2), endPoint: CGPoint(x: x + w * 0.45, y: h / 2)))
        }
    }

    // MARK: Words

    /** AGAPE, a hairline of gold and the Church's name. */
    private static func words(_ ctx: GraphicsContext, _ c: CGPoint, top: Double, side: Double, subtitle: String?, _ p: Double) {
        let titleIn = Ease.outCubic(part(p, 0.30, 0.36))
        guard titleIn > 0 else { return }
        let points = min(max(side * 0.082, 28), 38)
        let title = ctx.resolve(Text("AGAPE").font(AgapeFont.cinzel.font(size: points, weight: 500)).kerning(points * 0.3).foregroundStyle(ivory))
        let measured = title.measure(in: CGSize(width: 2000, height: 400))
        var t = ctx
        t.opacity = titleIn
        // The kerning also follows the last letter; half of it back keeps the word truly centred.
        t.draw(title, at: CGPoint(x: c.x + points * 0.15, y: top + (1 - titleIn) * 10), anchor: .top)

        let ruleY = top + measured.height + 12
        let half = 46 * Ease.inOutCubic(part(p, 0.42, 0.30))
        if half > 0 {
            let from = CGPoint(x: c.x - half, y: ruleY), to = CGPoint(x: c.x + half, y: ruleY)
            ray(ctx, from, to, .linearGradient(Gradient(colors: [gold.opacity(0), gold.opacity(0.85), gold.opacity(0)]), startPoint: from, endPoint: to), 1)
        }

        let subIn = Ease.outCubic(part(p, 0.48, 0.32))
        if let subtitle, subIn > 0 {
            let name = ctx.resolve(Text(subtitle.uppercased()).font(AgapeFont.cinzel.font(size: 11.5, weight: 400)).kerning(2.6)
                .foregroundStyle(paleGold.opacity(0.88)))
            var s = ctx
            s.opacity = subIn
            s.draw(name, at: CGPoint(x: c.x + 1.3, y: ruleY + 12 + (1 - subIn) * 6), anchor: .top)
        }
    }

    private static func circle(_ c: CGPoint, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }
}

/**
 * The crosses of the medallion (Crosses.kt), as one outline round the origin with the medallion's radius as the unit:
 * finer than `CrossShape`, with the trefoil ends of the Coptic cross.
 */
enum EmblemCross {
    /** The box the cross fills, in radii. */
    static func box(_ tradition: Tradition?) -> CGSize {
        switch tradition {
        case .orientalOrthodox: CGSize(width: 0.96, height: 0.96)
        case .easternOrthodox: CGSize(width: 0.78, height: 1.04)
        case .catholic: CGSize(width: 0.74, height: 1.04)
        case nil: CGSize(width: 0.80, height: 0.80)
        }
    }

    static func outline(_ tradition: Tradition?) -> Path {
        switch tradition {
        case .easternOrthodox: eastern
        case .orientalOrthodox: coptic
        case .catholic: latin
        case nil: plain
        }
    }

    private static let latin = build(.catholic, [rect(0.43, 0, 0.57, 1), rect(0.14, 0.24, 0.86, 0.35)])
    private static let plain = build(nil, [rect(0.42, 0.06, 0.58, 0.94), rect(0.06, 0.42, 0.94, 0.58)])
    private static let eastern: Path = {
        // The footrest: a slanted bar, higher on the viewer's left.
        var foot = Path()
        foot.addLines([CGPoint(x: 0.24, y: 0.70), CGPoint(x: 0.76, y: 0.79), CGPoint(x: 0.76, y: 0.865), CGPoint(x: 0.24, y: 0.775)])
        foot.closeSubpath()
        return build(.easternOrthodox, [rect(0.445, 0, 0.555, 1), rect(0.32, 0.11, 0.68, 0.18), rect(0.12, 0.29, 0.88, 0.38), foot])
    }()
    private static let coptic: Path = {
        var parts = [rect(0.43, 0.10, 0.57, 0.90), rect(0.10, 0.43, 0.90, 0.57)]
        // Each arm ends in three knobs: the tip at (x, y), pointing inwards along (dx, dy).
        let ends: [(x: Double, y: Double, dx: Double, dy: Double)] = [(0.5, 0.08, 0, 1), (0.5, 0.92, 0, -1), (0.08, 0.5, 1, 0), (0.92, 0.5, -1, 0)]
        for e in ends {
            let bx = e.x + e.dx * 0.085, by = e.y + e.dy * 0.085
            parts.append(dot(e.x, e.y, 0.075))
            parts.append(dot(bx + e.dy * 0.095, by + e.dx * 0.095, 0.065))
            parts.append(dot(bx - e.dy * 0.095, by - e.dx * 0.095, 0.065))
        }
        return build(.orientalOrthodox, parts)
    }()

    private static func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Path {
        Path(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
    }

    private static func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    /** The parts, given in a unit box, joined into one outline and laid round the origin. */
    private static func build(_ tradition: Tradition?, _ parts: [Path]) -> Path {
        let joined = parts.dropFirst().reduce(parts[0]) { $0.union($1) }
        let size = box(tradition)
        return joined.applying(CGAffineTransform(translationX: -0.5, y: -0.5).concatenating(CGAffineTransform(scaleX: size.width, y: size.height)))
    }
}
