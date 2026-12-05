import SwiftUI

// The Bible Journey's illustrations (JourneyArt.kt). They have their own fixed colours, like the pictures in a printed
// children's Bible: they do not follow the app's colour style, and at night they turn to dusk so they stay calm in
// dark mode. Every picture is drawn in a box 100 units wide and scaled, so it can be copied point for point.

/** The colours of one landscape. */
struct ZonePalette {
    let skyTop: Color
    let skyLow: Color
    let far: Color
    let ground: Color
    let groundDeep: Color
    let water: Color
    let accent: Color
    let path: Color
    let pathEdge: Color
    let mist: Color
    let night: Bool
}

private func c(_ argb: UInt32) -> Color { Color(argb: argb) }

extension Color {
    /** A straight blend of two colours, as Compose's lerp. */
    func blend(_ other: Color, _ t: Double) -> Color { mix(with: other, by: t, in: .device) }
}

private let dayPalettes: [Zone: ZonePalette] = [
    // Eden: green meadow, blossoming fruit trees, rivers, sunlight.
    .eden: ZonePalette(skyTop: c(0xFFAEDDF2), skyLow: c(0xFFFFF4D2), far: c(0xFF8CC7A0), ground: c(0xFFA6D67E), groundDeep: c(0xFF6FAF55),
                       water: c(0xFF4FA9D8), accent: c(0xFFF28DB2), path: c(0xFFF2DDA4), pathEdge: c(0xFFC9A96A), mist: c(0xFFF6F3E8), night: false),
    // The flood: deep blue sea, the wooden ark, clouds, the rainbow with the dove.
    .flood: ZonePalette(skyTop: c(0xFF86A9CF), skyLow: c(0xFFDCE7F1), far: c(0xFF6F8FB3), ground: c(0xFF5D92C4), groundDeep: c(0xFF2F649C),
                        water: c(0xFF2A5F96), accent: c(0xFF9B6A3A), path: c(0xFFD9C29A), pathEdge: c(0xFF9C7A4E), mist: c(0xFFEAF0F6), night: false),
    // Babel and Abraham: sand, the tower, the starry sky over the tents.
    .babel: ZonePalette(skyTop: c(0xFF2C3466), skyLow: c(0xFFF0B979), far: c(0xFFC79A6B), ground: c(0xFFEBCD92), groundDeep: c(0xFFCDA466),
                        water: c(0xFF5E86B3), accent: c(0xFFB5523B), path: c(0xFFF6E3B6), pathEdge: c(0xFFB8925A), mist: c(0xFFF7EEDD), night: false),
    // Egypt, the Red Sea and Sinai: golden desert, pyramids, the parted waters, the mountain.
    .egypt: ZonePalette(skyTop: c(0xFFF5CF8E), skyLow: c(0xFFFCEFCF), far: c(0xFFD9A867), ground: c(0xFFF0C978), groundDeep: c(0xFFCF9845),
                        water: c(0xFF2E7FB8), accent: c(0xFF9C5B3C), path: c(0xFFFBE7B8), pathEdge: c(0xFFB98642), mist: c(0xFFFBF2DE), night: false),
    // The promised land, David and the Temple: green hills, olive trees, Jerusalem's walls, the golden Temple.
    .land: ZonePalette(skyTop: c(0xFFBEE2F4), skyLow: c(0xFFF9F1D9), far: c(0xFF9DC08A), ground: c(0xFFB5D58A), groundDeep: c(0xFF7BA65A),
                       water: c(0xFF4C96C4), accent: c(0xFFE5B53C), path: c(0xFFF1DDAA), pathEdge: c(0xFFB89A62), mist: c(0xFFF4F4EA), night: false),
    // Prophets and exile: the rivers of Babylon, the fiery glow and the lions' den, the walls rebuilt.
    .exile: ZonePalette(skyTop: c(0xFFE9A068), skyLow: c(0xFFFBE1C0), far: c(0xFFB98C6A), ground: c(0xFFD4BE8F), groundDeep: c(0xFFA48A5C),
                        water: c(0xFF4C8FB0), accent: c(0xFFEE7A2E), path: c(0xFFF6E4BC), pathEdge: c(0xFFA6824E), mist: c(0xFFF8EEE2), night: false),
    // Galilee and Jerusalem: the blue lake with a fishing boat, the hills of the Sermon on the Mount, the Mount of Olives.
    .galilee: ZonePalette(skyTop: c(0xFFB4DEF2), skyLow: c(0xFFF2FAFF), far: c(0xFF94C3A2), ground: c(0xFFBEDC8F), groundDeep: c(0xFF83B562),
                          water: c(0xFF3E95C9), accent: c(0xFFF2C14E), path: c(0xFFF4E3B5), pathEdge: c(0xFFB59A62), mist: c(0xFFF1F6F7), night: false),
    // The early Church: the blue Mediterranean with a sailing ship, old cities, the golden heavenly Jerusalem.
    .church: ZonePalette(skyTop: c(0xFFC4DCF4), skyLow: c(0xFFFFF3D9), far: c(0xFF8FB5D6), ground: c(0xFFE7D7B0), groundDeep: c(0xFFC0A472),
                         water: c(0xFF2F7DBF), accent: c(0xFFF2C94C), path: c(0xFFFBEFD0), pathEdge: c(0xFFB59563), mist: c(0xFFF7F3EA), night: false),
]

private let dusk = c(0xFF0D1222)

/** The landscape at night: the same picture in dusk, so it never glares in dark mode. */
private func toNight(_ p: ZonePalette) -> ZonePalette {
    ZonePalette(skyTop: p.skyTop.blend(dusk, 0.62), skyLow: p.skyLow.blend(dusk, 0.6), far: p.far.blend(dusk, 0.58),
                ground: p.ground.blend(dusk, 0.6), groundDeep: p.groundDeep.blend(dusk, 0.62), water: p.water.blend(dusk, 0.45),
                accent: p.accent.blend(dusk, 0.15), path: p.path.blend(dusk, 0.5), pathEdge: p.pathEdge.blend(dusk, 0.55),
                mist: c(0xFF1A2032), night: true)
}

private let nightPalettes: [Zone: ZonePalette] = dayPalettes.mapValues(toNight)

/** The fixed colours of `zone`, in dusk when the app is dark. */
func zonePalette(_ zone: Zone, dark: Bool) -> ZonePalette {
    (dark ? nightPalettes : dayPalettes)[zone] ?? dayPalettes[.eden]!
}

/** Shared colours of the figures and the props. */
private enum Ink {
    static let skin = c(0xFFE6B48C)
    static let skinShade = c(0xFFC98F67)
    static let skinDark = c(0xFFB97F57)
    static let line = GameColors.sepiaInk
    static let white = c(0xFFFFFDF7)
    static let gold = GameColors.gold
    static let goldLight = GameColors.goldLight
    static let goldDeep = GameColors.goldDeep
    static let wood = c(0xFF8B5A2B)
    static let woodDark = c(0xFF5E3A1A)
    static let stone = c(0xFFE3D3B0)
    static let stoneShade = c(0xFFBFA77E)
    static let leaf = c(0xFF4E8F43)
    static let leafLight = c(0xFF79B45E)
    static let olive = c(0xFF7D8F4C)
    static let shadow = GameColors.shadow
    /** The flame of the lamps (Fixed.flame and Fixed.flameCore). */
    static let flame = c(0xFFF2B655)
    static let flameCore = c(0xFFFFF3C4)
}

// MARK: - Drawing helpers

/** A path drawn in the picture's own units. */
private final class Sketch {
    let pen: Pen
    var path = Path()
    init(_ pen: Pen) { self.pen = pen }
    func m(_ x: CGFloat, _ y: CGFloat) { path.move(to: pen.o(x, y)) }
    func l(_ x: CGFloat, _ y: CGFloat) { path.addLine(to: pen.o(x, y)) }
    func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        path.addCurve(to: pen.o(x, y), control1: pen.o(x1, y1), control2: pen.o(x2, y2))
    }
    func q(_ x1: CGFloat, _ y1: CGFloat, _ x: CGFloat, _ y: CGFloat) { path.addQuadCurve(to: pen.o(x, y), control: pen.o(x1, y1)) }
    func z() { path.closeSubpath() }
}

/** Draws in a box of 100 units wide at (`left`, `top`), `k` points per unit. */
private struct Pen {
    var ctx: GraphicsContext
    let left: CGFloat
    let top: CGFloat
    let k: CGFloat

    func o(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: left + x * k, y: top + y * k) }
    func s(_ w: CGFloat, _ h: CGFloat) -> CGSize { CGSize(width: w * k, height: h * k) }

    func path(_ build: (Sketch) -> Void) -> Path {
        let sketch = Sketch(self)
        build(sketch)
        return sketch.path
    }

    func fill(_ p: Path, _ color: Color) { ctx.fill(p, with: .color(color)) }
    func fill(_ p: Path, _ shading: GraphicsContext.Shading) { ctx.fill(p, with: shading) }
    func stroke(_ p: Path, _ color: Color, _ w: CGFloat) {
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round))
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: left + (x - r) * k, y: top + (y - r) * k, width: 2 * r * k, height: 2 * r * k)), with: .color(color))
    }
    func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, _ w: CGFloat) {
        ctx.stroke(Path(ellipseIn: CGRect(x: left + (x - r) * k, y: top + (y - r) * k, width: 2 * r * k, height: 2 * r * k)),
                   with: .color(color), lineWidth: w * k)
    }
    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(origin: o(x - w / 2, y - h / 2), size: s(w, h))), with: .color(color))
    }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ r: CGFloat = 0) {
        let box = CGRect(origin: o(x, y), size: s(w, h))
        ctx.fill(r > 0 ? Path(roundedRect: box, cornerRadius: r * k) : Path(box), with: .color(color))
    }
    func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ color: Color, _ w: CGFloat) {
        var p = Path()
        p.move(to: o(x1, y1))
        p.addLine(to: o(x2, y2))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * k, lineCap: .round))
    }
    /** An arc of the ellipse in the box (x, y, w, h), from `start` degrees through `sweep` degrees, clockwise on screen. */
    func arc(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, start: Double, sweep: Double, _ color: Color, _ width: CGFloat) {
        ctx.stroke(arcPath(CGRect(origin: o(x, y), size: s(w, h)), start: start, sweep: sweep), with: .color(color), lineWidth: width * k)
    }
    func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        let d = r * 0.18
        fill(path { p in
            p.m(x, y - r); p.q(x + d, y - d, x + r, y); p.q(x + d, y + d, x, y + r)
            p.q(x - d, y + d, x - r, y); p.q(x - d, y - d, x, y - r); p.z()
        }, color)
    }
    /** The same pen, turned by `degrees` around a point. */
    func rotated(_ x: CGFloat, _ y: CGFloat, _ degrees: Double) -> Pen {
        var turned = ctx
        let at = o(x, y)
        turned.translateBy(x: at.x, y: at.y)
        turned.rotate(by: .degrees(degrees))
        turned.translateBy(x: -at.x, y: -at.y)
        return Pen(ctx: turned, left: left, top: top, k: k)
    }
    /** The same pen, drawing only inside `shape`. */
    func clipped(_ shape: Path) -> Pen {
        var inside = ctx
        inside.clip(to: shape)
        return Pen(ctx: inside, left: left, top: top, k: k)
    }
}

