import SwiftUI

/**
 * The AGAPE opening on the very first launch, drawn natively (AgapeOpening.kt and OpeningScene.kt, Gabriel's prototype
 * with the new dove): see OpeningTimeline. It covers the welcome screen and fades away to reveal it; `onDone` is
 * called then. A tap skips to a short fade. With Reduce Motion (`still`) it shows the dove above the cross for a
 * moment, without motion, and fades.
 */
struct AgapeOpening: View {
    let still: Bool
    let onDone: () -> Void
    @Environment(\.agape) private var theme
    @State private var clock = SacredClock()
    @State private var cache = OpeningCache()

    private static let stillAtMs = 6700.0
    private static let stillHoldMs = 1500.0
    /** Played faster than the prototype's 8.6 s, so the whole opening takes about 5.7 s. */
    static let speed = 1.5
    /** When "Tap to skip" shows, in seconds on the clock. */
    private static let hintFrom = 0.6, hintTo = 1.1

    var body: some View {
        let f = frame
        SacredOverlay(alpha: f.overlayAlpha, clock: clock) {
            Canvas { ctx, size in
                OpeningDrawing.draw(ctx, f, cache.scene(for: size, title: title(size)))
            }
            if !still {
                VStack {
                    Spacer()
                    Text(L("opening_tap_skip", theme.language))
                        .font(.system(size: 13, weight: .regular))
                        .kerning(0.6)
                        .foregroundStyle(Color(red: 0xF3 / 255, green: 0xD9 / 255, blue: 0x8B / 255).opacity(0.55))
                        .padding(.bottom, 28)
                }
                .padding(.bottom, 24)
                .opacity(hintAlpha)
                .allowsHitTesting(false)
            }
        }
        .task {
            let still = self.still
            let speed = Self.speed
            let cues = [SacredCue(atMs: OpeningTimeline.stoneMs / speed, firm: true), SacredCue(atMs: OpeningTimeline.doveMs / speed, firm: false)]
            await clock.run(
                swapMs: 0,
                cues: still ? [] : cues,
                finished: still ? Self.stillFinished : Self.fastFinished,
                onSwap: {}, onDone: onDone
            )
        }
    }

    /** "Tap to skip": fades in after a moment, and out on a tap or as the light fills the screen. */
    private var hintAlpha: Double {
        guard clock.skippedAt == nil else { return 0 }
        let s = clock.ms / 1000
        let fadeIn = min(max((s - Self.hintFrom) / (Self.hintTo - Self.hintFrom), 0), 1)
        let end = OpeningTimeline.totalMs / Self.speed / 1000
        let fadeOut = 1 - min(max((s - (end - 1.4)) / 0.5, 0), 1)
        return fadeIn * fadeOut
    }

    private static func fastFinished(_ ms: Double, _ skippedAt: Double?) -> Bool {
        OpeningTimeline.isFinished(ms * speed, skippedAt: skippedAt.map { $0 * speed })
    }

    private var frame: OpeningFrame {
        guard still else { return OpeningTimeline.frame(clock.ms * Self.speed, skippedAt: clock.skippedAt.map { $0 * Self.speed }) }
        let fade = OpeningTimeline.skipFadeMs
        let hold = 1 - min(max((clock.ms - Self.stillHoldMs) / fade, 0), 1)
        let skip = clock.skippedAt.map { 1 - min(max((clock.ms - $0) / fade, 0), 1) } ?? 1
        var f = OpeningTimeline.frame(Self.stillAtMs)
        f.overlayAlpha = min(hold, skip)
        return f
    }

    private func title(_ size: CGSize) -> Double {
        min(max(OpeningTimeline.layout(size.width, size.height).sceneW * 0.094, 25), 44)
    }

    private static func stillFinished(_ ms: Double, _ skippedAt: Double?) -> Bool {
        ms >= stillHoldMs + OpeningTimeline.skipFadeMs || (skippedAt.map { ms >= $0 + OpeningTimeline.skipFadeMs } ?? false)
    }
}

/** What only changes with the screen size: layout, river curves, mountains and tomb outlines. */
final class OpeningCache {
    private var key: CGSize?
    private var cached: OpeningScene?

    func scene(for size: CGSize, title: Double) -> OpeningScene {
        if let cached, key == size { return cached }
        let s = OpeningScene(OpeningTimeline.layout(size.width, size.height), titleSize: title)
        key = size
        cached = s
        return s
    }
}

struct OpeningRiver {
    let pts: [Double]
    let cum: [Double]
    let width: Double
}

