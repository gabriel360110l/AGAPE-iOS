import SwiftUI

// The painted banners above the Bible chapters (ChapterArt.kt). They borrow the landscapes and landmarks of the Bible
// Journey, so the reader and the game share one world, and add the signs of their own stretch of Scripture: the
// burning bush, Sinai, David's harp, the scroll and the lamp, the empty tomb. Like the Journey's pictures they keep
// their own warm colours and turn to dusk in dark mode. They are decoration only: VoiceOver passes over them.

extension ChapterScene {
    /** The Journey landscape whose colours a banner borrows. */
    var zone: Zone {
        switch self {
        case .eden: .eden
        case .flood: .flood
        case .tents: .babel
        case .joseph, .burningBush, .sinai: .egypt
        case .land, .psalms, .wisdom, .pascha: .land
        case .prophets: .exile
        case .galilee: .galilee
        case .acts, .epistles, .revelation: .church
        }
    }
}

/** The banner above verse 1 of a chapter: a wide painted scene with rounded corners. */
struct ChapterBanner: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let book: String
    let chapter: Int
    var height: CGFloat = 148

    var body: some View {
        let scene = ChapterScenes.of(book, chapter)
        let pal = zonePalette(scene.zone, dark: theme.colors.isDark)
        let tradition = model.tradition
        Canvas(rendersAsynchronously: true) { ctx, size in
            ChapterPainter(ctx: ctx, w: size.width, h: size.height, pal: pal).draw(scene, tradition)
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHidden(true)
    }
}

/** A thin gold rule with the tradition's cross in the middle, between the parts of the chapter page. */
struct CrossDivider: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    var width: CGFloat = 140

    var body: some View {
        let color = theme.colors.accent
        let tradition = model.tradition
        Canvas { ctx, size in
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            let gap: CGFloat = 13
            var left = Path(); left.move(to: CGPoint(x: 0, y: mid.y)); left.addLine(to: CGPoint(x: mid.x - gap, y: mid.y))
            var right = Path(); right.move(to: CGPoint(x: mid.x + gap, y: mid.y)); right.addLine(to: CGPoint(x: size.width, y: mid.y))
            ctx.stroke(left, with: .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: .zero, endPoint: CGPoint(x: mid.x - gap, y: 0)), lineWidth: 1)
            ctx.stroke(right, with: .linearGradient(Gradient(colors: [color, color.opacity(0)]), startPoint: CGPoint(x: mid.x + gap, y: 0), endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 1)
            let s = size.height
            ctx.fill(CrossShape(tradition: tradition).path(in: CGRect(x: mid.x - s / 2, y: mid.y - s / 2, width: s, height: s)), with: .color(color))
        }
        .frame(width: width, height: 22)
        .accessibilityHidden(true)
    }
}

private enum ChapterInk {
    static let flame = Color(argb: 0xFFFFB347)
    static let flameCore = Color(argb: 0xFFFFF1B8)
    static let wood = Color(argb: 0xFF8B5A2B)
    static let woodDark = Color(argb: 0xFF5E3A1A)
    static let parchment = Color(argb: 0xFFF6E9C8)
    static let parchmentShade = Color(argb: 0xFFDCC79A)
    static let gold = Color(argb: 0xFFE9B949)
    static let goldDeep = Color(argb: 0xFFA77A1E)
    static let stone = Color(argb: 0xFFD9C9A6)
    static let stoneShade = Color(argb: 0xFFB09A72)
    static let leaf = Color(argb: 0xFF4E8F43)
    static let olive = Color(argb: 0xFF7D8F4C)
    static let sunny = Color(argb: 0xFFFFE08A)
    static let birdInk = Color(argb: 0x99384A5E)
    static let dark = Color(argb: 0xFF3B2618)
}

/** Draws a scene over the whole canvas, in points. */
private struct ChapterPainter {
    let ctx: GraphicsContext
    let w: CGFloat
    let h: CGFloat
    let pal: ZonePalette

    typealias I = ChapterInk