/** An arc of the ellipse in `box`, from `start` degrees (0 = right, 90 = down) through `sweep` degrees. */
func arcPath(_ box: CGRect, start: Double, sweep: Double) -> Path {
    var p = Path()
    let steps = 32
    for i in 0...steps {
        let a = (start + sweep * Double(i) / Double(steps)) * .pi / 180
        let pt = CGPoint(x: box.midX + box.width / 2 * cos(a), y: box.midY + box.height / 2 * sin(a))
        if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    return p
}

/** A pen over the whole canvas, 100 units wide. */
private func pen(_ ctx: GraphicsContext, _ size: CGSize) -> Pen { Pen(ctx: ctx, left: 0, top: 0, k: size.width / 100) }

/** A pen over a square of `side` points at `at`. */
private func pen(_ ctx: GraphicsContext, at: CGPoint, side: CGFloat) -> Pen { Pen(ctx: ctx, left: at.x, top: at.y, k: side / 100) }

private func rad(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }

// MARK: - Props: the landmarks beside the path

enum Prop: CaseIterable {
    case fruitTree, blossomTree, flowers, river
    case ark, waves, cloud, rainbow
    case tower, tent, palm, stars
    case pyramids, seaWalls, sinai
    case olive, hills, cityWalls, temple
    case willow, fire, lion, rebuiltWall
    case boat, mount, fish
    case ship, columns, goldenGate
}

/** The landmarks of each zone, taken in turn along the path. */
func propsOf(_ zone: Zone) -> [Prop] {
    switch zone {
    case .eden: [.fruitTree, .flowers, .blossomTree, .river]
    case .flood: [.waves, .ark, .cloud, .rainbow]
    case .babel: [.tent, .tower, .palm, .stars]
    case .egypt: [.pyramids, .palm, .seaWalls, .sinai]
    case .land: [.olive, .cityWalls, .hills, .temple]
    case .exile: [.willow, .fire, .lion, .rebuiltWall]
    case .galilee: [.boat, .mount, .olive, .fish]
    case .church: [.ship, .columns, .goldenGate, .waves]
    }
}

/** Draws a landmark in a square of `side` points at `at`. */
func drawProp(_ ctx: GraphicsContext, _ prop: Prop, _ pal: ZonePalette, at: CGPoint, side: CGFloat) {
    let p = pen(ctx, at: at, side: side)
    // A soft shadow on the ground under every landmark.
    if ![.stars, .cloud, .rainbow, .fish].contains(prop) { p.oval(50, 92, 70, 9, Ink.shadow) }
    switch prop {
    case .fruitTree, .blossomTree: drawTree(p, fruit: prop == .fruitTree, pal)
    case .flowers: drawFlowers(p)
    case .river: drawRiver(p, pal)
    case .ark: drawArk(p, pal)
    case .waves: drawWaves(p, pal)
    case .cloud: drawCloud(p, pal)
    case .rainbow: drawRainbow(p)
    case .tower: drawTower(p)
    case .tent: drawTent(p, pal)
    case .palm: drawPalm(p)
    case .stars: drawStarSky(p)
    case .pyramids: drawPyramids(p)
    case .seaWalls: drawSeaWalls(p, pal)
    case .sinai: drawSinai(p)
    case .olive: drawOlive(p)
    case .hills: drawHills(p, pal)
    case .cityWalls: drawCityWalls(p)
    case .temple: drawTemple(p)
    case .willow: drawWillow(p, pal)
    case .fire: drawFire(p)
    case .lion: drawLion(p)
    case .rebuiltWall: drawRebuiltWall(p)
    case .boat: drawBoat(p, pal)
    case .mount: drawMount(p, pal)
    case .fish: drawFish(p)
    case .ship: drawShip(p, pal)
    case .columns: drawColumns(p)
    case .goldenGate: drawGoldenGate(p)
    }
}

private func drawTree(_ p: Pen, fruit: Bool, _ pal: ZonePalette) {
    p.fill(p.path { s in
        s.m(46, 92); s.c(47, 75, 44, 62, 40, 54); s.l(48, 56); s.l(50, 46); s.l(53, 56); s.l(60, 52); s.c(56, 62, 54, 75, 55, 92); s.z()
    }, Ink.wood)
    p.circle(32, 44, 17, Ink.leaf); p.circle(68, 44, 17, Ink.leaf); p.circle(50, 30, 22, Ink.leaf)
    p.circle(46, 26, 15, Ink.leafLight); p.circle(30, 40, 9, Ink.leafLight); p.circle(66, 38, 10, Ink.leafLight)
    let dots: [(CGFloat, CGFloat)] = [(30, 50), (44, 40), (60, 30), (70, 50), (52, 52), (38, 26), (58, 44)]
    for (x, y) in dots {
        if fruit {
            p.circle(x, y, 4.2, c(0xFFE3463A)); p.circle(x - 1.2, y - 1.2, 1.3, c(0x88FFFFFF))
        } else {
            p.circle(x, y, 4, pal.accent); p.circle(x, y, 1.6, Ink.goldLight)
        }
    }
}

private func drawFlowers(_ p: Pen) {
    let flowers: [(CGFloat, CGFloat, Color)] = [(30, 70, c(0xFFF28DB2)), (50, 60, c(0xFFFFFFFF)), (68, 72, c(0xFFF6C744)),
                                                (42, 80, c(0xFFB58BE0)), (60, 84, c(0xFFF28DB2))]
    for (x, y, col) in flowers {
        p.line(x, y + 4, x + 1, 92, Ink.leaf, 2.2)
        p.oval(x + 5, y + 14, 8, 3.5, Ink.leafLight)
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5
            p.circle(x + 4.5 * cos(a), y + 4.5 * sin(a), 3.6, col)
        }
        p.circle(x, y, 2.6, Ink.gold)
    }
}

private func drawRiver(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in
        s.m(0, 70); s.c(25, 58, 45, 82, 70, 70); s.c(82, 64, 92, 66, 100, 70); s.l(100, 86)
        s.c(80, 80, 70, 94, 45, 90); s.c(25, 86, 15, 80, 0, 86); s.z()
    }, pal.water)
    p.stroke(p.path { s in s.m(14, 74); s.c(24, 70, 34, 76, 42, 76) }, c(0x88FFFFFF), 2)
    p.stroke(p.path { s in s.m(58, 80); s.c(66, 76, 76, 76, 86, 76) }, c(0x88FFFFFF), 2)
    for x: CGFloat in [20, 26, 80] {
        p.line(x, 70, x - 2, 52, Ink.leaf, 2.4)
        p.oval(x - 2, 50, 4, 10, c(0xFF9B6A3A))
    }
}

private func drawArk(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(6, 70); s.c(16, 86, 84, 86, 94, 70); s.l(90, 62); s.l(10, 62); s.z() }, Ink.wood)
    for i in 0...2 {
        let d = CGFloat(i)
        p.line(12 + d * 2, 66 + d * 5, 88 - d * 2, 66 + d * 5, Ink.woodDark, 1.4)
    }
    p.rect(22, 42, 56, 21, c(0xFFA8743F), 2)
    p.fill(p.path { s in s.m(16, 43); s.l(50, 28); s.l(84, 43); s.z() }, Ink.woodDark)
    for x: CGFloat in [30, 46, 62] { p.rect(x, 48, 8, 7, c(0xFF4A2D14), 1.5) }
    p.fill(p.path { s in
        s.m(0, 82); s.c(14, 76, 24, 88, 38, 82); s.c(52, 76, 62, 88, 76, 82); s.c(86, 77, 94, 84, 100, 82); s.l(100, 96); s.l(0, 96); s.z()
    }, pal.water)
}

private func drawWaves(_ p: Pen, _ pal: ZonePalette) {
    for r in 0...2 {
        let y = 56 + CGFloat(r) * 13
        p.fill(p.path { s in
            s.m(0, y + 8); s.c(10, y - 4, 22, y - 4, 30, y + 4); s.c(40, y - 6, 56, y - 6, 64, y + 4)
            s.c(74, y - 6, 90, y - 4, 100, y + 6); s.l(100, y + 16); s.l(0, y + 16); s.z()
        }, pal.water.blend(.white, 0.08 * Double(2 - r)))
        p.stroke(p.path { s in s.m(6, y + 2); s.c(12, y - 2, 20, y - 2, 26, y + 2) }, c(0xAAFFFFFF), 1.8)
        p.stroke(p.path { s in s.m(42, y); s.c(48, y - 3, 54, y - 3, 60, y) }, c(0xAAFFFFFF), 1.8)
    }
}

private func drawCloud(_ p: Pen, _ pal: ZonePalette) {
    let cl = pal.night ? c(0xFF7C88A3) : c(0xFFF7FAFD)
    p.circle(32, 46, 14, cl); p.circle(52, 38, 18, cl); p.circle(70, 48, 12, cl); p.rect(20, 46, 62, 14, cl, 7)
    for i in 0...4 {
        let x = 28 + CGFloat(i) * 10
        p.line(x, 66, x - 4, 78 + CGFloat(i % 2) * 5, c(0xFF6E9CCB), 2)
    }
}

private func drawRainbow(_ p: Pen) {
    let bands: [UInt32] = [0xFFE85A4F, 0xFFF39C3D, 0xFFF4D35E, 0xFF6CC070, 0xFF4C9BE0, 0xFF8D6CD9]
    for (i, col) in bands.enumerated() {
        let r = 42 - CGFloat(i) * 4
        p.arc(50 - r, 84 - r, 2 * r, 2 * r, start: 180, sweep: 180, c(col).opacity(0.85), 4)
    }
    drawDove(p, 62, 30, 1)
}

private func drawTower(_ p: Pen) {
    let tiers: [(CGFloat, CGFloat, CGFloat)] = [(14, 86, 72), (22, 70, 56), (30, 54, 40), (38, 38, 24), (44, 24, 12)]
    for (i, tier) in tiers.enumerated() {
        let (x, y, w) = tier
        p.rect(x, y - 10, w, 16, i % 2 == 0 ? c(0xFFD9A76A) : c(0xFFC98F55), 1.5)
        p.rect(x + w * 0.62, y - 10, w * 0.38, 16, c(0x22000000))
        let windows = Int(w / 9)
        for j in 0..<max(windows, 0) { p.rect(x + 3 + CGFloat(j) * 9, y - 5, 3, 6, c(0xFF6E4423)) }
    }
}

private func drawTent(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(10, 88); s.l(44, 34); s.l(84, 88); s.z() }, pal.accent)
    p.fill(p.path { s in s.m(44, 34); s.l(84, 88); s.l(60, 88); s.z() }, c(0x33000000))
    for i in 0...3 {
        let d = CGFloat(i)
        p.line(18 + d * 8, 78 - d * 12, 26 + d * 8, 86 - d * 12, c(0x55FFFFFF), 2)
    }
    p.fill(p.path { s in s.m(38, 88); s.l(46, 62); s.l(54, 88); s.z() }, c(0xFF3F1E14))
    p.line(44, 34, 44, 26, Ink.woodDark, 2.4)
    p.line(10, 88, 2, 92, Ink.woodDark, 1.2); p.line(84, 88, 96, 92, Ink.woodDark, 1.2)
}