struct OpeningScene {
    let layout: OpeningLayout
    let titleSize: Double
    let stars: [[Double]]
    let motes: [[Double]]
    let dust: [[Double]]
    let rivers: [OpeningRiver]
    let mountains: [(Path, Path)]
    let mountainTops: [Double]
    let dome: Path
    let arch: Path
    let archX, archW, archH, archBottom: Double

    init(_ l: OpeningLayout, titleSize: Double) {
        layout = l
        self.titleSize = titleSize
        var r = Mulberry32(seed: 7)
        stars = (0..<90).map { _ in [r.next(), r.next() * 0.72, 0.5 + r.next() * 1.3, 0.3 + r.next() * 0.7, r.next() * 6.283, 0.6 + r.next() * 1.4] }
        motes = (0..<40).map { _ in [-Double.pi / 2 + (r.next() - 0.5) * 1.2, 24 + r.next() * 70, 6 + r.next() * 12, 1.5 + r.next() * 2, 0.9 + r.next() * 2, r.next() * 2.2] }
        dust = (0..<16).map { i in [Double(i) / 16, -12 - r.next() * 22, -8 - r.next() * 20, 2.5 + r.next() * 4, 0.65 + r.next() * 0.45] }

        let tombTop = l.tombBottom - l.tombH * 0.70
        let spanY = tombTop - l.midY
        let s = l.sceneW, cx = l.cx
        func mid(_ side: Double) -> [Double] {
            [l.midX + side * 1.5, l.midY + 4,
             cx + side * s * 0.055, l.midY + spanY * 0.25,
             cx + side * s * 0.025, l.midY + spanY * 0.48,
             cx + side * s * 0.135, l.midY + spanY * 0.74,
             cx + side * s * 0.105, tombTop + 14]
        }
        let left = [l.leftX + 1, l.leftY + 2,
                    l.leftX + s * 0.075, l.leftY + s * 0.075,
                    cx - s * 0.27, l.leftY + s * 0.145,
                    cx - s * 0.175, tombTop + l.tombH * 0.36]
        let right = [l.rightX - 1, l.rightY + 2,
                     l.rightX - s * 0.075, l.rightY + s * 0.085,
                     cx + s * 0.27, l.rightY + s * 0.165,
                     cx + s * 0.175, tombTop + l.tombH * 0.36]
        let mainW = max(3.4, s * 0.0145), sideW = max(2.5, s * 0.0105)
        rivers = [Self.river(mid(-1), mainW), Self.river(mid(1), mainW), Self.river(left, sideW), Self.river(right, sideW)]

        func faces(_ px: Double, _ py: Double, _ lx: Double, _ rx: Double) -> (Path, Path) {
            var a = Path()
            a.move(to: CGPoint(x: lx, y: l.h + 10)); a.addLine(to: CGPoint(x: px, y: py)); a.addLine(to: CGPoint(x: px, y: l.h + 10)); a.closeSubpath()
            var b = Path()
            b.move(to: CGPoint(x: px, y: l.h + 10)); b.addLine(to: CGPoint(x: px, y: py)); b.addLine(to: CGPoint(x: rx, y: l.h + 10)); b.closeSubpath()
            return (a, b)
        }
        mountains = [
            faces(l.leftX, l.leftY, l.cx - l.sceneW * 0.92, l.cx - l.sceneW * 0.02),
            faces(l.rightX, l.rightY, l.cx + l.sceneW * 0.02, l.cx + l.sceneW * 0.92),
            faces(l.midX, l.midY, l.cx - l.sceneW * 0.44, l.cx + l.sceneW * 0.44),
        ]
        mountainTops = [l.leftY, l.rightY, l.midY]

        let by = l.tombBottom, w = l.tombW, h = l.tombH
        var dome = Path()
        dome.move(to: CGPoint(x: cx - w / 2, y: by))
        dome.addLine(to: CGPoint(x: cx - w / 2 + w * 0.03, y: by - h * 0.58))
        dome.addQuadCurve(to: CGPoint(x: cx + w / 2 - w * 0.03, y: by - h * 0.58), control: CGPoint(x: cx, y: by - h * 1.28))
        dome.addLine(to: CGPoint(x: cx + w / 2, y: by))
        dome.closeSubpath()
        self.dome = dome
        archX = cx - w * 0.04
        archW = w * 0.34
        archH = h * 0.56
        archBottom = by - h * 0.11
        var arch = Path()
        arch.move(to: CGPoint(x: archX - archW / 2, y: archBottom))
        arch.addLine(to: CGPoint(x: archX - archW / 2, y: archBottom - archH * 0.55))
        // From the left over the top to the right (angles grow clockwise on screen, y pointing down).
        arch.addRelativeArc(center: CGPoint(x: archX, y: archBottom - archH * 0.55), radius: archW / 2,
                            startAngle: .degrees(180), delta: .degrees(180))
        arch.addLine(to: CGPoint(x: archX + archW / 2, y: archBottom))
        arch.closeSubpath()
        self.arch = arch
    }

