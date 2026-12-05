import SwiftUI

// The Journey's landscapes come alive (JourneyLife.kt): trees sway, water ripples, birds and the dove cross the sky, a
// fire flickers by Abraham's tents, sheep graze in the land of the promise. Everything moves slowly and quietly, like
// breathing, and stands still with Reduce Motion. The motion is only drawn (a TimelineView feeding a Canvas), so no
// views are rebuilt while it plays.

/** The quiet moment the scenes show when they stand still: the dove mid-flight, the rainbow just out. */
let sceneStillT: Double = 7.5

/** The Journey's ambient clock in seconds, the same for every scene on screen. */
func sceneTime(_ date: Date) -> Double { sceneStillT + date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) }

/**
 * Hands its content the scene clock. It does not run with Reduce Motion (the scene then stands at `sceneStillT`), and
 * TimelineView pauses it by itself while it is off screen or the app is in the background.
 */
struct SceneClock<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var running = true
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        let live = running && !reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !live)) { timeline in
            content(live ? sceneTime(timeline.date) : sceneStillT)
        }
    }
}

/** A zone's painted landscape with its living details. */
struct LivingZoneScene: View {
    @Environment(\.agape) private var theme
    let zone: Zone
    /** False to let the picture rest on its still moment, so only the stop to play moves on the map. */
    var running = true

    var body: some View {
        let pal = zonePalette(zone, dark: theme.colors.isDark)
        SceneClock(running: running) { t in
            Canvas { ctx, size in drawLivingScene(ctx, size, zone, pal, t: t) }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/** The landscape of a zone at time `t`, with what lives behind and in front of its landmarks. */
func drawLivingScene(_ ctx: GraphicsContext, _ size: CGSize, _ zone: Zone, _ pal: ZonePalette, t: Double) {
    drawZoneScene(ctx, size, zone, pal, t: t,
                  behind: { c, s in LifePainter(ctx: c, size: s, t: t).behind(zone, pal) },
                  front: { c, s in LifePainter(ctx: c, size: s, t: t).front(zone, pal) })
}

/**
 * A small living touch on a stretch of the path's ground, on the edge away from the path: a butterfly in the garden,
 * waves and a leaping fish on the flood, a grazing sheep in the land, a lamp in the exile. Not every stretch has one.
 * `fade` dims it in the mist ahead.
 */
func drawGroundLife(_ ctx: GraphicsContext, _ size: CGSize, _ zone: Zone, _ pal: ZonePalette, seed: Int, t: Double, edgeX: CGFloat, fade: Double) {
    LifePainter(ctx: ctx, size: size, t: t).ground(zone, pal, seed: seed, edgeX: edgeX, fade: fade)
}

/** How far the flood's rainbow is out at `t`: rain, then the bow, then rain again, in a 24-second round. */
func floodBow(_ t: Double) -> Double {
    let k = sceneCycle(t, 24)
    return sceneEase(k, 0.38, 0.55) * (1 - sceneEase(k, 0.85, 0.95))
}

/** 0..1 within a repeating cycle of `period` seconds. */
func sceneCycle(_ t: Double, _ period: Double, _ offset: Double = 0) -> Double {
    let m = (t + offset).truncatingRemainder(dividingBy: period)
    return (m + period).truncatingRemainder(dividingBy: period) / period
}

/** Smooth rise from 0 at `a` to 1 at `b`. */
func sceneEase(_ x: Double, _ a: Double, _ b: Double) -> Double {
    let k = min(max((x - a) / (b - a), 0), 1)
    return k * k * (3 - 2 * k)
}

private func argb(_ v: UInt32) -> Color { Color(argb: v) }

/** Draws the living details in points. */
private struct LifePainter {
    let ctx: GraphicsContext
    let size: CGSize
    let t: Double

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    // MARK: Primitives

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private func s(_ v: Double) -> CGFloat { CGFloat(v) }

    private func circle(_ c: CGPoint, _ r: CGFloat, _ color: Color, in g: GraphicsContext? = nil) {
        (g ?? ctx).fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ ow: CGFloat, _ oh: CGFloat, _ color: Color, in g: GraphicsContext? = nil) {
        (g ?? ctx).fill(Path(ellipseIn: CGRect(x: x, y: y, width: ow, height: oh)), with: .color(color))
    }

    private func line(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ color: Color, round: Bool = false, in g: GraphicsContext? = nil) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        (g ?? ctx).stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: round ? .round : .butt))
    }