private func drawPalm(_ p: Pen) {
    p.fill(p.path { s in s.m(46, 92); s.c(44, 70, 46, 52, 54, 34); s.l(58, 36); s.c(52, 54, 52, 72, 54, 92); s.z() }, c(0xFF9B6A3A))
    for i in 0...4 {
        let d = CGFloat(i)
        p.line(47 + d * 1.5, 84 - d * 11, 53 + d * 1.5, 82 - d * 11, c(0xFF6E4423), 1.2)
    }
    for a: CGFloat in [-160, -120, -70, -25, 15] {
        let r = rad(a)
        let ex = 56 + 32 * cos(r)
        let ey = 36 + 22 * sin(r) + 16
        p.fill(p.path { s in
            s.m(56, 34)
            s.c(56 + 16 * cos(r), 24 + 12 * sin(r), ex, ey - 10, ex, ey)
            s.c(ex - 4 * cos(r), ey - 12, 56 + 8 * cos(r), 38 + 4 * sin(r), 56, 37)
            s.z()
        }, Ink.leaf)
    }
    p.circle(54, 40, 3, c(0xFF6E4423)); p.circle(59, 41, 3, c(0xFF6E4423))
}

private func drawStarSky(_ p: Pen) {
    p.circle(50, 50, 40, c(0xFF27306A))
    let stars: [(CGFloat, CGFloat, CGFloat)] = [(30, 32, 5), (52, 22, 3), (70, 36, 6), (40, 56, 3.5), (64, 62, 4), (28, 70, 3), (50, 76, 5), (76, 58, 2.5)]
    for (x, y, r) in stars { p.star(x, y, r, c(0xFFFFF1A8)) }
    p.ring(50, 50, 40, Ink.gold, 2)
}

private func drawPyramids(_ p: Pen) {
    p.fill(p.path { s in s.m(4, 90); s.l(40, 34); s.l(76, 90); s.z() }, c(0xFFE8B766))
    p.fill(p.path { s in s.m(40, 34); s.l(76, 90); s.l(50, 90); s.z() }, c(0xFFC48C3E))
    p.fill(p.path { s in s.m(52, 90); s.l(76, 54); s.l(100, 90); s.z() }, c(0xFFE2AC58))
    p.fill(p.path { s in s.m(76, 54); s.l(100, 90); s.l(84, 90); s.z() }, c(0xFFB27A30))
}

private func drawSeaWalls(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(0, 92); s.l(0, 30); s.c(14, 24, 24, 34, 34, 28); s.c(30, 50, 34, 72, 40, 92); s.z() }, pal.water)
    p.fill(p.path { s in s.m(100, 92); s.l(100, 30); s.c(86, 24, 76, 34, 66, 28); s.c(70, 50, 66, 72, 60, 92); s.z() }, pal.water)
    p.stroke(p.path { s in s.m(6, 40); s.c(14, 36, 22, 42, 28, 38) }, c(0xAAFFFFFF), 2)
    p.stroke(p.path { s in s.m(94, 46); s.c(86, 42, 80, 48, 72, 44) }, c(0xAAFFFFFF), 2)
    p.stroke(p.path { s in s.m(30, 60); s.c(26, 66, 32, 74, 30, 80) }, c(0x66FFFFFF), 1.6)
    p.fill(p.path { s in s.m(34, 92); s.c(38, 70, 46, 50, 50, 34); s.c(54, 50, 62, 70, 66, 92); s.z() }, c(0xFFF1D08A))
    for (x, y): (CGFloat, CGFloat) in [(46, 84), (52, 74), (49, 62)] { p.oval(x, y, 3, 1.8, c(0x66000000)) }
}

private func drawSinai(_ p: Pen) {
    p.fill(p.path { s in s.m(0, 92); s.l(34, 40); s.l(44, 48); s.l(56, 22); s.l(100, 92); s.z() }, c(0xFFA0694A))
    p.fill(p.path { s in s.m(56, 22); s.l(100, 92); s.l(70, 92); s.l(60, 50); s.z() }, c(0x33000000))
    p.circle(56, 20, 14, c(0x55FFE9A0)); p.circle(56, 20, 8, c(0x88FFE9A0))
    p.circle(46, 14, 9, c(0xFFE7ECF2)); p.circle(60, 10, 11, c(0xFFF3F6FA)); p.circle(70, 16, 8, c(0xFFE7ECF2))
    for a: CGFloat in [-30, -10, 12, 30] {
        let r = rad(a)
        p.line(56 + 10 * sin(r), 26, 56 + 22 * sin(r), 38, c(0xAAFFE27A), 1.6)
    }
}

private func drawOlive(_ p: Pen) {
    p.fill(p.path { s in
        s.m(44, 92); s.c(46, 80, 40, 72, 44, 62); s.c(48, 70, 52, 70, 56, 62); s.c(58, 72, 54, 82, 58, 92); s.z()
    }, c(0xFF7A5A3C))
    for (x, y, r): (CGFloat, CGFloat, CGFloat) in [(34, 50, 16), (64, 50, 16), (50, 38, 18), (48, 54, 14)] { p.circle(x, y, r, Ink.olive) }
    for (x, y, r): (CGFloat, CGFloat, CGFloat) in [(30, 46, 8), (56, 32, 9), (68, 46, 7)] { p.circle(x, y, r, c(0xFF9AAA62)) }
    for (x, y): (CGFloat, CGFloat) in [(36, 56), (58, 44), (46, 36), (66, 56)] { p.oval(x, y, 3, 4, c(0xFF3D4A26)) }
}

private func drawHills(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(0, 92); s.c(10, 50, 40, 46, 56, 70); s.c(66, 56, 90, 54, 100, 80); s.l(100, 92); s.z() }, pal.groundDeep)
    p.fill(p.path { s in s.m(0, 92); s.c(20, 66, 44, 66, 64, 92); s.z() }, pal.groundDeep.blend(.white, 0.18))
    for (x, y): (CGFloat, CGFloat) in [(24, 62), (34, 58), (78, 66)] {
        p.circle(x, y, 4, Ink.olive)
        p.line(x, y + 3, x, y + 7, Ink.woodDark, 1.4)
    }
    for x: CGFloat in [50, 56] {
        p.circle(x, 82, 2.6, .white)
        p.circle(x + 2, 80, 1.4, .white)
    }
}

private func drawCityWalls(_ p: Pen) {
    let light = c(0xFFEADDBE)
    p.rect(4, 52, 92, 38, Ink.stone, 1)
    for i in 0...8 { p.rect(4 + CGFloat(i) * 11, 46, 6, 7, Ink.stone) }
    p.rect(14, 36, 18, 54, light)
    for i in 0...1 { p.rect(14 + CGFloat(i) * 11, 30, 7, 7, light) }
    p.rect(68, 36, 18, 54, light)
    for i in 0...1 { p.rect(68 + CGFloat(i) * 11, 30, 7, 7, light) }
    p.fill(p.path { s in s.m(42, 90); s.l(42, 70); s.c(42, 62, 58, 62, 58, 70); s.l(58, 90); s.z() }, c(0xFF6B4A2E))
    for r in 0...3 {
        let y = 60 + CGFloat(r) * 8
        p.line(4, y, 96, y, Ink.stoneShade, 0.7)
    }
    p.rect(20, 46, 5, 8, c(0xFF6B4A2E), 2); p.rect(74, 46, 5, 8, c(0xFF6B4A2E), 2)
}

private func drawTemple(_ p: Pen) {
    p.circle(50, 44, 34, c(0x33FFE38A))
    p.rect(14, 80, 72, 10, Ink.stone, 1); p.rect(18, 74, 64, 7, Ink.stoneShade, 1)
    p.rect(22, 40, 56, 34, c(0xFFF1E2BC))
    for i in 0...4 { p.rect(25 + CGFloat(i) * 11.5, 42, 4.5, 32, c(0xFFE0CB98)) }
    p.fill(p.path { s in s.m(18, 41); s.l(50, 22); s.l(82, 41); s.z() }, Ink.gold)
    p.fill(p.path { s in s.m(50, 22); s.l(82, 41); s.l(66, 41); s.z() }, Ink.goldDeep)
    p.rect(44, 56, 12, 18, Ink.goldDeep, 1)
    p.line(50, 22, 50, 14, Ink.gold, 2)
}

private func drawWillow(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(0, 82); s.c(30, 74, 60, 90, 100, 78); s.l(100, 92); s.l(0, 92); s.z() }, pal.water)
    p.fill(p.path { s in s.m(46, 86); s.c(46, 66, 44, 50, 50, 34); s.l(54, 34); s.c(52, 54, 54, 70, 56, 86); s.z() }, c(0xFF6E5236))
    p.circle(52, 30, 18, c(0xFF8DAA5A))
    for i in 0...8 {
        let x = 30 + CGFloat(i) * 5.5
        let end = 70 - CGFloat(i % 3) * 6
        p.stroke(p.path { s in s.m(x + 2, 26); s.c(x, 40, x - 2, 56, x - 1, end) }, c(0xFF7E9B4C), 2.2)
    }
    // A harp hung on the willow (Psalm 137).
    p.stroke(p.path { s in s.m(64, 44); s.l(64, 62); s.l(76, 62); s.c(76, 52, 70, 46, 64, 44) }, Ink.gold, 1.6)
    for i in 1...3 {
        let d = CGFloat(i)
        p.line(64 + d * 3, 47 + d * 1.6, 64 + d * 3, 62, Ink.goldLight, 0.7)
    }
}

private func drawFire(_ p: Pen) {
    p.rect(16, 54, 68, 38, c(0xFF7A5A48), 6)
    p.fill(p.path { s in s.m(30, 92); s.l(30, 70); s.c(30, 60, 70, 60, 70, 70); s.l(70, 92); s.z() }, c(0xFF3A2016))
    p.fill(p.path { s in
        s.m(32, 92); s.c(28, 76, 38, 70, 40, 58); s.c(46, 66, 44, 72, 50, 64); s.c(54, 52, 50, 46, 52, 40); s.c(62, 50, 70, 66, 66, 92); s.z()
    }, c(0xFFF06A28))
    p.fill(p.path { s in
        s.m(40, 92); s.c(38, 82, 44, 76, 46, 70); s.c(50, 76, 54, 74, 56, 66); s.c(60, 76, 62, 84, 60, 92); s.z()
    }, c(0xFFFFC145))
    p.circle(50, 64, 26, c(0x22FF9A3C))
}