    func draw(_ scene: ChapterScene, _ tradition: Tradition) {
        let night = pal.night
        // Sky: the scene's own light (dawn for the Resurrection, dusk for the prophets, a starry evening for Abraham).
        var sky: [Color] = [pal.skyTop, pal.skyLow]
        if scene == .pascha {
            sky = [Color(argb: 0xFF9DB7E0).blend(pal.skyTop, night ? 0.75 : 0.3), Color(argb: 0xFFFFC9A8).blend(pal.skyLow, night ? 0.6 : 0.2)]
        } else if scene == .revelation {
            sky = [pal.skyTop, Color(argb: 0xFFFFE6A8).blend(pal.skyLow, night ? 0.6 : 0.1)]
        }
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.8)))
        if night || scene == .tents || scene == .revelation { stars(scene == .tents ? 46 : 22, seed: scene.rawValue) }

        switch scene {
        case .eden: eden()
        case .flood: flood()
        case .tents: tents()
        case .joseph: joseph()
        case .burningBush: burningBush()
        case .sinai: sinai()
        case .land: land()
        case .psalms: psalms()
        case .wisdom: wisdom()
        case .prophets: prophets()
        case .galilee: galilee()
        case .pascha: pascha(tradition)
        case .acts: acts()
        case .epistles: epistles()
        case .revelation: revelation()
        }
        // A warm veil and a soft vignette, so every scene sits quietly above the text.
        let all = Path(CGRect(x: 0, y: 0, width: w, height: h))
        let veil = Gradient(colors: [Color(argb: 0x14FFD27A), .clear, Color(argb: 0x22000000)])
        ctx.fill(all, with: .linearGradient(veil, startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        let vignette = Gradient(colors: [.clear, Color(argb: 0x26000000)])
        ctx.fill(all, with: .radialGradient(vignette, center: CGPoint(x: w / 2, y: h * 0.45), startRadius: 0, endRadius: w * 0.75))
    }

    // MARK: Building blocks

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func circle(_ c: CGPoint, _ r: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func glow(_ c: CGPoint, _ r: CGFloat, _ color: Color) {
        let g = Gradient(colors: [color, color.opacity(0)])
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(g, center: c, startRadius: 0, endRadius: r))
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ ow: CGFloat, _ oh: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: ow, height: oh)), with: .color(color))
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ rw: CGFloat, _ rh: CGFloat, _ color: Color) {
        ctx.fill(Path(CGRect(x: x, y: y, width: rw, height: rh)), with: .color(color))
    }

    private func line(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ color: Color, round: Bool = false) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: round ? .round : .butt))
    }

    private func vertical(_ path: Path, _ colors: [Color], from y0: CGFloat, to y1: CGFloat) {
        ctx.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: pt(0, y0), endPoint: pt(0, y1)))
    }

    private func stars(_ n: Int, seed: Int) {
        var r = SeededRandom(seed: UInt64(seed * 31 + 7))
        for _ in 0..<n {
            let big = Double.random(in: 0..<1, using: &r) < 0.15
            let alpha = 0.45 + Double.random(in: 0..<1, using: &r) * 0.55
            let radius: CGFloat = big ? 2.2 : 0.8 + CGFloat(Double.random(in: 0..<1, using: &r)) * 1.2
            let x = CGFloat(Double.random(in: 0..<1, using: &r)) * w
            let y = CGFloat(Double.random(in: 0..<1, using: &r)) * h * 0.5
            circle(pt(x, y), radius, Color(argb: 0xFFFFF4C2).opacity(alpha))
        }
    }

    private func sun(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, rays: Bool = false, rayAlpha: Double = 0.22) {
        glow(pt(x, y), r * 3.2, color.opacity(0.55))
        if rays {
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi
                let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
                line(pt(x + ca * r * 1.3, y + sa * r * 1.3), pt(x + ca * r * 4.5, y + sa * r * 4.5), r * 0.35, color.opacity(rayAlpha), round: true)
            }
        }
        circle(pt(x, y), r, color)
    }

    /** A band of hills from left to right: `base` is the mean height (fraction of h), `amp` the swell. */
    private func hillsPath(_ base: CGFloat, _ amp: CGFloat, _ phase: CGFloat) -> Path {
        var p = Path()
        p.move(to: pt(0, h * base))
        let steps = 6
        for i in 1...steps {
            let x0 = w * CGFloat(i - 1) / CGFloat(steps)
            let x1 = w * CGFloat(i) / CGFloat(steps)
            let y1 = h * (base - amp * sin(CGFloat(i) * 1.7 + phase))
            let cy = h * (base - amp * sin((CGFloat(i) - 0.5) * 1.7 + phase) * 1.1)
            p.addCurve(to: pt(x1, y1), control1: pt(x0 + (x1 - x0) * 0.5, cy), control2: pt(x1 - (x1 - x0) * 0.3, y1))
        }
        p.addLine(to: pt(w, h)); p.addLine(to: pt(0, h)); p.closeSubpath()
        return p
    }

    private func hills(_ base: CGFloat, _ amp: CGFloat, _ phase: CGFloat, _ color: Color) {
        ctx.fill(hillsPath(base, amp, phase), with: .color(color))
    }

    private func ground(_ base: CGFloat, _ phase: CGFloat = 0.6) {
        vertical(hillsPath(base, 0.04, phase), [pal.ground, pal.groundDeep], from: h * (base - 0.06), to: h)
    }

    private func water(_ top: CGFloat, _ waves: Int = 9) {
        vertical(Path(CGRect(x: 0, y: h * top, width: w, height: h * (1 - top))), [pal.water.blend(.white, 0.15), pal.water], from: h * top, to: h)
        var r = SeededRandom(seed: UInt64(waves))
        for _ in 0..<waves {
            let x = CGFloat(Double.random(in: 0..<1, using: &r)) * w
            let y = h * top + CGFloat(Double.random(in: 0..<1, using: &r)) * h * (1 - top) * 0.9 + 3
            let s = w * (0.025 + CGFloat(Double.random(in: 0..<1, using: &r)) * 0.02)
            var arc = Path()
            arc.addArc(center: pt(x, y + s * 0.1), radius: s, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
            ctx.stroke(arc.applying(CGAffineTransform(translationX: 0, y: y).scaledBy(x: 1, y: 0.4).translatedBy(x: 0, y: -y)),
                       with: .color(.white.opacity(0.45)), lineWidth: 1.6)
        }
    }

    /** A Journey landmark standing with its foot at (x, baseY), `side` points tall. */
    private func prop(_ prop: Prop, _ x: CGFloat, _ baseY: CGFloat, _ side: CGFloat) {
        drawProp(ctx, prop, pal, at: pt(x - side / 2, baseY - side * 0.94), side: side)
    }

    private func cloud(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        var p = Path()
        p.addEllipse(in: CGRect(x: x - r * 0.75 - r * 0.7, y: y + r * 0.15 - r * 0.7, width: r * 1.4, height: r * 1.4))
        p.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        p.addEllipse(in: CGRect(x: x + r * 0.85 - r * 0.75, y: y + r * 0.2 - r * 0.75, width: r * 1.5, height: r * 1.5))
        p.addRect(CGRect(x: x - r * 1.3, y: y + r * 0.1, width: r * 2.8, height: r * 0.75))
        ctx.fill(p, with: .color(color))
    }

    private func bird(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: pt(x - s, y - s * 0.3))
        p.addQuadCurve(to: pt(x, y), control: pt(x - s * 0.4, y - s * 0.6))
        p.addQuadCurve(to: pt(x + s, y - s * 0.3), control: pt(x + s * 0.4, y - s * 0.6))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: s * 0.22, lineCap: .round))
    }

    /** A white dove in flight, with an olive leaf when `leaf` (Genesis 8:11). */
    private func dove(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, leaf: Bool) {
        let white = Color(argb: 0xFFFFFDF7)
        oval(x - s, y - s * 0.32, s * 2, s * 0.64, white)
        var wing = Path()
        wing.move(to: pt(x - s * 0.2, y - s * 0.1))
        wing.addCurve(to: pt(x + s * 0.8, y - s), control1: pt(x - s * 0.5, y - s * 1.3), control2: pt(x + s * 0.6, y - s * 1.4))
        wing.addCurve(to: pt(x - s * 0.2, y - s * 0.1), control1: pt(x + s * 0.4, y - s * 0.6), control2: pt(x + s * 0.3, y - s * 0.2))
        wing.closeSubpath()
        ctx.fill(wing, with: .color(Color(argb: 0xFFE3E7EC)))
        circle(pt(x + s * 0.95, y - s * 0.1), s * 0.3, white)
        circle(pt(x + s * 1.02, y - s * 0.15), s * 0.06, I.dark)
        var beak = Path()
        beak.move(to: pt(x + s * 1.2, y - s * 0.1)); beak.addLine(to: pt(x + s * 1.45, y)); beak.addLine(to: pt(x + s * 1.2, y + s * 0.06)); beak.closeSubpath()
        ctx.fill(beak, with: .color(Color(argb: 0xFFE9A13B)))
        if leaf {
            line(pt(x + s * 1.3, y + s * 0.05), pt(x + s * 1.75, y + s * 0.45), s * 0.08, I.olive, round: true)
            oval(x + s * 1.5, y + s * 0.2, s * 0.45, s * 0.2, Color(argb: 0xFF79B45E))
        }
    }

    private func flame(_ fx: CGFloat, _ fy: CGFloat, _ s: CGFloat, _ color: Color, width: CGFloat = 0.35, tall: CGFloat = 1) {
        var p = Path()
        p.move(to: pt(fx - s * width, fy))
        p.addQuadCurve(to: pt(fx, fy - s * tall), control: pt(fx - s * width * 0.86, fy - s * tall * 0.6))
        p.addQuadCurve(to: pt(fx + s * width, fy), control: pt(fx + s * width, fy - s * tall * 0.55))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }

    /** A small clay oil lamp with its flame and glow. */
    private func lamp(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        glow(pt(x + s * 0.7, y - s * 0.7), s * 2.6, Color(argb: 0x99FFD27A))
        var body = Path()
        body.move(to: pt(x - s, y))
        body.addCurve(to: pt(x + s * 0.9, y - s * 0.3), control1: pt(x - s, y - s * 0.6), control2: pt(x + s * 0.4, y - s * 0.6))
        body.addLine(to: pt(x + s * 1.1, y - s * 0.35)); body.addLine(to: pt(x + s * 0.9, y)); body.closeSubpath()
        ctx.fill(body, with: .color(Color(argb: 0xFFB0703F)))
        oval(x - s * 0.5, y - s * 0.42, s * 0.7, s * 0.2, Color(argb: 0xFF8A522A))
        var f = Path()
        f.move(to: pt(x + s * 1.0, y - s * 0.4))
        f.addQuadCurve(to: pt(x + s * 1.05, y - s * 1.35), control: pt(x + s * 0.75, y - s * 0.9))
        f.addQuadCurve(to: pt(x + s * 1.0, y - s * 0.4), control: pt(x + s * 1.3, y - s * 0.85))
        f.closeSubpath()
        ctx.fill(f, with: .color(I.flame))
        circle(pt(x + s * 1.03, y - s * 0.62), s * 0.11, I.flameCore)
    }

    /** An open scroll lying across the foreground. */
    private func scroll(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        rect(x - s * 1.6, y + s * 0.42, s * 3.2, s * 0.12, Color(argb: 0x22000000))
        rect(x - s * 1.4, y - s * 0.4, s * 2.8, s * 0.8, I.parchment)
        for d in [-1.0, 1.0] as [CGFloat] {
            let rr = CGRect(x: x + d * s * 1.45 - s * 0.16, y: y - s * 0.5, width: s * 0.32, height: s * 1.0)
            ctx.fill(Path(roundedRect: rr, cornerRadius: rr.width / 2), with: .color(I.parchmentShade))
            line(pt(x + d * s * 1.45, y - s * 0.62), pt(x + d * s * 1.45, y + s * 0.62), s * 0.07, I.woodDark, round: true)
        }
        let ink = Color(argb: 0x553B2618)
        for i in 0..<4 {
            let yy = y - s * 0.24 + CGFloat(i) * s * 0.15
            line(pt(x - s * 1.15, yy), pt(x - s * 0.1, yy), s * 0.03, ink)
            line(pt(x + s * 0.1, yy), pt(x + s * (1.15 - CGFloat(i % 2) * 0.3), yy), s * 0.03, ink)
        }
    }

    private func sheep(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, grazing: Bool) {
        line(pt(x - s * 0.4, y), pt(x - s * 0.4, y + s * 0.5), s * 0.12, I.dark)
        line(pt(x + s * 0.4, y), pt(x + s * 0.4, y + s * 0.5), s * 0.12, I.dark)
        for dx in [-0.4, 0, 0.4] as [CGFloat] { circle(pt(x + dx * s, y - s * 0.1), s * 0.42, Color(argb: 0xFFFBF7EC)) }
        oval(x + s * 0.55, y + (grazing ? s * 0.15 : -s * 0.45), s * 0.42, s * 0.3, I.dark)
    }

    private func sheaf(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        for i in 0..<9 {
            let a = CGFloat(i - 4) * 0.12
            let tip = pt(x + sin(a) * s, y - cos(a) * s)
            line(pt(x, y), tip, s * 0.06, Color(argb: 0xFFD9A84A), round: true)
            oval(tip.x - s * 0.06, tip.y - s * 0.14, s * 0.12, s * 0.24, Color(argb: 0xFFE8BE5C))
        }
        rect(x - s * 0.15, y - s * 0.4, s * 0.3, s * 0.07, Color(argb: 0xFFB98B3A))
    }

    // MARK: The scenes

    /** Genesis 1–5: the garden, its river and the tree of life in the light of the first days. */
    private func eden() {
        let night = pal.night
        sun(w * 0.82, h * 0.22, h * 0.09, night ? Color(argb: 0xFFF1E6C0) : I.sunny, rays: true, rayAlpha: night ? 0.08 : 0.22)
        hills(0.62, 0.08, 0.3, pal.far)
        ground(0.76)
        // The river that went out of Eden (Genesis 2:10).
        var river = Path()
        river.move(to: pt(w * 0.36, h * 0.7))
        river.addCurve(to: pt(w * 0.48, h), control1: pt(w * 0.5, h * 0.78), control2: pt(w * 0.3, h * 0.88))
        river.addLine(to: pt(w * 0.62, h))
        river.addCurve(to: pt(w * 0.42, h * 0.7), control1: pt(w * 0.42, h * 0.88), control2: pt(w * 0.6, h * 0.78))
        river.closeSubpath()
        vertical(river, [pal.water.blend(.white, 0.3), pal.water], from: h * 0.7, to: h)
        prop(.blossomTree, w * 0.12, h * 0.9, h * 0.62)
        prop(.fruitTree, w * 0.66, h * 0.92, h * 0.86)
        prop(.flowers, w * 0.3, h * 0.98, h * 0.26)
        prop(.flowers, w * 0.9, h * 0.99, h * 0.24)
        bird(w * 0.3, h * 0.24, h * 0.035, I.birdInk)
        bird(w * 0.36, h * 0.3, h * 0.028, Color(argb: 0x88384A5E))
    }

    /** Genesis 6–10: the ark on the waters, the rainbow of the covenant and the dove with the olive leaf. */
    private func flood() {
        cloud(w * 0.18, h * 0.22, h * 0.09, .white.opacity(0.7))
        cloud(w * 0.86, h * 0.16, h * 0.07, .white.opacity(0.6))
        prop(.rainbow, w * 0.5, h * 0.95, h * 1.3)
        hills(0.66, 0.05, 2.2, pal.far)
        water(0.68, 12)
        prop(.ark, w * 0.42, h * 0.9, h * 0.68)
    }

    /** Genesis 11–36: Abraham's tents under the stars of the promise (Genesis 15:5), the palm and the fire. */
    private func tents() {
        let moonRect = CGRect(x: w * 0.16 - h * 0.06, y: h * 0.2 - h * 0.06, width: h * 0.12, height: h * 0.12)
        let biteRect = CGRect(x: w * 0.16 + h * 0.032 - h * 0.055, y: h * 0.18 - h * 0.055, width: h * 0.11, height: h * 0.11)
        let moon = Path(ellipseIn: moonRect).subtracting(Path(ellipseIn: biteRect))
        ctx.fill(moon, with: .color(Color(argb: 0xFFF7EBC3)))
        hills(0.64, 0.05, 1.1, pal.far)
        ground(0.78, 2.0)
        prop(.palm, w * 0.86, h * 0.9, h * 0.7)
        prop(.tent, w * 0.36, h * 0.92, h * 0.56)
        prop(.tent, w * 0.6, h * 0.88, h * 0.42)
        // The fire before the tent.
        let fx = w * 0.49, fy = h * 0.92
        glow(pt(fx, fy - h * 0.05), h * 0.2, Color(argb: 0x99FFB347))
        line(pt(fx - h * 0.05, fy), pt(fx + h * 0.05, fy - h * 0.02), h * 0.018, I.woodDark, round: true)
        line(pt(fx - h * 0.05, fy - h * 0.02), pt(fx + h * 0.05, fy), h * 0.018, I.wood, round: true)
        flame(fx, fy - h * 0.01, h * 0.13, I.flame, width: 0.27)
        circle(pt(fx, fy - h * 0.04), h * 0.014, I.flameCore)
    }

    /** Genesis 37–50: Joseph's Egypt, the Nile and the sheaves of his dream (Genesis 37:7). */
    private func joseph() {
        sun(w * 0.18, h * 0.24, h * 0.08, I.sunny)
        hills(0.66, 0.03, 0.5, pal.far)
        prop(.pyramids, w * 0.66, h * 0.72, h * 0.6)
        water(0.74, 6)
        ground(0.86, 4.2)
        prop(.palm, w * 0.12, h * 0.94, h * 0.7)
        prop(.palm, w * 0.92, h * 0.96, h * 0.56)
        sheaf(w * 0.36, h * 0.97, h * 0.2)
        sheaf(w * 0.44, h * 0.97, h * 0.17)
        sheaf(w * 0.52, h * 0.97, h * 0.17)
    }

    /** Exodus 1–14: the bush that burned and was not consumed (Exodus 3:2), on the slopes of the mountain of God. */
    private func burningBush() {
        hills(0.5, 0.14, 2.6, pal.far.blend(Color(argb: 0xFF8C6A4A), 0.35))
        ground(0.8, 1.3)
        let bx = w * 0.55, by = h * 0.86
        let heart = pt(bx, by - h * 0.18)
        // Light without heat: soft rays all round.
        let ray = pal.night ? Color(argb: 0x1FFFE7A0) : Color(argb: 0x2EFFE7A0)
        for i in 0..<11 {
            let a = CGFloat.pi * (1.08 + CGFloat(i) * 0.084)
            line(heart, pt(bx + cos(a) * w * 0.3, heart.y + sin(a) * h * 0.75), h * 0.03, ray, round: true)
        }
        glow(heart, h * 0.45, Color(argb: 0xAAFFD27A))
        // The bush, green and whole.
        let leaves: [(CGFloat, CGFloat)] = [(-0.1, 0.08), (0.1, 0.08), (0, 0.16), (-0.05, 0.24), (0.06, 0.23)]
        for (dx, dy) in leaves { circle(pt(bx + dx * h * 1.3, by - dy * h), h * 0.11, I.leaf) }
        circle(pt(bx - h * 0.04, by - h * 0.2), h * 0.06, Color(argb: 0xFF79B45E))
        // The flames among the branches.
        let flames: [(CGFloat, CGFloat)] = [(-0.12, 0.18), (0, 0.3), (0.12, 0.2), (-0.04, 0.14), (0.07, 0.12)]
        for (i, f) in flames.enumerated() {
            let fx = bx + f.0 * h * 1.3, fy = by - f.1 * h
            let s = h * (i == 1 ? 0.16 : 0.1)
            flame(fx, fy, s, I.flame)
            flame(fx, fy, s, I.flameCore, width: 0.15, tall: 0.6)
        }
        // The sandals taken off on holy ground (Exodus 3:5).
        oval(w * 0.26, h * 0.92, h * 0.05, h * 0.11, Color(argb: 0xFF7A4E2A))
        oval(w * 0.26 + h * 0.07, h * 0.92, h * 0.05, h * 0.11, Color(argb: 0xFF7A4E2A))
        prop(.palm, w * 0.1, h * 0.9, h * 0.5)
    }

    /** Exodus 15 to Deuteronomy: the mountain in its cloud and light, the tablets, the camp of Israel below. */
    private func sinai() {
        let mx = w * 0.56
        // Light falling from the cloud on the summit (Exodus 19:18, 24:16).
        for i in 0..<7 {
            let k = CGFloat(i - 3)
            line(pt(mx, h * 0.12), pt(mx + k * w * 0.05 + k * w * 0.06, h * 0.78), w * 0.02, Color(argb: 0x33FFF3C4), round: true)
        }
        var mountain = Path()
        mountain.move(to: pt(w * 0.22, h * 0.8))
        mountain.addCurve(to: pt(mx, h * 0.16), control1: pt(w * 0.36, h * 0.5), control2: pt(w * 0.48, h * 0.18))
        mountain.addCurve(to: pt(w * 0.92, h * 0.8), control1: pt(w * 0.64, h * 0.18), control2: pt(w * 0.76, h * 0.5))
        mountain.closeSubpath()
        let top = pal.far.blend(Color(argb: 0xFF8C6A4A), 0.5)
        let foot = pal.far.blend(Color(argb: 0xFF6B4E36), 0.4)
        vertical(mountain, [top, foot], from: h * 0.16, to: h * 0.8)
        cloud(mx, h * 0.15, h * 0.08, .white.opacity(0.85))
        cloud(mx - w * 0.07, h * 0.2, h * 0.06, .white.opacity(0.75))
        cloud(mx + w * 0.07, h * 0.19, h * 0.055, .white.opacity(0.75))
        ground(0.82, 3.3)
        prop(.tent, w * 0.14, h * 0.96, h * 0.36)
        prop(.tent, w * 0.26, h * 0.95, h * 0.28)
        prop(.tent, w * 0.88, h * 0.96, h * 0.34)
        // The two tablets of the covenant.
        let tx = w * 0.56, ty = h * 0.97
        for d in [-1.0, 1.0] as [CGFloat] {
            let x = tx + d * h * 0.065 - h * 0.055
            var t = Path()
            t.move(to: pt(x, ty)); t.addLine(to: pt(x, ty - h * 0.16))
            t.addCurve(to: pt(x + h * 0.11, ty - h * 0.16), control1: pt(x, ty - h * 0.23), control2: pt(x + h * 0.11, ty - h * 0.23))
            t.addLine(to: pt(x + h * 0.11, ty)); t.closeSubpath()
            ctx.fill(t, with: .color(I.stone))
            for r in 0..<4 {
                let yy = ty - h * (0.14 - CGFloat(r) * 0.03)
                line(pt(x + h * 0.025, yy), pt(x + h * 0.085, yy), h * 0.008, I.stoneShade)
            }
        }
    }

    /** Joshua to the Maccabees: the land of the promise, its hills and olives, Jerusalem and the Temple, the flocks. */
    private func land() {
        sun(w * 0.86, h * 0.2, h * 0.07, I.sunny)
        hills(0.56, 0.08, 0.9, pal.far)
        prop(.cityWalls, w * 0.36, h * 0.66, h * 0.5)
        prop(.temple, w * 0.56, h * 0.62, h * 0.48)
        ground(0.74, 1.8)
        prop(.olive, w * 0.12, h * 0.96, h * 0.62)
        prop(.olive, w * 0.88, h * 0.98, h * 0.5)
        sheep(w * 0.62, h * 0.88, h * 0.06, grazing: true)
        sheep(w * 0.7, h * 0.9, h * 0.05, grazing: false)
    }

    /** The Psalms: David's harp on the hills where he kept the sheep. */
    private func psalms() {
        sun(w * 0.2, h * 0.22, h * 0.07, I.sunny)
        hills(0.58, 0.09, 2.4, pal.far)
        ground(0.76, 0.4)
        sheep(w * 0.18, h * 0.84, h * 0.05, grazing: true)
        sheep(w * 0.27, h * 0.88, h * 0.055, grazing: false)
        sheep(w * 0.84, h * 0.84, h * 0.045, grazing: true)
        prop(.olive, w * 0.9, h * 0.9, h * 0.5)
        harp(w * 0.56, h * 0.95, h * 0.7)
    }

    /** The kinnor, David's lyre: two arms of wood, a yoke and the strings. */
    private func harp(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        glow(pt(x, base - s * 0.5), s * 0.6, Color(argb: 0x55FFE08A))
        oval(x - s * 0.3, base - s * 0.04, s * 0.6, s * 0.08, Color(argb: 0x33000000))
        var left = Path()
        left.move(to: pt(x - s * 0.2, base - s * 0.06))
        left.addCurve(to: pt(x - s * 0.3, base - s * 0.9), control1: pt(x - s * 0.34, base - s * 0.4), control2: pt(x - s * 0.18, base - s * 0.6))
        var right = Path()
        right.move(to: pt(x + s * 0.2, base - s * 0.06))
        right.addCurve(to: pt(x + s * 0.3, base - s * 0.86), control1: pt(x + s * 0.34, base - s * 0.4), control2: pt(x + s * 0.18, base - s * 0.6))
        let box = CGRect(x: x - s * 0.26, y: base - s * 0.2, width: s * 0.52, height: s * 0.18)
        ctx.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(I.wood))
        for arm in [left, right] {
            ctx.stroke(arm, with: .color(I.woodDark), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
            ctx.stroke(arm, with: .color(I.wood), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))
        }
        line(pt(x - s * 0.34, base - s * 0.84), pt(x + s * 0.34, base - s * 0.79), s * 0.06, I.woodDark, round: true)
        line(pt(x - s * 0.34, base - s * 0.84), pt(x + s * 0.34, base - s * 0.79), s * 0.02, I.gold, round: true)
        for i in 0..<7 {
            let sx = x - s * 0.15 + CGFloat(i) * s * 0.05
            line(pt(sx, base - s * 0.81 + CGFloat(i) * s * 0.004), pt(sx * 0.98 + x * 0.02, base - s * 0.12), s * 0.008, Color(argb: 0xFFFFF1C8))
        }
        circle(pt(x, base - s * 0.11), s * 0.03, I.gold)
    }

    /** Job to Sirach: the open scroll of wisdom and the lamp, under an olive branch, at the golden hour. */
    private func wisdom() {
        vertical(Path(CGRect(x: 0, y: 0, width: w, height: h)), [.clear, Color(argb: 0x33FFB25C)], from: h * 0.3, to: h)
        sun(w * 0.8, h * 0.38, h * 0.08, Color(argb: 0xFFFFD27A))
        hills(0.6, 0.07, 1.4, pal.far)
        ground(0.78, 0.9)
        prop(.olive, w * 0.12, h * 0.92, h * 0.66)
        // A low table of stone in the foreground.
        let top = Color(argb: 0xFFC9A878).blend(pal.ground, pal.night ? 0.55 : 0)
        let side = Color(argb: 0xFF9C7A4E).blend(pal.groundDeep, pal.night ? 0.55 : 0)
        let table = Path(roundedRect: CGRect(x: w * 0.3, y: h * 0.84, width: w * 0.46, height: h * 0.2), cornerRadius: h * 0.02)
        vertical(table, [top, side], from: h * 0.84, to: h)
        line(pt(w * 0.31, h * 0.845), pt(w * 0.75, h * 0.845), h * 0.008, Color(argb: 0x44FFF3D0))
        scroll(w * 0.46, h * 0.8, h * 0.14)
        lamp(w * 0.64, h * 0.84, h * 0.09)
    }

    /** The prophets: the city's walls at dusk, a lamp burning on the wall and the watchman's scroll. */
    private func prophets() {
        vertical(Path(CGRect(x: 0, y: 0, width: w, height: h)), [.clear, Color(argb: 0x55E06A2E)], from: h * 0.2, to: h * 0.75)
        sun(w * 0.84, h * 0.5, h * 0.1, Color(argb: 0xFFFFB25C))
        cloud(w * 0.24, h * 0.2, h * 0.06, Color(argb: 0x99FFE1C0))
        cloud(w * 0.62, h * 0.14, h * 0.05, Color(argb: 0x88FFE1C0))
        hills(0.62, 0.05, 0.7, pal.far)
        prop(.willow, w * 0.86, h * 0.88, h * 0.6)
        prop(.rebuiltWall, w * 0.38, h * 0.88, h * 0.66)
        ground(0.86, 2.9)
        lamp(w * 0.14, h * 0.94, h * 0.08)
        scroll(w * 0.66, h * 0.92, h * 0.1)
    }

    /** The Gospels: the Sea of Galilee with a fishing boat, an olive tree on the shore and a dove. */
    private func galilee() {
        sun(w * 0.8, h * 0.22, h * 0.07, I.sunny)
        hills(0.52, 0.08, 1.6, pal.far)
        water(0.58, 10)
        prop(.boat, w * 0.56, h * 0.78, h * 0.48)
        ground(0.86, 5.1)
        prop(.olive, w * 0.14, h * 0.98, h * 0.7)
        dove(w * 0.34, h * 0.24, h * 0.045, leaf: false)
        bird(w * 0.7, h * 0.36, h * 0.025, Color(argb: 0x88384A5E))
    }

    /**
     * The Passion and the Resurrection: dawn over Jerusalem, the cross on the far hill in the manner of the reader's
     * tradition, and the tomb in the garden with its stone rolled away and light coming out.
     */
    private func pascha(_ tradition: Tradition) {
        sun(w * 0.5, h * 0.6, h * 0.1, Color(argb: 0xFFFFE6A8), rays: true)
        hills(0.62, 0.06, 0.2, pal.far)
        // Golgotha, a little apart from the city.
        var golgotha = Path()
        golgotha.move(to: pt(w * 0.02, h * 0.68))
        golgotha.addCurve(to: pt(w * 0.36, h * 0.68), control1: pt(w * 0.08, h * 0.44), control2: pt(w * 0.28, h * 0.44))
        golgotha.closeSubpath()
        ctx.fill(golgotha, with: .color(pal.far.blend(Color(argb: 0xFF6B5A44), 0.4)))
        let cs = h * 0.2
        let crossRect = CGRect(x: w * 0.18 - cs / 2, y: h * 0.36 - cs / 2, width: cs, height: cs)
        ctx.fill(CrossShape(tradition: tradition).path(in: crossRect), with: .color(Color(argb: 0xFF4A3524).blend(pal.skyLow, 0.2)))
        prop(.cityWalls, w * 0.5, h * 0.72, h * 0.42)
        ground(0.76, 1.2)
        // The garden tomb, open, with the light of the first day.
        let tx = w * 0.8, ty = h * 0.9
        var tomb = Path()
        tomb.move(to: pt(tx - h * 0.34, ty))
        tomb.addCurve(to: pt(tx + h * 0.36, ty), control1: pt(tx - h * 0.3, ty - h * 0.42), control2: pt(tx + h * 0.3, ty - h * 0.44))
        tomb.closeSubpath()
        vertical(tomb, [I.stone, I.stoneShade], from: ty - h * 0.44, to: ty)
        glow(pt(tx, ty - h * 0.1), h * 0.3, Color(argb: 0xCCFFF6D6))
        var door = Path()
        door.move(to: pt(tx - h * 0.08, ty)); door.addLine(to: pt(tx - h * 0.08, ty - h * 0.12))
        door.addCurve(to: pt(tx + h * 0.08, ty - h * 0.12), control1: pt(tx - h * 0.08, ty - h * 0.22), control2: pt(tx + h * 0.08, ty - h * 0.22))
        door.addLine(to: pt(tx + h * 0.08, ty)); door.closeSubpath()
        ctx.fill(door, with: .color(Color(argb: 0xFFFFF3CF)))
        circle(pt(tx - h * 0.24, ty - h * 0.1), h * 0.11, I.stoneShade)
        circle(pt(tx - h * 0.24, ty - h * 0.1), h * 0.09, I.stone)
        prop(.flowers, w * 0.62, h * 0.99, h * 0.22)
        prop(.olive, w * 0.96, h * 0.98, h * 0.44)
    }

    /** Acts: a ship of the apostles under sail on the Mediterranean, the columns of a harbour city. */
    private func acts() {
        sun(w * 0.2, h * 0.2, h * 0.07, I.sunny)
        cloud(w * 0.7, h * 0.18, h * 0.06, .white.opacity(0.7))
        hills(0.58, 0.04, 3.1, pal.far)
        water(0.62, 12)
        prop(.ship, w * 0.42, h * 0.9, h * 0.72)
        prop(.columns, w * 0.86, h * 0.7, h * 0.48)
        bird(w * 0.62, h * 0.3, h * 0.028, Color(argb: 0x88384A5E))
        bird(w * 0.67, h * 0.36, h * 0.022, Color(argb: 0x77384A5E))
    }

    /** The letters: a scroll, a reed pen and a lamp on the table, with the harbour of an old city beyond. */
    private func epistles() {
        hills(0.5, 0.04, 0.4, pal.far)
        water(0.54, 6)
        prop(.columns, w * 0.2, h * 0.62, h * 0.38)
        prop(.ship, w * 0.8, h * 0.62, h * 0.3)
        // The table, warm wood across the foreground.
        vertical(Path(CGRect(x: 0, y: h * 0.7, width: w, height: h * 0.3)), [Color(argb: 0xFFA0683A), I.woodDark], from: h * 0.7, to: h)
        line(pt(0, h * 0.705), pt(w, h * 0.705), h * 0.01, Color(argb: 0x55FFE0A0))
        scroll(w * 0.42, h * 0.83, h * 0.15)
        lamp(w * 0.72, h * 0.88, h * 0.075)
        // The reed pen.
        line(pt(w * 0.18, h * 0.94), pt(w * 0.3, h * 0.8), h * 0.014, Color(argb: 0xFFCDB37A), round: true)
    }

    /** Revelation: the holy city coming down out of heaven, the seven stars and the seven golden lampstands. */
    private func revelation() {
        glow(pt(w / 2, h * 0.4), w * 0.4, Color(argb: 0x88FFE6A8))
        for i in 0..<7 {
            let a = CGFloat.pi * (0.15 + CGFloat(i) * 0.7 / 6)
            circle(pt(w / 2 - cos(a) * w * 0.3, h * 0.3 - sin(a) * h * 0.18), h * 0.018, Color(argb: 0xFFFFF4C2))
        }
        cloud(w * 0.3, h * 0.7, h * 0.1, .white.opacity(0.85))
        cloud(w * 0.7, h * 0.7, h * 0.1, .white.opacity(0.85))
        prop(.goldenGate, w * 0.5, h * 0.8, h * 0.74)
        cloud(w * 0.42, h * 0.86, h * 0.08, .white.opacity(0.9))
        cloud(w * 0.6, h * 0.87, h * 0.07, .white.opacity(0.85))
        // The seven lampstands (Revelation 1:12).
        for i in 0..<7 {
            let x = w * (0.2 + CGFloat(i) * 0.1), y = h * 0.98
            line(pt(x, y), pt(x, y - h * 0.12), h * 0.014, I.goldDeep)
            line(pt(x - h * 0.03, y), pt(x + h * 0.03, y), h * 0.014, I.gold, round: true)
            circle(pt(x, y - h * 0.15), h * 0.035, Color(argb: 0x88FFD27A))
            circle(pt(x, y - h * 0.145), h * 0.012, I.flame)
        }
    }
}