    private func glow(_ c: CGPoint, _ r: CGFloat, _ color: Color) {
        let g = Gradient(colors: [color, color.opacity(0)])
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .radialGradient(g, center: c, startRadius: 0, endRadius: r))
    }

    /** Android's drawArc(start 200°, sweep 140°) in the box: the top of a wave. */
    private func crest(_ box: CGRect, _ color: Color, _ width: CGFloat) {
        ctx.stroke(arcPath(box, start: 200, sweep: 140), with: .color(color), lineWidth: width)
    }

    private func spun(_ around: CGPoint, _ degrees: Double) -> GraphicsContext {
        var g = ctx
        g.translateBy(x: around.x, y: around.y)
        g.rotate(by: .degrees(degrees))
        g.translateBy(x: -around.x, y: -around.y)
        return g
    }

    // MARK: Small living things

    private func bird(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, flap: Double, _ color: Color) {
        let lift = sz * s(0.15 + 0.45 * flap)
        var p = Path()
        p.move(to: pt(x - sz, y - lift))
        p.addQuadCurve(to: pt(x, y), control: pt(x - sz * 0.45, y - lift * 1.2))
        p.addQuadCurve(to: pt(x + sz, y - lift), control: pt(x + sz * 0.45, y - lift * 1.2))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: sz * 0.2, lineCap: .round))
    }

    /** Birds gliding across the sky from left to right and around again. */
    private func flock(_ n: Int, y: CGFloat, size sz: CGFloat, _ color: Color, speed: Double = 0.035) {
        for i in 0..<n {
            let di = Double(i)
            let x = s(sceneCycle(t * speed, 1, di * 0.13) * 1.3 - 0.15) * w
            let yy = y + s(sin(t * 0.6 + di)) * sz * 0.8 + CGFloat(i) * sz * 0.9
            let flap = (sin(t * 5 + di * 1.3) + 1) / 2
            bird(x + CGFloat(i) * sz * 1.6, yy, sz * (1 - CGFloat(i) * 0.12), flap: flap, color)
        }
    }

    private func cloud(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        var p = Path()
        p.addEllipse(in: CGRect(x: x - r * 0.75 - r * 0.7, y: y + r * 0.15 - r * 0.7, width: r * 1.4, height: r * 1.4))
        p.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        p.addEllipse(in: CGRect(x: x + r * 0.85 - r * 0.75, y: y + r * 0.2 - r * 0.75, width: r * 1.5, height: r * 1.5))
        p.addRect(CGRect(x: x - r * 1.3, y: y + r * 0.1, width: r * 2.8, height: r * 0.75))
        ctx.fill(p, with: .color(color))
    }

    /** Clouds drifting slowly across the sky. */
    private func driftingClouds(_ color: Color, n: Int = 2, top: CGFloat = 0.12) {
        for i in 0..<n {
            let x = s(sceneCycle(t * 0.008, 1, Double(i) * 0.5) * 1.4 - 0.2) * w
            cloud(x, h * (top + CGFloat(i) * 0.1), h * (0.07 - CGFloat(i) * 0.012), color)
        }
    }

    /** A small flame that flickers, with its warm glow. */
    private func flame(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, seed: Double = 0) {
        let f = s(1 + 0.12 * sin(t * 9 + seed) + 0.08 * sin(t * 13.7 + seed * 2))
        let sway = s(sin(t * 3.1 + seed)) * sz * 0.12
        glow(pt(x, y - sz * 0.4), sz * 2.4 * f, argb(0xFFFFC46B).opacity(Double(0.45 + 0.1 * f)))
        var p = Path()
        p.move(to: pt(x - sz * 0.32, y))
        p.addQuadCurve(to: pt(x + sway, y - sz * 1.15 * f), control: pt(x - sz * 0.36, y - sz * 0.6 * f))
        p.addQuadCurve(to: pt(x + sz * 0.32, y), control: pt(x + sz * 0.36, y - sz * 0.55 * f))
        p.closeSubpath()
        ctx.fill(p, with: .color(argb(0xFFFFA43A)))
        circle(pt(x + sway * 0.3, y - sz * 0.3), sz * 0.14, argb(0xFFFFF1B8))
    }

    private func lamp(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, seed: Double) {
        var body = Path()
        body.move(to: pt(x - sz, y))
        body.addCurve(to: pt(x + sz * 0.9, y - sz * 0.3), control1: pt(x - sz, y - sz * 0.6), control2: pt(x + sz * 0.4, y - sz * 0.6))
        body.addLine(to: pt(x + sz * 1.1, y - sz * 0.35)); body.addLine(to: pt(x + sz * 0.9, y)); body.closeSubpath()
        ctx.fill(body, with: .color(argb(0xFFB0703F)))
        oval(x - sz * 0.5, y - sz * 0.42, sz * 0.7, sz * 0.2, argb(0xFF7A4526))
        flame(x + sz * 1.0, y - sz * 0.38, sz * 0.8, seed: seed)
    }

    private func sheep(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, seed: Double, fade: Double = 1) {
        // The head goes down to graze and comes up to look about, each sheep in its own time.
        let graze = s(sceneEase(sin(t * 0.5 + seed) * 0.5 + 0.5, 0.35, 0.65))
        let wool = argb(0xFFFBF7EC).opacity(fade)
        let dark = argb(0xFF3B2618).opacity(fade)
        oval(x - sz * 0.8, y + sz * 0.42, sz * 1.7, sz * 0.24, Color.black.opacity(0.13 * fade))
        line(pt(x - sz * 0.4, y), pt(x - sz * 0.4, y + sz * 0.5), sz * 0.12, dark)
        line(pt(x + sz * 0.4, y), pt(x + sz * 0.4, y + sz * 0.5), sz * 0.12, dark)
        for dx in [-0.4, 0, 0.4] as [CGFloat] { circle(pt(x + dx * sz, y - sz * 0.1), sz * 0.42, wool) }
        oval(x + sz * 0.55, y - sz * 0.45 + graze * sz * 0.6, sz * 0.42, sz * 0.3, dark)
    }

    /** A young deer by the river of Eden, bowing its head to drink now and then and looking up again. */
    private func deer(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat) {
        let drink = s(sceneEase(sin(t * 0.45 + 1.7) * 0.5 + 0.5, 0.3, 0.7))
        let coat = argb(0xFFB9824E), belly = argb(0xFFE8CFA6), dark = argb(0xFF5A3A22)
        oval(x - sz * 0.9, y + sz * 0.72, sz * 1.8, sz * 0.2, Color.black.opacity(0.13))
        // Slender legs.
        for lx in [-0.55, -0.38, 0.38, 0.55] as [CGFloat] { line(pt(x + lx * sz, y + sz * 0.1), pt(x + lx * sz, y + sz * 0.78), sz * 0.08, dark, round: true) }
        oval(x - sz * 0.75, y - sz * 0.25, sz * 1.5, sz * 0.62, coat)
        oval(x - sz * 0.5, y + sz * 0.08, sz * 1.0, sz * 0.24, belly)
        for (dx, dy) in [(-0.35, -0.05), (-0.1, -0.12), (0.15, -0.04)] as [(CGFloat, CGFloat)] {
            circle(pt(x + dx * sz, y + dy * sz), sz * 0.05, belly)
        }
        // The neck and head, lowered towards the water while it drinks.
        let headX = x + sz * (0.95 + 0.1 * drink), headY = y - sz * 0.62 + drink * sz * 0.95
        line(pt(x + sz * 0.55, y - sz * 0.1), pt(headX - sz * 0.1, headY + sz * 0.05), sz * 0.22, coat, round: true)
        oval(headX - sz * 0.22, headY - sz * 0.14, sz * 0.44, sz * 0.26, coat)
        circle(pt(headX + sz * 0.2, headY + sz * 0.02), sz * 0.05, dark)
        let ear = pt(headX - sz * 0.12, headY - sz * 0.1)
        oval(ear.x - sz * 0.08, ear.y - sz * 0.26, sz * 0.12, sz * 0.26, coat, in: spun(ear, -25 + 10 * Double(drink)))
        // A white tail flicking.
        let flick = s(sin(t * 3.2)) * sz * 0.04
        oval(x - sz * 0.86, y - sz * 0.22 + flick, sz * 0.16, sz * 0.2, belly)
    }

    /** A fish leaping out of the water in an arc every `period` seconds. */
    private func leapingFish(_ x: CGFloat, water: CGFloat, _ sz: CGFloat, period: Double, seed: Double) {
        let k = sceneCycle(t, period, seed)
        guard k <= 0.22 else { return }
        let p = k / 0.22
        let fx = x + s(p - 0.5) * sz * 4
        let fy = water - s(sin(p * .pi)) * sz * 2.2
        let g = spun(pt(fx, fy), -cos(p * .pi) * 50)
        oval(fx - sz * 0.6, fy - sz * 0.2, sz * 1.2, sz * 0.4, argb(0xFFB9C9D6), in: g)
        var tail = Path()
        tail.move(to: pt(fx - sz * 0.5, fy)); tail.addLine(to: pt(fx - sz * 0.9, fy - sz * 0.25)); tail.addLine(to: pt(fx - sz * 0.9, fy + sz * 0.25)); tail.closeSubpath()
        g.fill(tail, with: .color(argb(0xFF9DB0C0)))
        // The splash where it leaves and where it comes back.
        if p < 0.15 || p > 0.85 {
            let sx = p < 0.5 ? x - sz * 2 : x + sz * 2
            crest(CGRect(x: sx - sz * 0.7, y: water - sz * 0.3, width: sz * 1.4, height: sz * 0.6), .white.opacity(0.7), sz * 0.12)
        }
    }

    /** Fish moving slowly under the surface. */
    private func fishUnder(top: CGFloat, bottom: CGFloat, _ sz: CGFloat, _ color: Color) {
        for i in 0..<3 {
            let di = Double(i)
            let dir: CGFloat = i % 2 == 0 ? 1 : -1
            let k = s(sceneCycle(t * (0.025 + di * 0.007), 1, di * 0.37))
            let x = dir > 0 ? (k * 1.2 - 0.1) * w : ((1 - k) * 1.2 - 0.1) * w
            let y = top + (bottom - top) * (0.3 + 0.25 * CGFloat(i)) + s(sin(t * 1.3 + di)) * sz * 0.2
            let wag = s(sin(t * 8 + di)) * sz * 0.12
            oval(x - sz * 0.6, y - sz * 0.18, sz * 1.2, sz * 0.36, color)
            let back = x - dir * sz * 0.55
            var tail = Path()
            tail.move(to: pt(back, y)); tail.addLine(to: pt(back - dir * sz * 0.35, y - sz * 0.2 + wag)); tail.addLine(to: pt(back - dir * sz * 0.35, y + sz * 0.2 + wag)); tail.closeSubpath()
            ctx.fill(tail, with: .color(color))
        }
    }

    /** Light glinting on water: short strokes that come and go. */
    private func glints(top: CGFloat, bottom: CGFloat, _ n: Int, seed: UInt64) {
        var r = SeededRandom(seed: seed)
        for i in 0..<n {
            let x = CGFloat.random(in: 0..<1, using: &r) * w
            let y = top + CGFloat.random(in: 0..<1, using: &r) * (bottom - top)
            let len = h * (0.02 + CGFloat.random(in: 0..<1, using: &r) * 0.03)
            let speed = 1.2 + Double.random(in: 0..<1, using: &r)
            let offset = Double.random(in: 0..<1, using: &r) * 6
            let a = (sin(t * speed + offset) + 1) / 2
            let drift = s(sin(t * 0.7 + Double(i))) * len * 0.4
            line(pt(x - len + drift, y), pt(x + len, y), h * 0.008, .white.opacity(0.55 * a), round: true)
        }
    }

    /** A band of water with waves rolling along its surface. */
    private func rollingWater(top: CGFloat, _ color: Color, speed: Double = 0.6) {
        let crestH = h * 0.018
        var p = Path()
        p.move(to: pt(0, h)); p.addLine(to: pt(0, top))
        let n = 24
        for i in 0...n {
            let di = Double(i)
            let x = w * CGFloat(i) / CGFloat(n)
            let y = top + s(sin(di * 0.9 + t * speed * 2)) * crestH + s(sin(di * 0.37 - t * speed)) * crestH * 0.6
            p.addLine(to: pt(x, y))
        }
        p.addLine(to: pt(w, h)); p.closeSubpath()
        ctx.fill(p, with: .linearGradient(Gradient(colors: [color.blend(.white, 0.2), color]), startPoint: pt(0, top), endPoint: pt(0, h)))
        // White crests riding the waves.
        for i in 0..<7 {
            let x = s(sceneCycle(t * 0.03 * speed, 1, Double(i) / 7) * 1.2 - 0.1) * w
            let y = top + h * 0.03 + CGFloat(i % 3) * (h - top) * 0.25
            crest(CGRect(x: x - h * 0.04, y: y - h * 0.015, width: h * 0.08, height: h * 0.035), .white.opacity(0.5), h * 0.008)
        }
    }

    private func rain(_ time: Double, strength: Double) {
        guard strength > 0.01 else { return }
        var r = SeededRandom(seed: 11)
        for _ in 0..<46 {
            let x0 = CGFloat.random(in: 0..<1, using: &r) * w
            let speed = 0.9 + Double.random(in: 0..<1, using: &r) * 0.5
            let start = Double.random(in: 0..<1, using: &r)
            let y = s((start + time * speed).truncatingRemainder(dividingBy: 1)) * h * 1.1 - h * 0.1
            line(pt(x0 + y * 0.12, y), pt(x0 + y * 0.12 + h * 0.012, y + h * 0.07), h * 0.006, argb(0xFFDDE8F2).opacity(0.55 * strength), round: true)
        }
    }

    private func rainbow(_ alpha: Double) {
        guard alpha > 0.01 else { return }
        let colors: [UInt32] = [0xFFE85A4F, 0xFFF29B38, 0xFFF6D24A, 0xFF6CC070, 0xFF4FA9D8, 0xFF6B6CC9, 0xFF9B5FC0]
        for (i, c) in colors.enumerated() {
            let r = w * 0.36 - CGFloat(i) * h * 0.022
            let box = CGRect(x: w * 0.5 - r, y: h * 0.82 - r, width: r * 2, height: r * 2)
            ctx.stroke(arcPath(box, start: 180, sweep: 180), with: .color(argb(c).opacity(0.55 * alpha)), lineWidth: h * 0.022)
        }
    }

    private func camel(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, _ color: Color) {
        let step = s(sin(t * 2.2)) * sz * 0.12
        line(pt(x - sz * 0.5, y), pt(x - sz * 0.5 + step, y + sz * 0.8), sz * 0.1, color)
        line(pt(x + sz * 0.45, y), pt(x + sz * 0.45 - step, y + sz * 0.8), sz * 0.1, color)
        oval(x - sz * 0.75, y - sz * 0.35, sz * 1.5, sz * 0.55, color)
        circle(pt(x - sz * 0.05, y - sz * 0.38), sz * 0.32, color)
        line(pt(x + sz * 0.6, y - sz * 0.1), pt(x + sz * 0.95, y - sz * 0.75), sz * 0.16, color, round: true)
        oval(x + sz * 0.85, y - sz * 0.9, sz * 0.4, sz * 0.22, color)
    }

    private func butterfly(_ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, time: Double, _ color: Color, alpha: Double = 1) {
        let open = s(0.35 + 0.65 * abs(sin(time * 7)))
        let c = color.opacity(alpha)
        oval(x - sz * open, y - sz * 0.55, sz * open, sz * 0.7, c)
        oval(x, y - sz * 0.55, sz * open, sz * 0.7, c)
        oval(x - sz * 0.7 * open, y, sz * 0.7 * open, sz * 0.45, color.opacity(alpha * 0.8))
        oval(x, y, sz * 0.7 * open, sz * 0.45, color.opacity(alpha * 0.8))
        line(pt(x, y - sz * 0.5), pt(x, y + sz * 0.4), sz * 0.12, argb(0xFF3B2618).opacity(alpha), round: true)
    }

    private func twinkle(_ n: Int, seed: UInt64, bottom: CGFloat) {
        var r = SeededRandom(seed: seed)
        for _ in 0..<n {
            let x = CGFloat.random(in: 0..<1, using: &r) * w
            let y = CGFloat.random(in: 0..<1, using: &r) * bottom
            let speed = 1.5 + Double.random(in: 0..<1, using: &r) * 2
            let offset = Double.random(in: 0..<1, using: &r) * 6.28
            let a = (sin(t * speed + offset) + 1) / 2
            let sz = h * (0.004 + CGFloat.random(in: 0..<1, using: &r) * 0.005)
            let c = argb(0xFFFFF4C2).opacity(0.25 + 0.75 * a)
            let arm = sz * (1 + s(a))
            line(pt(x - arm, y), pt(x + arm, y), sz * 0.35, c, round: true)
            line(pt(x, y - arm), pt(x, y + arm), sz * 0.35, c, round: true)
        }
    }

    private func sunbeams(_ at: CGPoint, _ color: Color) {
        for i in 0..<6 {
            let a = (100 + Double(i) * 16) * .pi / 180
            let alpha = 0.07 + 0.05 * sin(t * 0.5 + Double(i) * 1.1)
            let len = h * 1.4
            line(at, pt(at.x + s(cos(a)) * len, at.y + s(sin(a)) * len), h * 0.07, color.opacity(alpha), round: true)
        }
    }

    // MARK: The scenes' life

    /** Over the ground, under the landmarks. */
    func behind(_ zone: Zone, _ pal: ZonePalette) {
        switch zone {
        case .eden:
            // The river of Eden along the foot of the garden, glinting, and a young deer drinking from it.
            let top = h * 0.9
            rollingWater(top: top, pal.water, speed: 0.4)
            glints(top: top, bottom: h, 8, seed: 3)
            deer(w * 0.36, h * 0.8, h * 0.075)
        case .flood:
            // The rainbow of the covenant comes out behind the ark when the rain stops (see the front layer).
            rainbow(floodBow(t))
            rollingWater(top: h * 0.8, pal.water, speed: 0.8)
            leapingFish(w * 0.62, water: h * 0.84, h * 0.035, period: 6.5, seed: 0)
            leapingFish(w * 0.2, water: h * 0.9, h * 0.03, period: 9, seed: 3.4)
        case .babel:
            camel(w * 0.62 + s(sin(t * 0.05)) * w * 0.03, h * 0.55, h * 0.05, pal.far.blend(.black, 0.35))
        case .egypt:
            // The pillar of cloud by day and of fire by night (Exodus 13:21), far off on the horizon.
            let px = w * 0.4
            if pal.night {
                let f = 0.85 + 0.15 * sin(t * 3)
                let column = Path(CGRect(x: px - h * 0.03, y: h * 0.1, width: h * 0.06, height: h * 0.5))
                ctx.fill(column, with: .linearGradient(Gradient(colors: [.clear, argb(0xFFFF9A3C).opacity(0.6 * f)]), startPoint: pt(0, h * 0.1), endPoint: pt(0, h * 0.6)))
                glow(pt(px, h * 0.5), h * 0.2, argb(0x66FFB347))
            } else {
                // A soft column of cloud, rising and stirring gently.
                let column = Path(CGRect(x: px - h * 0.035, y: h * 0.08, width: h * 0.07, height: h * 0.52))
                ctx.fill(column, with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.45)]), startPoint: pt(0, h * 0.08), endPoint: pt(0, h * 0.6)))
                for i in 0..<9 {
                    let y = h * (0.58 - CGFloat(i) * 0.055)
                    let dx = s(sin(t * 0.35 + Double(i) * 0.8)) * h * 0.012
                    circle(pt(px + dx, y), h * (0.05 - CGFloat(i) * 0.002), .white.opacity(0.22))
                }
            }
            // The Nile along the bottom, rippling.
            rollingWater(top: h * 0.92, pal.water, speed: 0.35)
            glints(top: h * 0.92, bottom: h, 6, seed: 5)
        case .land:
            // The Temple's warm glow over the city, and the flocks on the hillside.
            let city = scenePropBox(size, 1)
            let k = 0.8 + 0.2 * sin(t * 0.7)
            glow(pt(city.at.x + city.side * 0.5, city.at.y + city.side * 0.4), city.side * 0.45, argb(0xFFFFD27A).opacity(0.4 * k))
            sheep(w * 0.34, h * 0.84, h * 0.05, seed: 0)
            sheep(w * 0.42, h * 0.88, h * 0.055, seed: 2.3)
            sheep(w * 0.62, h * 0.83, h * 0.045, seed: 4.1)
        case .exile:
            break
        case .galilee:
            fishUnder(top: h * 0.82, bottom: h, h * 0.045, pal.water.blend(.black, 0.25).opacity(0.6))
            glints(top: h * 0.8, bottom: h, 7, seed: 9)
        case .church:
            glints(top: h * 0.8, bottom: h, 7, seed: 13)
        }
    }

    /** In front of everything. */
    func front(_ zone: Zone, _ pal: ZonePalette) {
        let birdColor = pal.night ? argb(0x88E6E2D0) : argb(0x99384A5E)
        switch zone {
        case .eden:
            sunbeams(pt(w * 0.86, h * 0.24), argb(0xFFFFF3C4))
            flock(2, y: h * 0.22, size: h * 0.03, birdColor)
            butterfly(w * 0.22 + s(sin(t * 0.7)) * w * 0.05, h * 0.7 + s(sin(t * 1.3)) * h * 0.06, h * 0.025, time: t, argb(0xFFF6C744), alpha: 0.8)
        case .flood:
            // The rain gives way to the rainbow, and the dove comes with the olive leaf (Genesis 8–9).
            let k = sceneCycle(t, 24)
            let rainK = 1 - sceneEase(k, 0.3, 0.45) + sceneEase(k, 0.92, 1)
            rain(t * 0.9, strength: rainK)
            if floodBow(t) > 0.2 {
                let p = s(sceneEase(k, 0.42, 0.82))
                let side = h * 0.22
                drawDoveAt(ctx, at: pt(-side + p * (w + side * 2), h * 0.18 + s(sin(t * 1.5)) * h * 0.03), side: side)
            }
        case .babel:
            // The stars of the promise (Genesis 15:5), clouds drifting and the fire before the tents.
            twinkle(14, seed: 4, bottom: h * 0.45)
            driftingClouds(.white.opacity(pal.night ? 0.12 : 0.35), n: 1, top: 0.3)
            let tent = scenePropBox(size, 0)
            flame(tent.at.x - tent.side * 0.02, h * 0.96, h * 0.07)
        case .egypt:
            driftingClouds(.white.opacity(pal.night ? 0.12 : 0.5), n: 1)
            flock(3, y: h * 0.2, size: h * 0.025, birdColor, speed: 0.028)
        case .land:
            driftingClouds(.white.opacity(pal.night ? 0.12 : 0.7))
        case .exile:
            // A dramatic amber dusk with clouds passing, and a lamp burning by the waters of Babylon.
            driftingClouds(argb(0xFFFFE1C0).opacity(pal.night ? 0.12 : 0.55), n: 2, top: 0.14)
            let fire = scenePropBox(size, 1)
            let k = 0.85 + 0.15 * sin(t * 6) + 0.05 * sin(t * 11)
            glow(pt(fire.at.x + fire.side * 0.5, fire.at.y + fire.side * 0.62), fire.side * 0.55, argb(0xFFFF8A3C).opacity(0.45 * k))
            lamp(w * 0.42, h * 0.96, h * 0.05, seed: 1)
        case .galilee:
            let side = h * 0.18
            let p = s(sceneCycle(t * 0.04, 1, 0.3))
            drawDoveAt(ctx, at: pt(-side + p * (w + side * 2), h * 0.16 + s(sin(t * 1.2)) * h * 0.025), side: side)
            // An olive branch hanging into the picture from the top corner, stirring in the breeze.
            let branch = spun(.zero, sin(t * 0.9) * 3)
            line(pt(0, h * 0.02), pt(w * 0.2, h * 0.12), h * 0.012, argb(0xFF6B4E2A), round: true, in: branch)
            for i in 0..<6 {
                let x = w * (0.03 + CGFloat(i) * 0.03)
                let y = h * (0.035 + CGFloat(i) * 0.015)
                var leaf = branch
                leaf.translateBy(x: x, y: y)
                leaf.rotate(by: .degrees(i % 2 == 0 ? -30 : 30))
                leaf.translateBy(x: -x, y: -y)
                oval(x, y - h * 0.012, h * 0.07, h * 0.024, argb(0xFF7D8F4C), in: leaf)
            }
        case .church:
            sunbeams(pt(w * 0.14, h * 0.24), argb(0xFFFFF3C4))
            flock(2, y: h * 0.28, size: h * 0.022, birdColor, speed: 0.03)
            let col = scenePropBox(size, 1)
            lamp(col.at.x + col.side * 0.18, h * 0.97, h * 0.045, seed: 0.5)
            lamp(col.at.x + col.side * 0.72, h * 0.97, h * 0.045, seed: 2.2)
        }
    }

    /** The small living touch on a stretch of the path (see `drawGroundLife`). */
    func ground(_ zone: Zone, _ pal: ZonePalette, seed: Int, edgeX: CGFloat, fade: Double) {
        guard fade > 0.05 else { return }
        let y = h * 0.62
        let sz: CGFloat = 12
        let phase = Double(seed & 0xFF) / 40
        switch zone {
        case .flood:
            // The whole flood is water: crests drift along every stretch.
            for i in 0..<4 {
                let x = s(sceneCycle(t * 0.02, 1, Double(i) / 4 + phase) * 1.2 - 0.1) * w
                let yy = h * (0.2 + CGFloat(i) * 0.2)
                crest(CGRect(x: x - sz, y: yy - sz * 0.3, width: sz * 2, height: sz * 0.8), .white.opacity(0.4 * fade), 2)
            }
            if seed % 3 == 0 { leapingFish(edgeX, water: y, sz * 0.6, period: 7, seed: phase) }
        default:
            guard seed % 2 == 0 else { return }
            switch zone {
            case .eden, .galilee:
                let color = zone == .eden ? argb(0xFFF28DB2) : argb(0xFFF6C744)
                butterfly(edgeX + s(sin(t * 0.8 + phase)) * sz * 1.6, y + s(sin(t * 1.4 + phase)) * sz, sz * 0.55, time: t + phase, color, alpha: 0.85 * fade)
            case .land:
                sheep(edgeX, y, sz * 0.9, seed: phase, fade: fade)
            case .babel, .egypt:
                // Sand drifting in the wind.
                for i in 0..<3 {
                    let k = sceneCycle(t * 0.25, 1, Double(i) / 3 + phase)
                    let x = edgeX - sz * 2 + s(k) * sz * 4
                    let yy = y + CGFloat(i) * sz * 0.6
                    line(pt(x, yy), pt(x + sz * 1.2, yy - sz * 0.1), 2, pal.ground.blend(.white, 0.5).opacity(0.6 * fade * sin(k * .pi)), round: true)
                }
            case .exile, .church:
                if fade > 0.6 { lamp(edgeX - sz * 0.5, y + sz, sz * 0.9, seed: phase) }
            case .flood:
                break
            }
        }
    }
}