private func drawLion(_ p: Pen) {
    let body = c(0xFFD9A441), mane = c(0xFFA35F22), mouth = c(0xFF6E3B1A)
    p.fill(p.path { s in
        s.m(46, 62); s.c(60, 56, 82, 58, 86, 72); s.l(86, 88); s.l(78, 88); s.l(76, 76); s.l(60, 78); s.l(58, 88); s.l(50, 88); s.z()
    }, body)
    p.stroke(p.path { s in s.m(86, 72); s.c(94, 68, 96, 58, 92, 54) }, body, 2.4)
    p.circle(92, 53, 3, mane)
    for i in 0...11 {
        let a = CGFloat(i) * .pi / 6
        p.circle(40 + 17 * cos(a), 54 + 17 * sin(a), 7, mane)
    }
    p.circle(40, 54, 18, c(0xFFB66E2A))
    p.circle(40, 55, 12.5, c(0xFFE2B355))
    p.circle(35.5, 52, 1.8, Ink.line); p.circle(44.5, 52, 1.8, Ink.line)
    p.fill(p.path { s in s.m(37, 57); s.l(43, 57); s.l(40, 60); s.z() }, mouth)
    p.stroke(p.path { s in s.m(36, 62); s.q(40, 64, 44, 62) }, mouth, 1.2)
}

private func drawRebuiltWall(_ p: Pen) {
    for r in 0...4 {
        let w = 84 - CGFloat(r) * 10
        let count = Int(w / 14)
        for j in 0..<count {
            let x = 8 + CGFloat(r) * 5 + CGFloat(j) * 14 + CGFloat(r % 2) * 7
            p.rect(x, 80 - CGFloat(r) * 10, 13, 9, (r + j) % 3 == 0 ? Ink.stoneShade : Ink.stone, 1.5)
        }
    }
    p.line(84, 26, 84, 90, Ink.woodDark, 2); p.line(76, 34, 96, 34, Ink.woodDark, 2)
    p.line(90, 34, 88, 48, c(0xFF8B7355), 0.8); p.rect(85, 48, 6, 5, Ink.stoneShade, 1)
}

private func lake(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in
        s.m(0, 78); s.c(20, 72, 40, 84, 60, 78); s.c(76, 74, 90, 80, 100, 76); s.l(100, 96); s.l(0, 96); s.z()
    }, pal.water)
}

private func drawBoat(_ p: Pen, _ pal: ZonePalette) {
    lake(p, pal)
    p.fill(p.path { s in s.m(14, 70); s.l(86, 70); s.c(80, 84, 20, 84, 14, 70); s.z() }, Ink.wood)
    p.line(18, 74, 82, 74, Ink.woodDark, 1.2)
    p.line(50, 70, 50, 22, Ink.woodDark, 2.4)
    p.fill(p.path { s in s.m(52, 24); s.c(70, 36, 74, 52, 70, 66); s.l(52, 66); s.z() }, c(0xFFF7F1E3))
    // The net over the side.
    for i in 0...2 {
        for j in 0...2 {
            let x = 14 + CGFloat(i) * 4, y = 80 + CGFloat(j) * 4
            p.line(x, y, x + 12, y, c(0x55FFFFFF), 0.5)
        }
    }
}

private func drawMount(_ p: Pen, _ pal: ZonePalette) {
    p.fill(p.path { s in s.m(0, 92); s.c(20, 40, 70, 36, 100, 92); s.z() }, pal.groundDeep.blend(.white, 0.1))
    p.fill(p.path { s in s.m(0, 92); s.c(30, 60, 56, 62, 70, 92); s.z() }, pal.groundDeep)
    let robes: [Color] = [c(0xFF8A3B2B), c(0xFF2F5D7C), c(0xFFE0C48C)]
    let crowd: [(CGFloat, CGFloat)] = [(30, 74), (38, 72), (46, 74), (54, 76), (42, 80), (34, 82)]
    for (i, spot) in crowd.enumerated() {
        let (x, y) = spot
        p.circle(x, y - 3, 2.4, Ink.skinDark)
        p.oval(x, y + 2, 4.4, 6, robes[i % 3])
    }
    p.circle(56, 49, 6, c(0x55FFE38A)); p.circle(56, 50, 3, Ink.skin); p.oval(56, 57, 6, 9, c(0xFFB33A2E))
}

private func drawFish(_ p: Pen) {
    for (x, y, d): (CGFloat, CGFloat, CGFloat) in [(30, 46, 1), (62, 64, -1)] {
        p.fill(p.path { s in
            s.m(x - 18 * d, y); s.c(x - 8 * d, y - 12, x + 10 * d, y - 10, x + 16 * d, y)
            s.c(x + 10 * d, y + 10, x - 8 * d, y + 12, x - 18 * d, y); s.z()
        }, c(0xFF7FB2D6))
        p.fill(p.path { s in s.m(x + 14 * d, y); s.l(x + 24 * d, y - 8); s.l(x + 24 * d, y + 8); s.z() }, c(0xFF5F95BE))
        p.circle(x - 10 * d, y - 2, 1.8, Ink.line)
    }
    // Loaves with the fish (Mark 6).
    p.oval(44, 86, 22, 10, c(0xFFD9A15A)); p.oval(62, 88, 20, 9, c(0xFFC98E48))
}

private func drawShip(_ p: Pen, _ pal: ZonePalette) {
    lake(p, pal)
    let hull = c(0xFF7A4A24)
    p.fill(p.path { s in s.m(10, 66); s.l(92, 66); s.c(84, 82, 18, 82, 10, 66); s.z() }, hull)
    p.stroke(p.path { s in s.m(92, 66); s.c(96, 60, 98, 56, 94, 52) }, hull, 3)
    p.line(14, 70, 86, 70, Ink.gold, 1.4)
    p.line(48, 66, 48, 12, Ink.woodDark, 2.6)
    p.fill(p.path { s in
        s.m(26, 22); s.c(38, 18, 58, 18, 70, 22); s.c(74, 36, 74, 48, 70, 58); s.c(58, 54, 38, 54, 26, 58); s.c(22, 46, 22, 34, 26, 22); s.z()
    }, c(0xFFF4E8D0))
    p.fill(p.path { s in s.m(26, 36); s.c(38, 32, 58, 32, 70, 36); s.l(71, 44); s.c(58, 40, 38, 40, 25, 44); s.z() }, c(0xFFB33A2E))
    p.line(28, 20, 70, 20, Ink.woodDark, 1.6)
}

private func drawColumns(_ p: Pen) {
    p.rect(8, 84, 84, 8, Ink.stone, 1)
    p.fill(p.path { s in s.m(6, 34); s.l(50, 16); s.l(94, 34); s.z() }, c(0xFFEADDBE))
    p.rect(6, 34, 88, 7, Ink.stoneShade)
    for i in 0...4 {
        let x = 12 + CGFloat(i) * 17
        p.rect(x, 41, 9, 43, c(0xFFF3E8CF)); p.rect(x - 1.5, 41, 12, 3, Ink.stoneShade); p.rect(x + 6, 41, 3, 43, c(0x14000000))
    }
    p.fill(p.path { s in s.m(36, 30); s.l(50, 22); s.l(64, 30); s.z() }, c(0x22000000))
}

private func drawGoldenGate(_ p: Pen) {
    p.circle(50, 50, 46, c(0x33FFE38A)); p.circle(50, 50, 34, c(0x33FFE38A))
    for a in [0.0, 30, 60, 90, 120, 150] { p.rotated(50, 50, a).line(50, 4, 50, 96, c(0x22FFE38A), 3) }
    p.fill(p.path { s in s.m(18, 92); s.l(18, 44); s.c(18, 24, 82, 24, 82, 44); s.l(82, 92); s.z() }, Ink.gold)
    p.fill(p.path { s in s.m(30, 92); s.l(30, 52); s.c(30, 36, 70, 36, 70, 52); s.l(70, 92); s.z() }, Ink.goldLight)
    p.fill(p.path { s in s.m(36, 92); s.l(36, 56); s.c(36, 44, 64, 44, 64, 56); s.l(64, 92); s.z() }, c(0xFFFFF8DC))
    for x: CGFloat in [24, 76] { p.circle(x, 40, 3, c(0xFF8FD3E8)) }
    p.circle(50, 30, 3.4, c(0xFFE85A4F)); p.circle(50, 30, 1.4, .white)
}

/** The dove with the olive leaf, flying right, in a square of `side` points at `at`. */
func drawDoveAt(_ ctx: GraphicsContext, at: CGPoint, side: CGFloat) { drawDove(pen(ctx, at: at, side: side), 36, 62, 2.2) }

private func drawDove(_ p: Pen, _ x: CGFloat, _ y: CGFloat, _ d: CGFloat) {
    p.fill(p.path { s in
        s.m(x - 12 * d, y + 2 * d); s.c(x - 6 * d, y - 6 * d, x + 8 * d, y - 6 * d, x + 12 * d, y)
        s.c(x + 6 * d, y + 6 * d, x - 6 * d, y + 6 * d, x - 12 * d, y + 2 * d); s.z()
    }, Ink.white)
    p.fill(p.path { s in
        s.m(x - 2 * d, y - 2 * d); s.c(x - 4 * d, y - 16 * d, x + 8 * d, y - 18 * d, x + 10 * d, y - 14 * d)
        s.c(x + 6 * d, y - 8 * d, x + 4 * d, y - 4 * d, x - 2 * d, y - 2 * d); s.z()
    }, c(0xFFE3E7EC))
    p.circle(x + 10 * d, y - 1 * d, 3.5 * d, Ink.white)
    p.circle(x + 11 * d, y - 1.6 * d, 0.8 * d, Ink.line)
    p.fill(p.path { s in s.m(x + 13 * d, y - 1 * d); s.l(x + 16 * d, y); s.l(x + 13 * d, y + 0.6 * d); s.z() }, c(0xFFE9A13B))
    // The olive leaf (Genesis 8:11).
    p.line(x + 14 * d, y + 1 * d, x + 20 * d, y + 5 * d, Ink.olive, 1 * d)
    p.oval(x + 18 * d, y + 3.5 * d, 4 * d, 2 * d, Ink.leafLight)
}

// MARK: - Scenes: the wide landscape at the start of a zone, and the ground under the path

/**
 * The painted landscape of a zone: sky, far hills, ground and its landmarks. At time `t` (seconds; the Journey's
 * ambient clock) trees sway and boats rock a little; `behind` draws over the ground but under the landmarks (water,
 * flocks), `front` over everything.
 */