    private static func river(_ control: [Double], _ width: Double) -> OpeningRiver {
        let pts = catmull(control, 32)
        var cum = [Double](repeating: 0, count: pts.count / 2)
        for i in 1..<cum.count { cum[i] = cum[i - 1] + hypot(pts[i * 2] - pts[i * 2 - 2], pts[i * 2 + 1] - pts[i * 2 - 1]) }
        return OpeningRiver(pts: pts, cum: cum, width: width)
    }

    /** An open Catmull-Rom curve through the control points (x, y pairs), `per` samples per segment. */
    private static func catmull(_ c: [Double], _ per: Int) -> [Double] {
        let n = c.count / 2
        var out: [Double] = []
        out.reserveCapacity((n - 1) * per * 2 + 2)
        for i in 0..<(n - 1) {
            let i0 = max(0, i - 1), i2 = i + 1, i3 = min(n - 1, i + 2)
            let steps = i == n - 2 ? per + 1 : per
            for st in 0..<steps {
                let t = Double(st) / Double(per), t2 = t * t, t3 = t2 * t
                for d in 0...1 {
                    let p0 = c[i0 * 2 + d], p1 = c[i * 2 + d], p2 = c[i2 * 2 + d], p3 = c[i3 * 2 + d]
                    let a = 2 * p1 + (-p0 + p2) * t
                    let b = (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                    let e = (-p0 + 3 * p1 - 3 * p2 + p3) * t3
                    out.append(0.5 * (a + b + e))
                }
            }
        }
        return out
    }
}

/** The prototype's seeded random numbers, so the stars always sit in the same places. */
struct Mulberry32 {
    private var a: UInt32
    init(seed: UInt32) { a = seed }
    mutating func next() -> Double {
        a = a &+ 0x6D2B_79F5
        var t = (a ^ (a >> 15)) &* (1 | a)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
}

/** One frame of the opening: the scene (with a slow zoom and the rumble of the stone), the dove, and the light. */
enum OpeningDrawing {
    private static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        Color(.sRGB, red: min(max(r, 0), 255) / 255, green: min(max(g, 0), 255) / 255, blue: min(max(b, 0), 255) / 255, opacity: min(max(a, 0), 1))
    }
    private static func hex(_ v: UInt32) -> Color { rgb(Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF)) }
    private static func stops(_ s: [(Double, Color)]) -> Gradient { Gradient(stops: s.map { .init(color: $0.1, location: $0.0) }) }
    private static func circle(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
    private static func radial(_ s: [(Double, Color)], _ c: CGPoint, _ r: Double) -> GraphicsContext.Shading {
        .radialGradient(stops(s), center: c, startRadius: 0, endRadius: r)
    }
    private static func vertical(_ s: [(Double, Color)], _ y0: Double, _ y1: Double) -> GraphicsContext.Shading {
        .linearGradient(stops(s), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
    }
    private static func with(_ ctx: GraphicsContext, alpha: Double, blend: GraphicsContext.BlendMode = .normal) -> GraphicsContext {
        var c = ctx
        c.opacity = min(max(alpha, 0), 1)
        c.blendMode = blend
        return c
    }

    static func draw(_ ctx: GraphicsContext, _ f: OpeningFrame, _ s: OpeningScene) {
        let l = s.layout
        let t = f.seconds
        let all = Path(CGRect(x: 0, y: 0, width: l.w, height: l.h))
        var scene = ctx
        scene.translateBy(x: sin(t * 48) * 1.1 * f.rumble, y: cos(t * 54) * 0.9 * f.rumble)
        let pivot = CGPoint(x: l.w / 2, y: l.h * 0.55)
        scene.translateBy(x: pivot.x, y: pivot.y)
        scene.scaleBy(x: f.zoom, y: f.zoom)
        scene.translateBy(x: -pivot.x, y: -pivot.y)
        sky(scene, s, f)
        title(scene, s, f)
        mountains(scene, s, f)
        for (i, r) in s.rivers.enumerated() { river(scene, r, i < 2 ? f.midRiver : f.sideRiver, t) }
        crosses(scene, s, f)
        tomb(scene, s, f)

        if f.sceneDim > 0 { with(ctx, alpha: f.sceneDim).fill(all, with: .color(rgb(4, 4, 6))) }
        if f.dove {
            let pose = OpeningTimeline.dovePose(f, l)
            glory(ctx, pose, f.glory * (1 - f.approach * 0.5), t)
            dove(ctx, DoveModel.shape(pose), pose, f.doveAlpha)
        }
        if f.fadeIn > 0 { with(ctx, alpha: f.fadeIn).fill(all, with: .color(rgb(5, 6, 8))) }
        if f.flash > 0.002 {
            ctx.fill(all, with: radial([
                (0, Color.white.opacity(f.flash)),
                (0.6, rgb(255, 250, 236, f.flash * 0.98)),
                (1, rgb(246, 236, 214, f.flash * 0.96)),
            ], CGPoint(x: l.w / 2, y: l.h * 0.42), max(l.w, l.h) * 0.95))
        }
    }

    private static func sky(_ ctx: GraphicsContext, _ s: OpeningScene, _ f: OpeningFrame) {
        let l = s.layout
        let t = f.seconds
        let all = Path(CGRect(x: 0, y: 0, width: l.w, height: l.h))
        ctx.fill(all, with: vertical([(0, rgb(5, 6, 8)), (0.52, rgb(11, 11, 15)), (1, f.open > 0 ? rgb(24, 21, 18) : rgb(17, 16, 17))], 0, l.h))
        ctx.fill(all, with: radial([(0, rgb(42, 36, 28, 0.18 + f.open * 0.16)), (1, rgb(10, 10, 14, 0))],
                                   CGPoint(x: l.cx, y: l.h * 0.45), max(l.w, l.h) * 0.65))
        for st in s.stars {
            let tw = 0.22 + 0.78 * (0.5 + 0.5 * sin(t * st[5] + st[4]))
            let m = (st[1] - t * 0.0025 * st[3]).truncatingRemainder(dividingBy: 0.74)
            let y = (m + 0.74).truncatingRemainder(dividingBy: 0.74) * l.h
            with(ctx, alpha: tw * 0.52 * st[3]).fill(circle(CGPoint(x: st[0] * l.w, y: y), st[2]), with: .color(rgb(242, 238, 224)))
        }
        let breathe = 0.94 + 0.06 * sin(t * 2.1)
        let g = CGPoint(x: l.midX, y: l.midY - l.sceneW * 0.11)
        let gr = l.sceneW * (0.42 + f.open * 0.34) * breathe
        ctx.fill(circle(g, gr), with: radial([
            (0, rgb(255, 232, 158, min((0.30 + f.open * 0.36) * breathe, 1))),
            (0.4, rgb(224, 174, 88, (0.11 + f.open * 0.18) * breathe)),
            (1, rgb(224, 174, 88, 0)),
        ], g, gr))
    }

    private static func title(_ ctx: GraphicsContext, _ s: OpeningScene, _ f: OpeningFrame) {
        guard f.title > 0.005 else { return }
        let l = s.layout
        let t = f.seconds
        let sp = s.titleSize * OpeningTimeline.lerp(0.95, 1.18, f.titleIntro)
        let x0 = l.cx - 2 * sp
        let y = l.h * 0.168 + OpeningTimeline.lerp(8, 0, f.titleIntro)
        var glow = ctx
        glow.addFilter(.shadow(color: rgb(255, 232, 175, 0.38 + f.open * 0.35), radius: (14 + f.open * 10) / 2))
        for (i, ch) in "AGAPE".enumerated() {
            let a = f.title * OpeningTimeline.outCubic((t - 0.15 - Double(i) * 0.07) / 0.95) * 0.96
            guard a > 0.003 else { continue }
            var c = glow
            c.opacity = a
            let text = c.resolve(Text(String(ch)).font(AgapeFont.cinzel.font(size: s.titleSize, weight: 500)).foregroundStyle(rgb(244, 239, 224)))
            c.draw(text, at: CGPoint(x: x0 + Double(i) * sp, y: y), anchor: .center)
        }
    }

    private static func mountains(_ ctx: GraphicsContext, _ s: OpeningScene, _ f: OpeningFrame) {
        let l = s.layout
        let lit = 44 + f.open * 26, dark = 25 + f.open * 12
        let shade = [-4.0, 0, 14]
        for (i, faces) in s.mountains.enumerated() {
            let o = shade[i], top = s.mountainTops[i]
            ctx.fill(faces.0, with: vertical([(0, rgb(dark + o, dark + o - 3, dark + o - 6)), (0.7, rgb(22, 21, 23)), (1, rgb(13, 13, 15))], top, l.h))
            ctx.fill(faces.1, with: vertical([(0, rgb(lit + o, lit + o - 6, lit + o - 13)), (0.68, rgb(31, 29, 27)), (1, rgb(15, 14, 16))], top, l.h))
        }
        let rimEnd = l.midY + l.sceneW * 0.34
        var rim = Path()
        rim.move(to: CGPoint(x: l.cx - l.sceneW * 0.16, y: l.midY + l.sceneW * 0.31))
        rim.addLine(to: CGPoint(x: l.midX, y: l.midY))
        rim.addLine(to: CGPoint(x: l.cx + l.sceneW * 0.16, y: l.midY + l.sceneW * 0.31))
        ctx.stroke(rim, with: vertical([(0, rgb(255, 232, 165, 0.26 + f.open * 0.32)), (1, rgb(255, 232, 165, 0))], l.midY, rimEnd), lineWidth: 1.6)
        ctx.fill(Path(CGRect(x: 0, y: l.h * 0.8, width: l.w, height: l.h * 0.2)),
                 with: vertical([(0, rgb(18, 17, 16, 0)), (1, rgb(20 + f.open * 24, 18 + f.open * 18, 16 + f.open * 8, 0.72))], l.h * 0.8, l.h))
    }

    private static func river(_ ctx: GraphicsContext, _ r: OpeningRiver, _ progress: Double, _ t: Double) {
        guard progress > 0.001 else { return }
        let target = r.cum[r.cum.count - 1] * min(progress, 1)
        var path = Path()
        path.move(to: CGPoint(x: r.pts[0], y: r.pts[1]))
        var hx = r.pts[0], hy = r.pts[1]
        for i in 1..<r.cum.count {
            if r.cum[i] <= target {
                hx = r.pts[i * 2]; hy = r.pts[i * 2 + 1]
                path.addLine(to: CGPoint(x: hx, y: hy))
            } else {
                let k = (target - r.cum[i - 1]) / (r.cum[i] - r.cum[i - 1])
                hx = OpeningTimeline.lerp(r.pts[i * 2 - 2], r.pts[i * 2], k)
                hy = OpeningTimeline.lerp(r.pts[i * 2 - 1], r.pts[i * 2 + 1], k)
                path.addLine(to: CGPoint(x: hx, y: hy))
                break
            }
        }
        let w = r.width
        func style(_ width: Double, dash: [CGFloat] = [], phase: Double = 0) -> StrokeStyle {
            StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash, dashPhase: phase)
        }
        with(ctx, alpha: 0.16).stroke(path, with: .color(rgb(190, 18, 28)), style: style(w * 3.6))
        with(ctx, alpha: 0.45).stroke(path, with: .color(rgb(150, 10, 20)), style: style(w * 2.1))
        ctx.stroke(path, with: .color(rgb(184, 17, 27)), style: style(w))
        let period = w * 9
        let phase = ((-t * 42).truncatingRemainder(dividingBy: period) + period).truncatingRemainder(dividingBy: period)
        with(ctx, alpha: 0.6).stroke(path, with: .color(rgb(248, 86, 86)), style: style(w * 0.34, dash: [w * 3.5, w * 5.5], phase: phase))
        if progress < 0.992 {
            let head = CGPoint(x: hx, y: hy)
            ctx.fill(circle(head, w * 1.45), with: radial([
                (0, rgb(255, 130, 130, 242.0 / 255)), (0.5, rgb(210, 24, 34, 191.0 / 255)), (1, rgb(180, 15, 25, 0)),
            ], head, w * 1.45))
        }
    }

    private static func crosses(_ ctx: GraphicsContext, _ s: OpeningScene, _ f: OpeningFrame) {
        let l = s.layout
        let pulse = 0.93 + 0.07 * sin(f.seconds * 2.2)
        cross(ctx, l.leftX, l.leftY + 1, l.sceneW * 0.092, l.sceneW * 0.0135, 0.72 * pulse)
        cross(ctx, l.rightX, l.rightY + 1, l.sceneW * 0.105, l.sceneW * 0.015, 0.78 * pulse)
        cross(ctx, l.midX, l.midY + 2, l.sceneW * 0.215, l.sceneW * 0.0285, (0.92 + f.open * 0.42) * pulse)
    }

    /** A glowing cross standing on (`x`, `baseY`): halo, two soft layers of bloom, the cream cross and its white core. */
    private static func cross(_ ctx: GraphicsContext, _ x: Double, _ baseY: Double, _ h: Double, _ th: Double, _ glow: Double) {
        let armY = baseY - h * 0.72
        let armW = h * 0.62
        let c = CGPoint(x: x, y: armY)
        ctx.fill(circle(c, h * 1.05), with: radial([
            (0, rgb(255, 236, 175, min(0.5 * glow, 1))), (0.45, rgb(255, 205, 110, 0.16 * glow)), (1, rgb(255, 205, 110, 0)),
        ], c, h * 1.05))
        func bars(_ grow: Double, _ color: Color, _ alpha: Double) {
            let r = th * 0.22 + grow
            let a = with(ctx, alpha: alpha)
            a.fill(Path(roundedRect: CGRect(x: x - th / 2 - grow, y: baseY - h - grow, width: th + grow * 2, height: h + grow + th * 0.05), cornerRadius: r), with: .color(color))
            a.fill(Path(roundedRect: CGRect(x: x - armW / 2 - grow, y: armY - th * 0.44 - grow, width: armW + grow * 2, height: th * 0.88 + grow * 2), cornerRadius: r), with: .color(color))
        }
        bars(th * 0.9, rgb(255, 214, 120), 0.16 * glow)
        bars(th * 0.4, rgb(255, 224, 138), 0.35 * glow)
        bars(0, rgb(255, 246, 216), 1)
        ctx.fill(Path(CGRect(x: x - th * 0.3, y: baseY - h + 1, width: th * 0.6, height: h - 1)), with: .color(.white))
        ctx.fill(Path(CGRect(x: x - armW * 0.47, y: armY - th * 0.28, width: armW * 0.94, height: th * 0.56)), with: .color(.white))
    }

    /** The little stone blocks left in the tomb: x, y (from the bottom), width, height, as parts of the tomb. */
    private static let blocks: [[Double]] = [[0.04, 0.22, 0.13, 0.10], [0.05, 0.34, 0.11, 0.10], [0.07, 0.45, 0.09, 0.09]]

    private static func tomb(_ ctx: GraphicsContext, _ s: OpeningScene, _ f: OpeningFrame) {
        let l = s.layout
        let t = f.seconds
        let cx = l.cx, by = l.tombBottom, w = l.tombW, h = l.tombH
        let lx = cx - w / 2
        ctx.fill(s.dome, with: vertical([(0, hex(0x4F493D)), (0.55, hex(0x37332B)), (1, hex(0x221F1A))], by - h, by))
        let lp = f.tombLight
        var inside = ctx
        inside.clip(to: s.dome)
        if lp > 0.005 {
            let c = CGPoint(x: cx - w * 0.04, y: by - h * 0.26)
            inside.fill(Path(CGRect(x: lx, y: by - h * 1.25, width: w, height: h * 1.35)), with: radial([
                (0, rgb(255, 234, 155, 0.65 * lp)), (0.55, rgb(224, 172, 76, 0.26 * lp)), (1, rgb(224, 172, 76, 0)),
            ], c, w * 0.82))
        }
        inside.fill(Path(CGRect(x: lx, y: by - h * 0.12, width: w, height: h * 0.12)), with: .color(hex(0x5C5446)))
        inside.fill(Path(CGRect(x: cx - w * 0.12, y: by - h * 0.145, width: w * 0.48, height: h * 0.034)), with: .color(hex(0x7D725F)))
        for b in blocks {
            let rect = CGRect(x: lx + w * b[0], y: by - h * b[1], width: w * b[2], height: h * b[3])
            inside.fill(Path(rect), with: .color(hex(0x564E42)))
            with(inside, alpha: 0.45).stroke(Path(rect), with: .color(rgb(18, 16, 13)), lineWidth: 1)
        }
        inside.fill(s.arch, with: .color(hex(0x0C0A08)))
        if lp > 0.005 {
            let c = CGPoint(x: s.archX, y: s.archBottom - s.archH * 0.36)
            with(inside, alpha: lp).fill(s.arch, with: radial([
                (0, rgb(255, 255, 248)), (0.5, rgb(255, 228, 132)), (1, rgb(218, 152, 46, 235.0 / 255)),
            ], c, s.archW * 1.15))
        }
        if f.blood > 0.01 {
            let rw = s.archW * 0.48 * f.blood
            with(inside, alpha: 0.78 * f.blood).fill(Path(ellipseIn: CGRect(x: s.archX - rw, y: s.archBottom + 1 - h * 0.032, width: rw * 2, height: h * 0.064)),
                                                    with: .color(rgb(182, 22, 32)))
        }
        let sr = s.archW * 0.56
        let ex = cx + w * 0.258
        let sx = OpeningTimeline.lerp(s.archX, ex, f.stone)
        let sy = s.archBottom - sr * 0.94
        let rot = ((sx - s.archX) / sr) * 1.04
        if t > 3.25 && t < 5.4 {
            for d in s.dust {
                let dt = t - (3.25 + d[0])
                guard dt > 0, dt < d[4] else { continue }
                let dp = dt / d[4]
                let bx = OpeningTimeline.lerp(s.archX, ex, OpeningTimeline.inOutCubic(d[0] / 1.5))
                let p = CGPoint(x: bx + d[1] * dp, y: s.archBottom - 2 + d[2] * OpeningTimeline.outCubic(dp))
                with(inside, alpha: (1 - dp) * 0.34).fill(circle(p, d[3] * (0.6 + dp * 0.9)), with: .color(rgb(190, 176, 148)))
            }
        }
        with(inside, alpha: 0.35).fill(circle(CGPoint(x: sx + 2, y: sy + 3), sr * 1.04), with: .color(.black))
        var stone = inside
        stone.translateBy(x: sx, y: sy)
        stone.rotate(by: .radians(rot))
        stone.translateBy(x: -sx, y: -sy)
        let sc = CGPoint(x: sx, y: sy)
        stone.fill(circle(sc, sr), with: radial([(0, hex(0xD2CAB8)), (0.65, hex(0x9C9382)), (1, hex(0x625B4F))],
                                                 CGPoint(x: sx - sr * 0.25, y: sy - sr * 0.25), sr * 1.2))
        var cracks = Path()
        cracks.move(to: CGPoint(x: sx - sr * 0.65, y: sy - sr * 0.22)); cracks.addLine(to: CGPoint(x: sx + sr * 0.65, y: sy - sr * 0.16))
        cracks.move(to: CGPoint(x: sx - sr * 0.55, y: sy + sr * 0.12)); cracks.addLine(to: CGPoint(x: sx + sr * 0.55, y: sy + sr * 0.18))
        with(stone, alpha: 0.35).stroke(cracks, with: .color(rgb(65, 58, 48)), lineWidth: 1.2)
        with(stone, alpha: 0.76).fill(Path(ellipseIn: CGRect(x: sx - sr * 0.26, y: sy + sr * 0.35 - sr * 0.16, width: sr * 0.52, height: sr * 0.32)),
                                      with: .color(rgb(172, 26, 34)))
        if lp > 0.05 {
            var rimArc = Path()
            rimArc.addRelativeArc(center: sc, radius: sr - 1, startAngle: .degrees(111.6), delta: .degrees(136.8))
            with(stone, alpha: lp * 0.78).stroke(rimArc, with: .color(rgb(255, 240, 178)), lineWidth: 2.2)
        }

        guard lp > 0.005 else { return }
        let o = CGPoint(x: cx - w * 0.04, y: by - h * 0.35)
        for i in 0..<9 {
            let nm = Double(i) / 8 - 0.5
            let ang = -Double.pi / 2 + nm * 1.18 + sin(t * 1.25 + Double(i) * 0.9) * 0.02
            let len = l.h * (0.34 + 0.42 * lp) * (1 - abs(nm) * 0.28)
            let hw = 0.055 + Double(i % 2) * 0.038
            var beam = Path()
            beam.move(to: o)
            beam.addLine(to: CGPoint(x: o.x + cos(ang - hw) * len, y: o.y + sin(ang - hw) * len))
            beam.addLine(to: CGPoint(x: o.x + cos(ang + hw) * len, y: o.y + sin(ang + hw) * len))
            beam.closeSubpath()
            with(ctx, alpha: 1, blend: .screen).fill(beam, with: radial([
                (0, rgb(255, 248, 210, 0.34 * lp)), (0.45, rgb(255, 214, 118, 0.13 * lp)), (1, rgb(255, 214, 118, 0)),
            ], o, len))
        }
        if t > 3.35 {
            for m in s.motes {
                let mt = (t - 3.35 + m[5]).truncatingRemainder(dividingBy: 2.2)
                let mp = mt / 2.2
                let dist = mt * m[1] * lp
                let p = CGPoint(x: o.x + cos(m[0]) * dist + sin(t * m[3] + m[5]) * m[2] * mp, y: o.y + sin(m[0]) * dist)
                with(ctx, alpha: sin(mp * .pi) * lp * 0.95, blend: .screen).fill(circle(p, m[4]), with: .color(rgb(255, 246, 200)))
            }
        }
    }

    /** Light behind the dove once it opens its wings: a warm glow and slowly turning beams. */
    private static func glory(_ ctx: GraphicsContext, _ p: DoveModel.Pose, _ amount: Double, _ t: Double) {
        guard amount > 0.01 else { return }
        let c = CGPoint(x: p.x, y: p.y)
        let reach = p.scale * 2.6
        let screen = with(ctx, alpha: 1, blend: .screen)
        screen.fill(circle(c, reach), with: radial([
            (0, rgb(255, 248, 220, 0.55 * amount)), (0.35, rgb(255, 214, 128, 0.22 * amount)), (1, rgb(255, 200, 110, 0)),
        ], c, reach))
        let rot = t * 0.12
        for i in 0..<16 {
            let a = rot + Double(i) / 16 * 2 * .pi
            let hw = i % 2 == 1 ? 0.035 : 0.06
            let len = reach * (i % 2 == 1 ? 1.05 : 1.35)
            var beam = Path()
            beam.move(to: c)
            beam.addLine(to: CGPoint(x: c.x + cos(a - hw) * len, y: c.y + sin(a - hw) * len))
            beam.addLine(to: CGPoint(x: c.x + cos(a + hw) * len, y: c.y + sin(a + hw) * len))
            beam.closeSubpath()
            screen.fill(beam, with: radial([(0, rgb(255, 240, 190, 0.34 * amount)), (1, rgb(255, 214, 118, 0))], c, len))
        }
    }

    private static func poly(_ pts: [Double]) -> Path {
        var path = Path()
        guard pts.count >= 2 else { return path }
        path.move(to: CGPoint(x: pts[0], y: pts[1]))
        var i = 2
        while i + 1 < pts.count {
            path.addLine(to: CGPoint(x: pts[i], y: pts[i + 1]))
            i += 2
        }
        path.closeSubpath()
        return path
    }

    /** The dove: a warm aura, then tail, far wing, body, near wing and head, each feather with a fine golden edge. */
    private static func dove(_ ctx: GraphicsContext, _ d: DoveModel.Shape, _ p: DoveModel.Pose, _ alpha: Double) {
        guard alpha > 0.003 else { return }
        let c = CGPoint(x: p.x, y: p.y)
        let auraR = p.scale * 1.25
        let a = with(ctx, alpha: alpha)
        a.fill(circle(c, auraR), with: radial([
            (0, rgb(255, 240, 196, 140.0 / 255)), (0.45, rgb(255, 214, 128, 51.0 / 255)), (1, rgb(255, 200, 110, 0)),
        ], c, auraR))
        let edge = StrokeStyle(lineWidth: max(0.5, p.scale * 0.004), lineJoin: .round)
        let edgeCtx = with(ctx, alpha: 0.38 * alpha)
        func part(_ pt: DoveModel.Part) {
            let path = poly(pt.points)
            let k = pt.tone
            let b = k - (pt.under ? 0.04 : 0)
            // Whole channels, as Compose's Color(Int, Int, Int) does.
            a.fill(path, with: .color(rgb((255 * min(1, k + 0.02)).rounded(.towardZero), (250 * min(1, k)).rounded(.towardZero),
                                          (238 * min(1, b)).rounded(.towardZero))))
            edgeCtx.stroke(path, with: .color(rgb(168, 140, 92)), style: edge)
        }
        d.tail.forEach(part)
        d.farWing.forEach(part)
        a.fill(poly(d.body), with: .color(rgb(250, 246, 236)))
        d.nearWing.forEach(part)
        a.fill(circle(CGPoint(x: d.headX, y: d.headY), d.headR), with: .color(rgb(255, 253, 246)))
        a.fill(poly(d.beak), with: .color(rgb(212, 162, 124)))
        let eye = with(ctx, alpha: 0.85 * alpha)
        eye.fill(circle(CGPoint(x: d.eyes[0], y: d.eyes[1]), d.headR * 0.11), with: .color(rgb(58, 40, 26)))
        eye.fill(circle(CGPoint(x: d.eyes[2], y: d.eyes[3]), d.headR * 0.11), with: .color(rgb(58, 40, 26)))
    }
}
