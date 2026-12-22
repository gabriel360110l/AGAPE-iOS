import SwiftUI

/** Where the knots of the rope lie, in parts of the picture's width (PrayerRopeScreen.kt). Pure, so it is unit-tested. */
enum RopeGeometry {
    /** The picture is a little taller than wide, for the cross and the tassel below the ring. */
    static let height = 1.10
    static let centreY = 0.44
    static let radius = 0.39
    /** Six o'clock, where the cross hangs and the round begins. */
    static let startDegrees = 90.0

    /** The turn from the cross to knot `knot` of `total`, in degrees; negative, for the rope runs anticlockwise. */
    static func sweep(_ knot: Double, _ total: Int) -> Double { -(knot / Double(total + 1)) * 360 }
}

/**
 * The prayer rope as a ring of braided wool knots (RopeRing in PrayerRopeScreen.kt): each prayed knot turns to antique
 * gold, a golden thread runs with the prayer from the cross at the foot, anticlockwise, and the knot being prayed has
 * a soft halo. Markers are a little larger. The cross of the reader's Church hangs below with a wool tassel.
 * `progress` animates, so the thread and the halo glide from knot to knot.
 */
struct RopeRing: View, Animatable {
    var progress: Double
    let total: Int
    let every: Int
    let tradition: Tradition
    let dark: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private var wool: Color { Color(argb: dark ? 0xFF3E3631 : 0xFF6B5D52) }
    private var woolLight: Color { Color(argb: dark ? 0xFF62554D : 0xFF8C7C6F) }
    private var woolShadow: Color { Color(argb: dark ? 0xFF1A1614 : 0xFF3F352E) }
    private var cord: Color { Color(argb: dark ? 0xFF2B2521 : 0xFF8B7D70) }

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let c = CGPoint(x: w / 2, y: w * RopeGeometry.centreY)
            let r = w * RopeGeometry.radius
            glow(ctx, c, r * 1.24)
            ctx.stroke(disc(c, r), with: .color(cord), lineWidth: 3.2)
            ctx.stroke(disc(c, r), with: .color(woolLight.opacity(0.28)), lineWidth: 1)
            thread(ctx, c, r)
            knots(ctx, c, r)
            pendant(ctx, CGPoint(x: c.x, y: c.y + r), r)
        }
        .aspectRatio(1 / RopeGeometry.height, contentMode: .fit)
    }

    private func disc(_ c: CGPoint, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    /** Candlelight in the middle of the ring. */
    private func glow(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double) {
        let g = Gradient(stops: [
            .init(color: Gold.gold.opacity(dark ? 0.17 : 0.11), location: 0),
            .init(color: Gold.deep.opacity(dark ? 0.06 : 0.04), location: 0.55),
            .init(color: Gold.deep.opacity(0), location: 1),
        ])
        ctx.fill(disc(c, r), with: .radialGradient(g, center: c, startRadius: 0, endRadius: r))
    }

    /** The golden thread through the prayed knots. */
    private func thread(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double) {
        guard progress > 0.01 else { return }
        let start = Angle.degrees(RopeGeometry.startDegrees)
        var arc = Path()
        arc.addArc(center: c, radius: r, startAngle: start, endAngle: start + .degrees(RopeGeometry.sweep(progress, total)), clockwise: true)
        ctx.stroke(arc, with: .color(Gold.deep.opacity(0.45)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        ctx.stroke(arc, with: .color(Gold.pale.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }

    private func point(_ knot: Double, _ c: CGPoint, _ r: Double) -> CGPoint {
        let a = (RopeGeometry.startDegrees + RopeGeometry.sweep(knot, total)) * .pi / 180
        return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
    }

    private func knots(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double) {
        let spacing = 2 * .pi * r / Double(total + 1)
        let base = min(max(spacing * 0.40, 3.2), 10)
        if progress > 0.01 {
            // The halo travels with the thread.
            let p = point(progress, c, r), h = base * 3.4
            let halo = Gradient(stops: [
                .init(color: Gold.pale.opacity(0.58), location: 0),
                .init(color: Gold.gold.opacity(0.24), location: 0.45),
                .init(color: Gold.gold.opacity(0), location: 1),
            ])
            ctx.fill(disc(p, h), with: .radialGradient(halo, center: p, startRadius: 0, endRadius: h))
        }
        let current = Int(progress.rounded())
        for i in 1...total {
            let marker = PrayerRope.isMarker(i, every: every)
            knot(ctx, point(Double(i), c, r), marker ? base * 1.38 : base,
                 turn: RopeGeometry.startDegrees + RopeGeometry.sweep(Double(i), total) + 90,
                 prayed: i <= current, current: i == current, marker: marker)
        }
    }

    /** One knot: a shaded ball with the crossed strands of the braid. */
    private func knot(_ ctx: GraphicsContext, _ p: CGPoint, _ r: Double, turn: Double, prayed: Bool, current: Bool, marker: Bool) {
        ctx.fill(disc(CGPoint(x: p.x, y: p.y + r * 0.22), r * 1.04), with: .color(.black.opacity(dark ? 0.42 : 0.18)))
        let light = CGPoint(x: p.x - r * 0.30, y: p.y - r * 0.32)
        let body = prayed
            ? Gradient(stops: [.init(color: Gold.lit, location: 0), .init(color: Gold.gold, location: 0.42),
                               .init(color: Gold.deep, location: 0.88), .init(color: Gold.bronze, location: 1)])
            : Gradient(stops: [.init(color: woolLight, location: 0), .init(color: wool, location: 0.52), .init(color: woolShadow, location: 1)])
        ctx.fill(disc(p, r), with: .radialGradient(body, center: light, startRadius: 0, endRadius: r * 1.75))

        var g = ctx
        g.translateBy(x: p.x, y: p.y)
        g.rotate(by: .degrees(turn))
        let d = r * 0.58
        let width = max(r * 0.18, 0.75)
        var strands = Path()
        strands.move(to: CGPoint(x: -d, y: -d * 0.45)); strands.addLine(to: CGPoint(x: d, y: d * 0.45))
        strands.move(to: CGPoint(x: -d, y: d * 0.45)); strands.addLine(to: CGPoint(x: d, y: -d * 0.45))
        var shine = Path()
        shine.move(to: CGPoint(x: -d * 0.7, y: -d * 0.75)); shine.addLine(to: CGPoint(x: d * 0.7, y: -d * 0.08))
        g.stroke(strands, with: .color(prayed ? Color(argb: 0xFF7D5817).opacity(0.52) : woolShadow.opacity(0.72)),
                 style: StrokeStyle(lineWidth: width, lineCap: .round))
        g.stroke(shine, with: .color(prayed ? Gold.pale.opacity(0.60) : woolLight.opacity(0.36)),
                 style: StrokeStyle(lineWidth: width * 0.7, lineCap: .round))

        if current {
            ctx.stroke(disc(p, r + 2.2), with: .color(Gold.pale.opacity(0.92)), lineWidth: 1.4)
        } else if marker {
            ctx.stroke(disc(p, r + 1.4), with: .color(Gold.gold.opacity(0.78)), lineWidth: 1)
        }
    }

    /** The golden ring, the cross and the wool tassel at the foot of the rope. */
    private func pendant(_ ctx: GraphicsContext, _ foot: CGPoint, _ r: Double) {
        let x = foot.x
        let bail = 3.2
        let bailY = foot.y + r * 0.08
        line(ctx, foot, CGPoint(x: x, y: bailY - bail), progress > 0.5 ? Gold.gold : cord, 2.4)
        ctx.stroke(disc(CGPoint(x: x, y: bailY), bail), with: .color(Gold.gold), lineWidth: 1.4)

        let w = r * 0.24, h = w * 1.33
        let box = CGRect(x: x - w / 2, y: bailY + bail, width: w, height: h)
        let cross = EmblemCross.path(tradition, in: box)
        ctx.fill(cross.offsetBy(dx: 0, dy: 1.5), with: .color(.black.opacity(dark ? 0.45 : 0.16)))
        ctx.fill(cross, with: .linearGradient(Gradient(colors: [Gold.pale, Gold.gold, Gold.deep]),
                                              startPoint: CGPoint(x: x, y: box.minY), endPoint: CGPoint(x: x, y: box.maxY)))
        ctx.stroke(cross, with: .color(Gold.bronze.opacity(0.55)), lineWidth: 0.6)

        let top = box.maxY + 1
        line(ctx, CGPoint(x: x, y: top), CGPoint(x: x, y: top + 3), wool, 2.2)
        ctx.fill(disc(CGPoint(x: x, y: top + 3.5), 2.2), with: .color(Gold.deep))
        for s in 0..<7 {
            let spread = Double(s - 3) / 3
            let end = CGPoint(x: x + spread * r * 0.065, y: top + r * 0.20 + (1 - abs(spread)) * 2)
            line(ctx, CGPoint(x: x + spread * 1.5, y: top + 4), end, s % 2 == 0 ? wool : woolLight.opacity(0.78), 1.35)
        }
    }

    private func line(_ ctx: GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ color: Color, _ width: Double) {
        var p = Path()
        p.move(to: a); p.addLine(to: b)
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

/** A ring of small gilded beads, every `group`th one larger: the ring of the marks below. */
private func drawBeadRing(_ ctx: GraphicsContext, centre: CGPoint, radius: Double, count: Int, group: Int, bead: Double, large: Double) {
    let ring = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    ctx.stroke(ring, with: .color(Gold.deep.opacity(0.36)), lineWidth: 1.3)
    let metal = Gradient(colors: [Gold.pale, Gold.gold, Gold.deep])
    for i in 0..<count {
        let a = Double.pi / 2 - (Double(i) + 0.5) / Double(count + 1) * 2 * .pi
        let p = CGPoint(x: centre.x + cos(a) * radius, y: centre.y + sin(a) * radius)
        let r = i % group == group - 1 ? large : bead
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(metal, center: CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.3), startRadius: 0, endRadius: r * 1.6))
    }
}

/** A small rope with the gilded cross of the reader's Church, the Chotki's mark on cards (RopeMark). */
struct ChotkiMark: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tradition = model.tradition
        Canvas { ctx, size in
            let m = min(size.width, size.height)
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.38)
            drawBeadRing(ctx, centre: centre, radius: m * 0.30, count: 24, group: 6, bead: m * 0.034, large: m * 0.052)
            let top = centre.y + m * 0.30 + m * 0.04
            let h = size.height - top, w = h * 0.77
            let box = CGRect(x: centre.x - w / 2, y: top, width: w, height: h)
            ctx.fill(EmblemCross.path(tradition, in: box),
                     with: .linearGradient(Gradient(colors: [Gold.pale, Gold.gold, Gold.deep]),
                                           startPoint: CGPoint(x: centre.x, y: box.minY), endPoint: CGPoint(x: centre.x, y: box.maxY)))
        }
        .accessibilityHidden(true)
    }
}

/** A small ring of gilded beads with a cross, the Rosary's mark on cards. */
struct RosaryMark: View {
    var body: some View {
        Canvas { ctx, size in
            let m = min(size.width, size.height)
            let radius = m * 0.30, bead = m * 0.036
            let centre = CGPoint(x: size.width / 2, y: size.height * 0.40)
            drawBeadRing(ctx, centre: centre, radius: radius, count: 20, group: 5, bead: bead, large: bead * 1.45)
            var cross = Path()
            cross.move(to: CGPoint(x: centre.x, y: centre.y + radius)); cross.addLine(to: CGPoint(x: centre.x, y: size.height * 0.92))
            cross.move(to: CGPoint(x: centre.x - bead * 2.4, y: size.height * 0.80)); cross.addLine(to: CGPoint(x: centre.x + bead * 2.4, y: size.height * 0.80))
            ctx.stroke(cross, with: .color(Gold.gold), lineWidth: 1.6)
        }
        .accessibilityHidden(true)
    }
}