func drawZoneScene(_ ctx: GraphicsContext, _ size: CGSize, _ zone: Zone, _ pal: ZonePalette, t: Double = 0,
                   behind: ((GraphicsContext, CGSize) -> Void)? = nil, front: ((GraphicsContext, CGSize) -> Void)? = nil,
                   props: [Prop]? = nil) {
    let w = size.width, h = size.height
    ctx.fill(Path(CGRect(origin: .zero, size: size)),
             with: .linearGradient(Gradient(colors: [pal.skyTop, pal.skyLow]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.72)))
    // Stars over the tents of Abraham, and at night everywhere.
    if zone == .babel || pal.night {
        var r = SeededRandom(seed: UInt64(zone.rawValue) &+ 11)
        for _ in 0..<26 {
            let alpha = 0.4 + Double.random(in: 0..<1, using: &r) * 0.6
            let radius = 0.6 + CGFloat.random(in: 0..<1, using: &r) * 1.8
            let x = CGFloat.random(in: 0..<1, using: &r) * w
            let y = CGFloat.random(in: 0..<1, using: &r) * h * 0.45
            ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)), with: .color(c(0xFFFFF4C2).opacity(alpha)))
        }
    }
    let sunX = zone.rawValue % 2 == 0 ? w * 0.86 : w * 0.14
    let sunCol = pal.night ? c(0xFFF1E6C0) : zone == .exile ? c(0xFFFFB25C) : c(0xFFFFE08A)
    let sunY = h * 0.24
    ctx.fill(Path(ellipseIn: CGRect(x: sunX - h * 0.2, y: sunY - h * 0.2, width: h * 0.4, height: h * 0.4)), with: .color(sunCol.opacity(0.25)))
    ctx.fill(Path(ellipseIn: CGRect(x: sunX - h * 0.1, y: sunY - h * 0.1, width: h * 0.2, height: h * 0.2)), with: .color(sunCol))
    // Far hills, then the near ground.
    var far = Path()
    far.move(to: CGPoint(x: 0, y: h * 0.62))
    far.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.56), control1: CGPoint(x: w * 0.2, y: h * 0.42), control2: CGPoint(x: w * 0.35, y: h * 0.5))
    far.addCurve(to: CGPoint(x: w, y: h * 0.58), control1: CGPoint(x: w * 0.65, y: h * 0.44), control2: CGPoint(x: w * 0.85, y: h * 0.46))
    far.addLine(to: CGPoint(x: w, y: h)); far.addLine(to: CGPoint(x: 0, y: h)); far.closeSubpath()
    ctx.fill(far, with: .color(pal.far))
    var near = Path()
    near.move(to: CGPoint(x: 0, y: h * 0.78))
    near.addCurve(to: CGPoint(x: w, y: h * 0.72), control1: CGPoint(x: w * 0.3, y: h * 0.68), control2: CGPoint(x: w * 0.6, y: h * 0.84))
    near.addLine(to: CGPoint(x: w, y: h)); near.addLine(to: CGPoint(x: 0, y: h)); near.closeSubpath()
    ctx.fill(near, with: .linearGradient(Gradient(colors: [pal.ground, pal.groundDeep]), startPoint: CGPoint(x: 0, y: h * 0.7), endPoint: CGPoint(x: 0, y: h)))
    if zone == .flood || zone == .galilee || zone == .church {
        var sea = Path()
        sea.move(to: CGPoint(x: 0, y: h * 0.8))
        sea.addCurve(to: CGPoint(x: w, y: h * 0.78), control1: CGPoint(x: w * 0.3, y: h * 0.76), control2: CGPoint(x: w * 0.6, y: h * 0.84))
        sea.addLine(to: CGPoint(x: w, y: h)); sea.addLine(to: CGPoint(x: 0, y: h)); sea.closeSubpath()
        ctx.fill(sea, with: .color(pal.water))
    }
    behind?(ctx, size)
    let props = props ?? propsOf(zone)
    // Two main landmarks, one on each side, and a smaller one between (a scene may bring fewer).
    let phases: [Double] = [2.1, 0.4, 3.3]
    for index in [1, 0, 2] where props.indices.contains(index) {
        let box = scenePropBox(size, index)
        drawLivingProp(ctx, props[index], pal, at: box.at, side: box.side, t: t, phase: phases[index])
    }
    front?(ctx, size)
}

/** Where a zone scene puts landmark `index` (0 right, 1 left, 2 middle): its top-left corner and side. */
func scenePropBox(_ size: CGSize, _ index: Int) -> (at: CGPoint, side: CGFloat) {
    let w = size.width, h = size.height
    let side = h * 0.66
    switch index {
    case 0: return (CGPoint(x: w - side * 1.02, y: h - side * 1.02), side)
    case 1: return (CGPoint(x: w * 0.02, y: h - side), side)
    default: return (CGPoint(x: w * 0.5 - side * 0.3, y: h - side * 0.64), side * 0.6)
    }
}

private let swayingProps: Set<Prop> = [.fruitTree, .blossomTree, .palm, .olive, .willow, .flowers]
private let floatingProps: Set<Prop> = [.ark, .boat, .ship]

/** A landmark that lives: trees sway from their foot, boats rock and rise on the swell, the rest stands still. */
private func drawLivingProp(_ ctx: GraphicsContext, _ prop: Prop, _ pal: ZonePalette, at: CGPoint, side: CGFloat, t: Double, phase: Double) {
    if swayingProps.contains(prop) {
        var c = ctx
        turn(&c, around: CGPoint(x: at.x + side / 2, y: at.y + side * 0.92), degrees: sin(t * 0.8 + phase) * 1.8)
        drawProp(c, prop, pal, at: at, side: side)
    } else if floatingProps.contains(prop) {
        var c = ctx
        c.translateBy(x: 0, y: CGFloat(sin(t * 1.2 + phase)) * side * 0.018)
        turn(&c, around: CGPoint(x: at.x + side / 2, y: at.y + side * 0.85), degrees: sin(t * 0.9 + phase) * 2.4)
        if prop == .ship {
            // The sail fills and slackens a little with the wind.
            let foot = CGPoint(x: at.x + side / 2, y: at.y + side)
            c.translateBy(x: foot.x, y: foot.y)
            c.scaleBy(x: 1 + CGFloat(sin(t * 1.6 + phase)) * 0.012, y: 1)
            c.translateBy(x: -foot.x, y: -foot.y)
        }
        drawProp(c, prop, pal, at: at, side: side)
    } else {
        drawProp(ctx, prop, pal, at: at, side: side)
    }
}

private func turn(_ ctx: inout GraphicsContext, around p: CGPoint, degrees: Double) {
    ctx.translateBy(x: p.x, y: p.y)
    ctx.rotate(by: .degrees(degrees))
    ctx.translateBy(x: -p.x, y: -p.y)
}

/** The ground of a stretch of path: the zone's earth with tufts, flowers or waves, the same on every visit. */
func drawGround(_ ctx: GraphicsContext, _ size: CGSize, _ zone: Zone, _ pal: ZonePalette, seed: UInt64) {
    ctx.fill(Path(CGRect(origin: .zero, size: size)),
             with: .linearGradient(Gradient(colors: [pal.ground, pal.ground.blend(pal.groundDeep, 0.3), pal.ground]),
                                   startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    var r = SeededRandom(seed: seed)
    let tuft = pal.groundDeep.blend(pal.ground, 0.2)
    let sea = zone == .flood
    let round = StrokeStyle(lineWidth: 2.4, lineCap: .round)
    for _ in 0..<12 {
        let x = CGFloat.random(in: 0..<1, using: &r) * size.width
        let y = CGFloat.random(in: 0..<1, using: &r) * size.height
        let s = 4 + CGFloat.random(in: 0..<1, using: &r) * 6
        if sea {
            ctx.stroke(arcPath(CGRect(x: x - s * 2, y: y - s, width: s * 4, height: s * 2), start: 200, sweep: 140),
                       with: .color(c(0x66FFFFFF)), lineWidth: 2)
        } else {
            var p = Path()
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x - s * 0.5, y: y - s))
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + s * 0.2, y: y - s * 1.2))
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + s * 0.7, y: y - s * 0.8))
            ctx.stroke(p, with: .color(tuft), style: round)
        }
    }
    if !pal.night && (zone == .eden || zone == .land || zone == .galilee) {
        let colors = [c(0xFFF28DB2), c(0xFFFFFFFF), c(0xFFF6C744)]
        for _ in 0..<5 {
            let x = CGFloat.random(in: 0..<1, using: &r) * size.width
            let y = CGFloat.random(in: 0..<1, using: &r) * size.height
            let col = colors[Int.random(in: 0..<3, using: &r)]
            ctx.fill(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: .color(col))
            ctx.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)), with: .color(Ink.gold))
        }
    }
}

/** The painted landscape of a zone, as a view; the caller sets its size. */
struct ZoneScene: View {
    @Environment(\.agape) private var theme
    let zone: Zone

    var body: some View {
        let pal = zonePalette(zone, dark: theme.colors.isDark)
        Canvas { ctx, size in drawZoneScene(ctx, size, zone, pal) }
            .accessibilityHidden(true)
    }
}

/**
 * The gate between two worlds: an arch of stone and gold in front of the next world's landscape. Closed, its wooden
 * doors are barred; `open`, they stand wide and light falls through.
 */
struct WorldGateArt: View {
    @Environment(\.agape) private var theme
    let zone: Zone
    let open: Bool
    /** Alive with the Journey's scene clock (still with Reduce Motion); a still picture when false. */
    var living = false

    var body: some View {
        let pal = zonePalette(zone, dark: theme.colors.isDark)
        SceneClock(running: living) { t in
            Canvas { ctx, size in
                drawLivingScene(ctx, size, zone, pal, t: t)
                let side = size.height * 0.96
                drawGate(pen(ctx, at: CGPoint(x: size.width / 2 - side / 2, y: size.height - side), side: side), pal, open)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private func drawGate(_ p: Pen, _ pal: ZonePalette, _ open: Bool) {
    p.oval(50, 97, 92, 8, Ink.shadow)
    // Light through the opening, or the dark of closed doors.
    let inside = p.path { s in s.m(30, 96); s.l(30, 44); s.c(30, 26, 70, 26, 70, 44); s.l(70, 96); s.z() }
    if open {
        p.fill(inside, .linearGradient(Gradient(colors: [c(0xFFFFF6D6), c(0xFFFFE39A)]), startPoint: p.o(0, 30), endPoint: p.o(0, 96)))
        for a in [-24.0, -12, 0, 12, 24] { p.rotated(50, 96, a).line(50, 92, 50, 34, c(0x55FFFFFF), 3) }
        // The doors swung back against the pillars.
        p.fill(p.path { s in s.m(30, 96); s.l(30, 46); s.l(22, 50); s.l(22, 94); s.z() }, Ink.wood)
        p.fill(p.path { s in s.m(70, 96); s.l(70, 46); s.l(78, 50); s.l(78, 94); s.z() }, Ink.woodDark)
    } else {
        p.fill(inside, Ink.wood)
        p.line(50, 34, 50, 96, Ink.woodDark, 1.4)
        for r in 0...3 {
            for x: CGFloat in [36, 44, 56, 64] { p.circle(x, 52 + CGFloat(r) * 12, 1.3, Ink.gold) }
        }
        p.rect(32, 62, 36, 4, Ink.woodDark, 1)
        p.ring(54, 72, 3, Ink.gold, 1.2)
    }
    // Pillars with gold capitals, and the arch with its keystone.
    for x: CGFloat in [16, 70] {
        p.rect(x, 40, 14, 56, Ink.stone, 1)
        p.rect(x + 9, 40, 5, 56, c(0x18000000))
        p.rect(x - 2, 36, 18, 6, Ink.gold, 1)
        p.rect(x - 2, 92, 18, 6, Ink.stoneShade, 1)
        for i in 0...3 {
            let lx = x + 3 + CGFloat(i) * 3
            p.line(lx, 44, lx, 90, c(0x14000000), 0.7)
        }
    }
    let arch = p.path { s in s.m(23, 38); s.c(23, 10, 77, 10, 77, 38) }
    p.stroke(arch, Ink.stone, 14)
    p.stroke(arch, Ink.gold, 2)
    p.stroke(p.path { s in s.m(16, 38); s.c(16, 2, 84, 2, 84, 38) }, Ink.goldDeep, 1.2)
    p.fill(p.path { s in s.m(45, 8); s.l(55, 8); s.l(53, 20); s.l(47, 20); s.z() }, Ink.gold)
    // A banner in the colour of the next world.
    p.fill(p.path { s in s.m(34, 24); s.l(66, 24); s.l(64, 30); s.l(66, 36); s.l(34, 36); s.l(36, 30); s.z() }, pal.accent)
    p.line(38, 30, 62, 30, c(0x66FFFFFF), 1)
    // Lamps on the pillars.
    for x: CGFloat in [23, 77] {
        p.circle(x, 32, open ? 4.5 : 2.6, open ? c(0x88FFD27A) : c(0x55FFD27A))
        p.circle(x, 32, 1.6, Ink.flame)
    }
}

/** A landmark on its own, as a view. */
struct PropArt: View {
    @Environment(\.agape) private var theme
    let prop: Prop
    let zone: Zone
    var size: CGFloat = 72

    var body: some View {
        let pal = zonePalette(zone, dark: theme.colors.isDark)
        Canvas { ctx, s in drawProp(ctx, prop, pal, at: .zero, side: s.width) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Figures: Bible people in round medallions, in the manner of an icon

/** The medallion figures of a zone, taken in turn along the path (see `Figures.ofZone`). */
func figuresOf(_ zone: Zone, _ book: String) -> [JourneyFigure] { Figures.ofZone(zone, book) }

private enum Hair { case long, short, curly, bald }
private enum Beard { case shaven, short, long, pointed }
private enum Sign { case plain, dove, stars, coat, staffTablets, harp, temple, fire, scroll, keys, letter }

private struct Look {
    let hair: Hair
    let hairARGB: UInt32
    let beard: Beard
    let mantleARGB: UInt32
    let tunicARGB: UInt32
    let sign: Sign
    var crown = false
    var skyARGB: (UInt32, UInt32)? = nil

    init(hair: Hair, hairARGB: UInt32, beard: Beard, mantle: UInt32, tunic: UInt32, sign: Sign, crown: Bool = false, sky: (UInt32, UInt32)? = nil) {
        self.hair = hair; self.hairARGB = hairARGB; self.beard = beard; mantleARGB = mantle; tunicARGB = tunic
        self.sign = sign; self.crown = crown; skyARGB = sky
    }

    // Mantles, tunics and skies are earth pigments, toned down to sit with parchment and sepia (see `iconTone`).
    var mantle: Color { iconTone(argb: mantleARGB) }
    var tunic: Color { iconTone(argb: tunicARGB) }
    var sky: (Color, Color)? { skyARGB.map { (iconTone(argb: $0.0), iconTone(argb: $0.1)) } }
    /** The toned colours as numbers, for the test that keeps them muted. */
    var toned: [GameRGB] {
        [mantleARGB, tunicARGB].map { iconTone(GameRGB(argb: $0)) } + (skyARGB.map { [iconTone(GameRGB(argb: $0.0)), iconTone(GameRGB(argb: $0.1))] } ?? [])
    }

    var hairColor: Color { c(hairARGB) }

    /** Light hair (white, grey) gets darker brows, so the face keeps its eyes. */
    var browColor: Color {
        let r = Double((hairARGB >> 16) & 0xFF) / 255, g = Double((hairARGB >> 8) & 0xFF) / 255, b = Double(hairARGB & 0xFF) / 255
        return 0.3 * r + 0.59 * g + 0.11 * b > 0.7 ? c(0xFF8C8378) : hairColor
    }
}

private let looks: [String: Look] = [
    Figures.noah.id: Look(hair: .long, hairARGB: 0xFFE9E4DA, beard: .long, mantle: 0xFF3E6E9E, tunic: 0xFFE3D2A8, sign: .dove),
    Figures.abraham.id: Look(hair: .long, hairARGB: 0xFFF2EEE6, beard: .long, mantle: 0xFFB5523B, tunic: 0xFFEBD8A8, sign: .stars,
                             sky: (0xFF1F2860, 0xFF46519A)),
    Figures.joseph.id: Look(hair: .short, hairARGB: 0xFF3B2414, beard: .shaven, mantle: 0xFF2F7DBF, tunic: 0xFFF3E6C4, sign: .coat),
    Figures.moses.id: Look(hair: .long, hairARGB: 0xFFD9D2C4, beard: .long, mantle: 0xFFB33A2E, tunic: 0xFF2F5D7C, sign: .staffTablets),
    Figures.david.id: Look(hair: .curly, hairARGB: 0xFF6B3A1C, beard: .short, mantle: 0xFF7A3D8F, tunic: 0xFFF0DFB4, sign: .harp, crown: true),
    Figures.solomon.id: Look(hair: .short, hairARGB: 0xFF3B2414, beard: .short, mantle: 0xFF2F5D7C, tunic: 0xFFF0DFB4, sign: .temple, crown: true),
    Figures.elijah.id: Look(hair: .long, hairARGB: 0xFF8C8378, beard: .long, mantle: 0xFF8A4B2A, tunic: 0xFFD9C49A, sign: .fire,
                            sky: (0xFFE85A2A, 0xFFFFC46B)),
    Figures.isaiah.id: Look(hair: .long, hairARGB: 0xFFCFC7BA, beard: .long, mantle: 0xFF2E7A62, tunic: 0xFFEADDBE, sign: .scroll),
    Figures.peter.id: Look(hair: .curly, hairARGB: 0xFFE6E1D8, beard: .short, mantle: 0xFFE0B23E, tunic: 0xFF2F5D9C, sign: .keys),
    Figures.paul.id: Look(hair: .bald, hairARGB: 0xFF4A2E1C, beard: .pointed, mantle: 0xFFB33A2E, tunic: 0xFF2F5D9C, sign: .letter),
]

/** Joseph's coat of many colours (Genesis 37:3), in the same earth pigments. */
private let coatARGB: [UInt32] = [0xFFE85A4F, 0xFFF4D35E, 0xFF6CC070, 0xFF4C9BE0]
private let coatColours: [Color] = coatARGB.map { iconTone(argb: $0) }

/** Every colour a medallion's figure wears or stands against, for the test that keeps them muted. */
var medallionColours: [GameRGB] { looks.values.flatMap(\.toned) + coatARGB.map { iconTone(GameRGB(argb: $0)) } }


/** A Bible figure in its round medallion, with a gold rim, against the zone's sky. */
struct FigureMedallion: View {
    @Environment(\.agape) private var theme
    let figure: JourneyFigure
    let zone: Zone
    var size: CGFloat = 76
    /** Drawn as a sepia study (a story not played yet, see `SceneTone`). */
    var sepia = false

    var body: some View {
        let pal = zonePalette(zone, dark: theme.colors.isDark)
        Canvas { ctx, s in
            var g = ctx
            if sepia { g.addFilter(.colorMatrix(sepiaMatrix)) }
            drawMedallion(pen(g, s), figure, pal)
        }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private func drawMedallion(_ p: Pen, _ figure: JourneyFigure, _ pal: ZonePalette) {
    let look = looks[figure.id]
    p.oval(50, 97, 70, 6, Ink.shadow)
    let rim = Path(ellipseIn: CGRect(origin: p.o(2, 0), size: p.s(96, 96)))
    p.fill(rim, .radialGradient(Gradient(colors: [Ink.goldLight, Ink.gold, Ink.goldDeep]), center: p.o(40, 36), startRadius: 0, endRadius: 60 * p.k))
    p.ring(50, 48, 47, Ink.goldDeep, 1.2)
    // Little pearls on the rim, as on a painted icon frame.
    for i in 0..<16 {
        let a = CGFloat(i) * .pi / 8
        p.circle(50 + 44.5 * cos(a), 48 + 44.5 * sin(a), 1.2, Ink.goldLight)
    }
    let inner = Path(ellipseIn: CGRect(origin: p.o(9, 7), size: p.s(82, 82)))
    let q = p.clipped(inner)
    let sky = look?.sky ?? (pal.skyTop, pal.skyLow)
    q.fill(Path(CGRect(origin: p.o(9, 7), size: p.s(82, 82))),
           .linearGradient(Gradient(colors: [sky.0, sky.1]), startPoint: p.o(0, 7), endPoint: p.o(0, 89)))
    if figure.id == Figures.treeOfLife.id {
        drawTreeOfLife(q)
    } else if let look {
        drawBust(q, look)
    }
    p.ring(50, 48, 41, Ink.goldDeep, 1.4)
}

private func drawTreeOfLife(_ p: Pen) {
    p.fill(p.path { s in s.m(0, 76); s.c(30, 70, 70, 70, 100, 76); s.l(100, 100); s.l(0, 100); s.z() }, Ink.leafLight)
    // The four rivers of Eden (Genesis 2:10).
    for d: CGFloat in [-1.4, -0.5, 0.5, 1.4] {
        p.stroke(p.path { s in s.m(50, 80); s.c(50 + d * 8, 84, 50 + d * 14, 88, 50 + d * 22, 96) }, c(0xFF4FA9D8), 2.4)
    }
    p.fill(p.path { s in
        s.m(46, 80); s.c(47, 66, 44, 56, 40, 50); s.l(47, 52); s.l(50, 44); s.l(53, 52); s.l(60, 48); s.c(56, 56, 53, 66, 54, 80); s.z()
    }, Ink.wood)
    p.circle(50, 34, 26, c(0x44FFE38A))
    p.circle(36, 38, 12, Ink.leaf); p.circle(64, 38, 12, Ink.leaf); p.circle(50, 28, 16, Ink.leaf)
    p.circle(46, 24, 9, Ink.leafLight); p.circle(62, 34, 6, Ink.leafLight)
    for (x, y): (CGFloat, CGFloat) in [(36, 40), (50, 22), (62, 40), (46, 34), (56, 28), (42, 28)] {
        p.circle(x, y, 3.2, Ink.gold)
        p.circle(x - 0.8, y - 0.8, 1, Ink.goldLight)
    }
}

private func drawBust(_ p: Pen, _ look: Look) {
    // Signs that stand behind the figure.
    switch look.sign {
    case .stars:
        let stars: [(CGFloat, CGFloat, CGFloat)] = [(22, 22, 3.5), (78, 22, 4), (84, 42, 2.6), (16, 44, 2.4), (70, 12, 2), (30, 12, 2)]
        for (x, y, r) in stars { p.star(x, y, r, c(0xFFFFF1A8)) }
    case .fire:
        p.fill(p.path { s in
            s.m(10, 100); s.c(14, 70, 22, 60, 18, 40); s.c(28, 52, 30, 62, 32, 70); s.l(68, 70)
            s.c(70, 62, 72, 52, 82, 40); s.c(78, 60, 86, 70, 90, 100); s.z()
        }, c(0xAAFFE08A))
    case .temple:
        p.rect(64, 62, 24, 26, c(0xFFF1E2BC))
        p.fill(p.path { s in s.m(62, 63); s.l(76, 53); s.l(90, 63); s.z() }, Ink.gold)
        p.rect(73, 74, 6, 14, Ink.goldDeep)
    default: break
    }
    // Halo.
    p.circle(50, 40, 22, Ink.gold.opacity(0.9)); p.ring(50, 40, 22, Ink.goldDeep, 1); p.ring(50, 40, 19, Ink.goldLight.opacity(0.7), 0.8)
    // Long hair falls behind the shoulders.
    if look.hair == .long {
        p.fill(p.path { s in s.m(36, 40); s.c(34, 26, 66, 26, 64, 40); s.l(66, 64); s.c(58, 68, 42, 68, 34, 64); s.z() }, look.hairColor)
    }
    // Mantle and tunic.
    p.fill(p.path { s in s.m(8, 100); s.c(12, 80, 26, 66, 40, 63); s.l(60, 63); s.c(74, 66, 88, 80, 92, 100); s.z() }, look.mantle)
    if look.sign == .coat {
        // Joseph's coat of many colours (Genesis 37:3).
        for (i, col) in coatColours.enumerated() {
            let d = CGFloat(i)
            p.stroke(p.path { s in s.m(14 + d * 6, 100); s.c(20 + d * 5, 86, 30 + d * 3, 74, 42, 66) }, col, 3)
            p.stroke(p.path { s in s.m(86 - d * 6, 100); s.c(80 - d * 5, 86, 70 - d * 3, 74, 58, 66) }, col, 3)
        }
    }
    p.fill(p.path { s in s.m(40, 63); s.l(60, 63); s.l(50, 82); s.z() }, look.tunic)
    // The himation's fold over one shoulder.
    p.stroke(p.path { s in s.m(28, 70); s.c(40, 78, 52, 88, 60, 100) }, Color.black.opacity(0.18), 3)
    p.stroke(p.path { s in s.m(64, 66); s.c(70, 76, 74, 88, 76, 100) }, Color.white.opacity(0.16), 2)
    // Neck and head.
    p.rect(45, 52, 10, 13, Ink.skinShade, 3)
    p.oval(50, 42, 25, 29, Ink.skin)
    p.oval(37.5, 44, 4, 6, Ink.skinShade); p.oval(62.5, 44, 4, 6, Ink.skinShade)
    // Hair on top.
    switch look.hair {
    case .long:
        p.fill(p.path { s in s.m(37, 42); s.c(36, 26, 64, 26, 63, 42); s.c(60, 34, 54, 32, 50, 33); s.c(46, 32, 40, 34, 37, 42); s.z() }, look.hairColor)
    case .short:
        p.fill(p.path { s in s.m(37, 41); s.c(36, 25, 64, 25, 63, 41); s.c(61, 35, 57, 33, 52, 34); s.c(47, 32, 41, 34, 37, 41); s.z() }, look.hairColor)
    case .curly:
        for (x, y): (CGFloat, CGFloat) in [(38, 36), (42, 30), (48, 28), (54, 28), (59, 31), (62, 37), (37, 42), (63, 42)] {
            p.circle(x, y, 5, look.hairColor)
        }
        for (x, y): (CGFloat, CGFloat) in [(44, 31), (52, 30), (58, 34)] { p.circle(x, y, 1.6, Color.white.opacity(0.25)) }
    case .bald:
        p.fill(p.path { s in s.m(37, 47); s.c(36, 40, 38, 36, 41, 34); s.l(41, 47); s.z() }, look.hairColor)
        p.fill(p.path { s in s.m(63, 47); s.c(64, 40, 62, 36, 59, 34); s.l(59, 47); s.z() }, look.hairColor)
        p.oval(46, 32, 8, 3, Color.white.opacity(0.25))
    }
    if look.crown {
        p.fill(p.path { s in
            s.m(38, 33); s.l(38, 24); s.l(42, 28); s.l(46, 21); s.l(50, 27); s.l(54, 21); s.l(58, 28); s.l(62, 24); s.l(62, 33); s.z()
        }, Ink.gold)
        p.rect(38, 30, 24, 4, Ink.goldDeep, 1)
        p.circle(50, 31.5, 1.4, c(0xFFE85A4F)); p.circle(43, 31.5, 1, c(0xFF4C9BE0)); p.circle(57, 31.5, 1, c(0xFF4C9BE0))
    }
    // Eyes, brows, nose.
    let brow = look.browColor
    p.oval(45, 43, 3.2, 2.4, Ink.line); p.oval(55, 43, 3.2, 2.4, Ink.line)
    p.circle(45.6, 42.6, 0.6, .white); p.circle(55.6, 42.6, 0.6, .white)
    p.stroke(p.path { s in s.m(42, 39.5); s.q(45, 38, 48, 39.5) }, brow, 1.1)
    p.stroke(p.path { s in s.m(52, 39.5); s.q(55, 38, 58, 39.5) }, brow, 1.1)
    p.stroke(p.path { s in s.m(50, 44); s.q(48.6, 48, 50.6, 49) }, Ink.skinDark, 1)
    // Beard (with the mouth showing through), or a calm mouth.
    if look.beard == .shaven {
        p.stroke(p.path { s in s.m(47.4, 52.4); s.q(50, 53.6, 52.6, 52.4) }, c(0xFFA0553C), 1.1)
    } else {
        let end: CGFloat = look.beard == .long ? 74 : look.beard == .pointed ? 66 : 59
        let width: CGFloat = look.beard == .pointed ? 8 : 12
        p.fill(p.path { s in
            s.m(38, 44); s.c(38, 54, 44, end - 4, 50, end); s.c(56, end - 4, 62, 54, 62, 44)
            s.c(60, 50, 56, 50, 54, 50); s.c(52, 49, 48, 49, 46, 50); s.c(44, 50, 40, 50, 38, 44); s.z()
        }, look.hairColor)
        p.stroke(p.path { s in s.m(50 - width / 3, 51); s.c(48, 49.4, 52, 49.4, 50 + width / 3, 51) }, look.hairColor, 2.4)
        p.stroke(p.path { s in s.m(48, 53); s.q(50, 54, 52, 53) }, c(0xFF8A4A36), 1)
        if look.beard == .long {
            for i in 0...2 {
                let x = 45 + CGFloat(i) * 5
                p.stroke(p.path { s in s.m(x, 58); s.c(x, 63, 47 + CGFloat(i) * 3, 68, 50, 71) }, Color.black.opacity(0.08), 0.8)
            }
        }
    }
    // Signs held in front.
    switch look.sign {
    case .dove:
        drawDove(p, 74, 30, 0.9)
    case .staffTablets:
        p.line(24, 30, 20, 100, Ink.woodDark, 3)
        p.stroke(p.path { s in s.m(24, 30); s.c(24, 22, 32, 22, 32, 28) }, Ink.woodDark, 3)
        p.fill(p.path { s in s.m(62, 92); s.l(62, 70); s.c(62, 64, 70, 64, 70, 70); s.l(70, 92); s.z() }, c(0xFFD9D2C4))
        p.fill(p.path { s in s.m(70, 92); s.l(70, 70); s.c(70, 64, 78, 64, 78, 70); s.l(78, 92); s.z() }, c(0xFFCBC3B3))
        for i in 0...3 {
            let y = 74 + CGFloat(i) * 4
            p.line(64, y, 68, y, c(0xFF8C8378), 0.8)
            p.line(72, y, 76, y, c(0xFF8C8378), 0.8)
        }
    case .harp:
        p.stroke(p.path { s in s.m(64, 62); s.l(64, 94); s.l(86, 94); s.c(88, 80, 78, 66, 64, 62) }, Ink.gold, 2.6)
        for i in 1...4 {
            let d = CGFloat(i)
            p.line(64 + d * 4.4, 63 + d * 2.6, 64 + d * 4.4, 94, Ink.goldLight, 0.8)
        }
    case .scroll, .letter:
        let t = p.rotated(72, 80, -14)
        t.rect(60, 70, 26, 20, c(0xFFF4E8C8), 1)
        t.oval(60, 80, 5, 22, c(0xFFE0CB98)); t.oval(86, 80, 5, 22, c(0xFFE0CB98))
        for i in 0...3 {
            let y = 74 + CGFloat(i) * 4
            t.line(64, y, 82, y, c(0xFF8C7A55), 0.7)
        }
        if look.sign == .letter { t.circle(73, 88, 3, c(0xFFB33A2E)) }
    case .keys:
        for d in [-1.0, 1.0] {
            let col = d < 0 ? Ink.gold : c(0xFFD8DDE3)
            let t = p.rotated(74, 82, 32 * d)
            t.line(74, 68, 74, 96, col, 2.4)
            t.ring(74, 64, 4, col, 2)
            t.line(74, 92, 79, 92, col, 2); t.line(74, 88, 78, 88, col, 2)
        }
    default: break
    }
}

/** The gold seal of a milestone: a scalloped medal with ribbons, a crown and the gate of the Temple. */
struct MilestoneSeal: View {
    var size: CGFloat = 84
    var done = false
    var locked = false

    var body: some View {
        Canvas { ctx, s in drawSeal(pen(ctx, s), done: done, locked: locked) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private func drawSeal(_ p: Pen, done: Bool, locked: Bool) {
    let gold = locked ? c(0xFFCFC6B4) : Ink.gold
    let deep = locked ? c(0xFF9F9686) : Ink.goldDeep
    let light = locked ? c(0xFFE9E4D8) : Ink.goldLight
    p.oval(50, 96, 70, 7, Ink.shadow)
    // Ribbons below the seal.
    p.fill(p.path { s in s.m(32, 70); s.l(24, 98); s.l(34, 92); s.l(40, 100); s.l(46, 74); s.z() }, locked ? c(0xFFB9B1A2) : c(0xFFB33A2E))
    p.fill(p.path { s in s.m(68, 70); s.l(76, 98); s.l(66, 92); s.l(60, 100); s.l(54, 74); s.z() }, locked ? c(0xFFA8A090) : c(0xFF8E2A22))
    let seal = p.path { s in
        let n = 24
        for i in 0...n {
            let a = CGFloat(i) * 2 * .pi / CGFloat(n) - .pi / 2
            let r: CGFloat = i % 2 == 0 ? 45 : 41
            if i == 0 { s.m(50 + r * cos(a), 46 + r * sin(a)) } else { s.l(50 + r * cos(a), 46 + r * sin(a)) }
        }
        s.z()
    }
    p.fill(seal, .radialGradient(Gradient(colors: [light, gold, deep]), center: p.o(40, 34), startRadius: 0, endRadius: 60 * p.k))
    p.ring(50, 46, 34, deep, 1.4)
    p.circle(50, 46, 32, done ? gold : light.opacity(0.55))
    // The gate of the Temple, under a crown.
    p.fill(p.path { s in s.m(36, 66); s.l(36, 46); s.c(36, 34, 64, 34, 64, 46); s.l(64, 66); s.z() }, deep)
    p.fill(p.path { s in s.m(42, 66); s.l(42, 49); s.c(42, 41, 58, 41, 58, 49); s.l(58, 66); s.z() }, light)
    p.fill(p.path { s in s.m(37, 31); s.l(37, 21); s.l(43, 26); s.l(50, 17); s.l(57, 26); s.l(63, 21); s.l(63, 31); s.z() }, deep)
    p.circle(50, 16, 2.2, light)
    if done { p.stroke(p.path { s in s.m(44, 57); s.l(48.5, 61.5); s.l(57, 51) }, deep, 3.4) }
}

// MARK: - Tobias: the reader's travel companion

private enum Pilgrim {
    static let tunic = c(0xFFC2603E)
    static let tunicShade = c(0xFF9E4A2E)
    static let cloak = c(0xFF2F6E7C)
    static let cloakShade = c(0xFF22525D)
    static let belt = c(0xFFD9A441)
    static let bag = c(0xFFA27C38)
    static let bagShade = c(0xFF7E5E28)
    static let hair = c(0xFF4A2E1C)
    static let hat = c(0xFFE2C27F)
    static let hatShade = c(0xFFC49F58)
    static let staff = c(0xFF7A5230)
    static let gourd = c(0xFFD08A3A)
    static let dog = c(0xFFC99A62)
    static let dogShade = c(0xFFA07444)
    static let dogEar = c(0xFF7E5A38)
    static let legs = c(0xFF8C6A4E)
}

/**
 * Tobias, the young pilgrim of the book of Tobit, with his travelling hat, staff, satchel and his dog (Tobit 6 and
 * 11): the reader's companion on the Bible Journey. Drawn in a box of 100 × 116 and scaled to `size` wide; `sad`
 * turns his face down when the hearts run out.
 */
struct Tobias: View {
    var size: CGFloat = 74
    var sad = false
    /** Drawn as a sepia study (a story not played yet, see `SceneTone`). */
    var sepia = false

    var body: some View {
        Canvas { ctx, s in
            var g = ctx
            if sepia { g.addFilter(.colorMatrix(sepiaMatrix)) }
            drawTobias(pen(g, s), sad: sad)
        }
            .frame(width: size, height: size * 1.16)
            .accessibilityHidden(true)
    }
}

private func drawTobias(_ p: Pen, sad: Bool) {
    p.oval(52, 110, 80, 9, Ink.shadow)
    // The dog, sitting at his feet and looking up.
    p.fill(p.path { s in s.m(14, 108); s.c(8, 100, 10, 88, 20, 86); s.c(30, 84, 36, 94, 34, 108); s.z() }, Pilgrim.dog)
    p.stroke(p.path { s in s.m(32, 104); s.c(40, 102, 42, 94, 40, 88) }, Pilgrim.dog, 3.4)
    p.line(19, 98, 18, 108, Pilgrim.dogShade, 2.6); p.line(25, 98, 25, 108, Pilgrim.dogShade, 2.6)
    p.circle(16, 80, 9, Pilgrim.dog)
    p.oval(9, 83, 9, 6.5, Pilgrim.dog)
    p.circle(5.4, 82, 1.8, Ink.line)
    p.circle(14.5, 78.5, 1.4, Ink.line); p.circle(14.9, 78.1, 0.45, .white)
    p.fill(p.path { s in s.m(18, 73); s.c(24, 72, 26, 80, 23, 86); s.c(20, 84, 18, 78, 18, 73); s.z() }, Pilgrim.dogEar)
    p.stroke(p.path { s in s.m(7, 86); s.q(9, 87.5, 11, 86) }, Ink.line, 0.8)
    // Staff with a water gourd.
    p.line(86, 22, 82, 110, Pilgrim.staff, 3.6)
    p.stroke(p.path { s in s.m(86, 22); s.c(86, 14, 94, 14, 94, 20) }, Pilgrim.staff, 3.4)
    p.oval(90, 36, 7, 10, Pilgrim.gourd); p.line(87, 30, 89, 32, Pilgrim.staff, 1)
    // Cloak behind.
    p.fill(p.path { s in s.m(40, 54); s.c(30, 66, 28, 88, 32, 100); s.l(44, 98); s.l(48, 58); s.z() }, Pilgrim.cloak)
    p.fill(p.path { s in s.m(66, 54); s.c(74, 64, 78, 84, 76, 96); s.l(68, 92); s.l(62, 58); s.z() }, Pilgrim.cloakShade)
    // Legs and sandals.
    p.rect(45, 92, 7, 14, Pilgrim.legs, 2); p.rect(57, 92, 7, 14, Pilgrim.legs, 2)
    p.oval(48, 107, 11, 4.4, Ink.woodDark); p.oval(61, 107, 11, 4.4, Ink.woodDark)
    // Tunic, shaded on the far side.
    p.fill(p.path { s in s.m(42, 56); s.c(46, 54, 62, 54, 66, 56); s.l(72, 96); s.c(62, 99, 46, 99, 36, 96); s.z() }, Pilgrim.tunic)
    p.fill(p.path { s in s.m(58, 55); s.c(62, 55, 64, 55, 66, 56); s.l(72, 96); s.c(68, 97, 64, 98, 60, 98); s.z() }, Pilgrim.tunicShade)
    p.stroke(p.path { s in s.m(44, 82); s.c(46, 88, 48, 92, 46, 97) }, Pilgrim.tunicShade, 1)
    // Belt and satchel on its strap.
    p.fill(p.path { s in s.m(39, 76); s.c(48, 78, 60, 78, 69, 76); s.l(69.6, 80); s.c(60, 82, 48, 82, 38.6, 80); s.z() }, Pilgrim.belt)
    p.line(44, 57, 68, 82, Pilgrim.bagShade, 2.4)
    p.rect(62, 80, 15, 13, Pilgrim.bag, 3)
    p.fill(p.path { s in s.m(62, 82); s.l(77, 82); s.l(77, 86); s.c(72, 89, 66, 89, 62, 86); s.z() }, Pilgrim.bagShade)
    p.circle(69.5, 87, 1.2, Pilgrim.belt)
    // Arms: one hangs, one holds the staff.
    p.fill(p.path { s in s.m(42, 57); s.c(36, 64, 34, 74, 35, 82); s.l(41, 82); s.c(41, 74, 43, 66, 47, 62); s.z() }, Pilgrim.tunic)
    p.circle(38, 84, 3.6, Ink.skin)
    p.fill(p.path { s in s.m(64, 57); s.c(72, 58, 78, 62, 82, 64); s.l(80, 70); s.c(74, 68, 68, 66, 63, 64); s.z() }, Pilgrim.tunicShade)
    p.circle(83, 66, 4, Ink.skin)
    // Neck and head.
    p.rect(50, 48, 9, 9, Ink.skinShade, 2)
    p.circle(54.5, 38, 15, Ink.skin)
    p.oval(40.5, 40, 4, 6, Ink.skinShade)
    // Dark curls under the hat.
    for (x, y): (CGFloat, CGFloat) in [(41, 33), (43, 29), (67, 31), (68.5, 35), (44, 37)] { p.circle(x, y, 3.6, Pilgrim.hair) }
    // Travelling hat with a band.
    p.fill(p.path { s in s.m(42, 26); s.c(42, 13, 67, 13, 67, 26); s.z() }, Pilgrim.hat)
    p.rect(42, 22, 25, 4, Pilgrim.tunic)
    p.oval(54.5, 26.5, 46, 9, Pilgrim.hat)
    p.fill(p.path { s in s.m(31.5, 26.5); s.c(40, 30, 69, 30, 77.5, 26.5); s.c(70, 31.5, 39, 31.5, 31.5, 26.5); s.z() }, Pilgrim.hatShade)
    // Face.
    p.oval(49.5, 39, 3, 4, Ink.line); p.oval(60, 39, 3, 4, Ink.line)
    p.circle(50.2, 38.2, 0.8, .white); p.circle(60.7, 38.2, 0.8, .white)
    if sad {
        p.stroke(p.path { s in s.m(46.5, 33.5); s.l(51.5, 35) }, Pilgrim.hair, 1.1)
        p.stroke(p.path { s in s.m(63, 33.5); s.l(58, 35) }, Pilgrim.hair, 1.1)
        p.stroke(p.path { s in s.m(51, 47.5); s.q(55, 44.5, 59, 47.5) }, Ink.line, 1.3)
    } else {
        p.stroke(p.path { s in s.m(47, 34.2); s.q(49.5, 33, 52, 34.2) }, Pilgrim.hair, 1)
        p.stroke(p.path { s in s.m(57.6, 34.2); s.q(60, 33, 62.6, 34.2) }, Pilgrim.hair, 1)
        p.fill(p.path { s in s.m(50.5, 45); s.q(55, 50.5, 59.5, 45); s.q(55, 47, 50.5, 45); s.z() }, c(0xFF8A3A2A))
    }
    p.circle(46.5, 44.5, 2.6, c(0x44E8735A)); p.circle(63, 44.5, 2.6, c(0x44E8735A))
    p.stroke(p.path { s in s.m(55, 40); s.q(54, 42.6, 55.6, 43.2) }, Ink.skinDark, 0.9)
}

// MARK: - The oil lamp

/**
 * The oil lamp of the wise virgins (Matthew 25): gold body, a flame that is full when `lit`, small when `dimmed`,
 * and absent when the lamp is out.
 */
struct OilLamp: View {
    @Environment(\.agape) private var theme
    var size: CGFloat = 22
    var lit = true
    var dimmed = false

    var body: some View {
        let body = theme.colors.accent, off = theme.colors.line
        Canvas { ctx, s in drawLamp(ctx, s, body: body, off: off, lit: lit, dimmed: dimmed) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private func drawLamp(_ ctx: GraphicsContext, _ size: CGSize, body: Color, off: Color, lit: Bool, dimmed: Bool) {
    let k = size.width / 24
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
    var p = Path()
    p.move(to: pt(3, 15))
    p.addCurve(to: pt(10, 12), control1: pt(3, 13), control2: pt(6, 12))
    p.addLine(to: pt(17, 12)); p.addLine(to: pt(21, 9)); p.addLine(to: pt(20, 14))
    p.addCurve(to: pt(12, 18), control1: pt(19, 17), control2: pt(16, 18))
    p.addLine(to: pt(8, 18))
    p.addCurve(to: pt(3, 15), control1: pt(5, 18), control2: pt(3, 17))
    p.closeSubpath()
    ctx.fill(p, with: .color(body))
    ctx.fill(Path(roundedRect: CGRect(x: 7 * k, y: 19 * k, width: 9 * k, height: 2 * k), cornerRadius: k), with: .color(body))
    let h: CGFloat = dimmed ? 0.55 : 1
    var flame = Path()
    flame.move(to: pt(8, 12))
    flame.addCurve(to: pt(9.5, 12 - 8 * h), control1: pt(7, 12 - 3 * h), control2: pt(9, 12 - 5 * h))
    flame.addCurve(to: pt(11, 12), control1: pt(11, 12 - 5.5 * h), control2: pt(12.5, 12 - 3.4 * h))
    flame.closeSubpath()
    ctx.fill(flame, with: .color(lit ? Ink.flame : off))
    if lit && !dimmed {
        ctx.fill(Path(ellipseIn: CGRect(x: (9.6 - 0.9) * k, y: (10 - 0.9) * k, width: 1.8 * k, height: 1.8 * k)), with: .color(Ink.flameCore))
    }
}
