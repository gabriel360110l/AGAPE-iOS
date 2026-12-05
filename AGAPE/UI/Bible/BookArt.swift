import SwiftUI

// The painted cards of the Bible tab: every book has its own warm little picture, like the plates of an illuminated
// Bible. A picture is a light (dawn, day, sunset, dusk, night, desert, the sea, the gold of heaven) and the book's own
// sign in front of it: Eden's tree of life for Genesis, the parted Red Sea for Exodus, the menorah for Leviticus, the
// lion for Mark, the heavenly Jerusalem for Revelation. The colours are fixed, as in a printed Bible; in dark mode the
// card dims a little. Everything is drawn in a unit box (x and y from 0 to 1), so it scales to any card. Decoration
// only: screen readers pass over it, the card's text says what it is.

/** The light a book's picture is painted in. */
enum BookLight: CaseIterable {
    case dawn, day, sunset, dusk, night, desert, sea, gold
}

/** The sign of one book. */
enum BookSign: CaseIterable {
    // The Law
    case treeOfLife, partedSea, menorah, cloudPillar, mountNebo
    // History
    case jericho, torchJar, wheat, hornOil, harpCrown, temple, chariot, harp, templeGlory, scrollLaw, wallTrowel
    case fishAngel, sword, scepter, hammerLamp
    // Wisdom and the Psalms
    case harpStars, incense, whirlwind, lampScroll, hourglassSun, lilies, sevenPillars, oliveScroll
    // The Prophets
    case seraphCoal, almondJar, ruinsMoon, willowRiver, wheels, lion, furnace, gardenLily, brokenIdol, vineRing, locusts
    case plumbLine, eagleRock, greatFish, bethlehem, ninevehFlood, watchtower, trumpet, foundation, lampstandOlives, wingedSun
    // The Gospels and the New Testament
    case nativityStar, winged, ox, eagle, tongues, shipLetter, letterSeal, censer, heavenlyCity
}

struct BookMotif: Equatable {
    let light: BookLight
    let sign: BookSign
}

enum BookArt {
    private static func m(_ light: BookLight, _ sign: BookSign) -> BookMotif { BookMotif(light: light, sign: sign) }

    /** Each book's picture; nil for a book id that is not in any canon. */
    static func motif(_ book: String) -> BookMotif? { motifs[book] }

    private static let motifs: [String: BookMotif] = [
        // The Law: Eden and the tree of life, the Red Sea, the menorah, the pillar of cloud over the tents, Mount Nebo.
        "GEN": m(.dawn, .treeOfLife), "EXO": m(.sea, .partedSea), "LEV": m(.gold, .menorah),
        "NUM": m(.desert, .cloudPillar), "DEU": m(.sunset, .mountNebo),
        // History: Jericho, Gideon's torches, Ruth's wheat at sunset, the anointing horn, David's harp and crown,
        // Solomon's Temple, Elijah's chariot, the harp of the Levites, the glory filling the Temple.
        "JOS": m(.desert, .jericho), "JDG": m(.night, .torchJar), "RUT": m(.sunset, .wheat),
        "1SA": m(.dawn, .hornOil), "2SA": m(.day, .harpCrown), "1KI": m(.day, .temple), "2KI": m(.dusk, .chariot),
        "1CH": m(.dawn, .harp), "2CH": m(.gold, .templeGlory),
        "1ES": m(.day, .scrollLaw), "EZR": m(.dawn, .scrollLaw), "NEH": m(.day, .wallTrowel),
        "TOB": m(.sea, .fishAngel), "JDT": m(.night, .sword), "EST": m(.gold, .scepter), "ESG": m(.gold, .scepter),
        "1MA": m(.dusk, .hammerLamp), "2MA": m(.night, .hammerLamp), "3MA": m(.desert, .hammerLamp), "4MA": m(.dusk, .hammerLamp),
        // Wisdom: the harp under the stars, Manasseh's prayer rising like incense, the whirlwind of Job, the lamp and
        // the scroll, the sun and the hourglass of Ecclesiastes, the lilies of the Song, Wisdom's seven pillars.
        "PSA": m(.night, .harpStars), "PS2": m(.night, .harpStars), "MAN": m(.dusk, .incense),
        "JOB": m(.dusk, .whirlwind), "PRO": m(.dusk, .lampScroll), "ECC": m(.sunset, .hourglassSun),
        "SNG": m(.dawn, .lilies), "WIS": m(.gold, .sevenPillars), "SIR": m(.day, .oliveScroll),
        // The Prophets, each with their sign.
        "ISA": m(.gold, .seraphCoal), "JER": m(.dawn, .almondJar), "LAM": m(.night, .ruinsMoon),
        "BAR": m(.dusk, .willowRiver), "EZK": m(.dusk, .wheels), "DAN": m(.night, .lion),
        "S3Y": m(.night, .furnace), "SUS": m(.day, .gardenLily), "BEL": m(.desert, .brokenIdol),
        "HOS": m(.day, .vineRing), "JOL": m(.desert, .locusts), "AMO": m(.day, .plumbLine),
        "OBA": m(.sunset, .eagleRock), "JON": m(.sea, .greatFish), "MIC": m(.night, .bethlehem),
        "NAM": m(.dusk, .ninevehFlood), "HAB": m(.dawn, .watchtower), "ZEP": m(.dawn, .trumpet),
        "HAG": m(.day, .foundation), "ZEC": m(.gold, .lampstandOlives), "MAL": m(.dawn, .wingedSun),
        // The Gospels: the Nativity star for Matthew, then the lion, the ox and the eagle of the evangelists.
        "MAT": m(.night, .nativityStar), "MRK": m(.desert, .lion), "LUK": m(.sunset, .ox), "JHN": m(.gold, .eagle),
        // Acts: tongues of fire. The letters: a ship and the letter, sealed. Hebrews: the censer. Revelation: the city.
        "ACT": m(.gold, .tongues),
        "ROM": m(.sea, .shipLetter), "1CO": m(.sea, .shipLetter), "2CO": m(.sunset, .shipLetter),
        "GAL": m(.day, .letterSeal), "EPH": m(.sea, .shipLetter), "PHP": m(.dusk, .letterSeal),
        "COL": m(.day, .letterSeal), "1TH": m(.dawn, .shipLetter), "2TH": m(.dawn, .letterSeal),
        "1TI": m(.day, .letterSeal), "2TI": m(.dusk, .letterSeal), "TIT": m(.sea, .shipLetter), "PHM": m(.sunset, .letterSeal),
        "HEB": m(.gold, .censer), "JAS": m(.day, .letterSeal), "1PE": m(.sea, .shipLetter), "2PE": m(.dusk, .letterSeal),
        "1JN": m(.dawn, .letterSeal), "2JN": m(.dawn, .letterSeal), "3JN": m(.sunset, .letterSeal),
        "JUD": m(.dusk, .letterSeal), "REV": m(.gold, .heavenlyCity),
    ]

    /** Paints the picture of `book` over the whole canvas. */
    static func draw(_ ctx: GraphicsContext, _ size: CGSize, book: String) {
        let motif = motif(book) ?? BookMotif(light: .day, sign: .letterSeal)
        let p = BookPainter(ctx: ctx, w: size.width, h: size.height)
        p.backdrop(motif.light, seed: seed(book))
        p.sign(motif.sign, motif.light)
        p.finish(seed: seed(book))
    }

    static func seed(_ book: String) -> UInt64 {
        book.unicodeScalars.reduce(UInt64(1469598103934665603)) { ($0 ^ UInt64($1.value)) &* 1099511628211 }
    }
}

/** A book's painted card, as a view; the caller sets its size. */
struct BookArtView: View {
    let book: String

    var body: some View {
        Canvas(rendersAsynchronously: true) { ctx, size in BookArt.draw(ctx, size, book: book) }
            .accessibilityHidden(true)
    }
}

// MARK: - Colours

private enum BookInk {
    static func c(_ argb: UInt32) -> Color { Color(argb: argb) }
    static let gold = c(0xFFE9B949)
    static let goldLight = c(0xFFFBE39B)
    static let goldDeep = c(0xFFA77A1E)
    static let flame = c(0xFFFFB347)
    static let flameCore = c(0xFFFFF1B8)
    static let wood = c(0xFF8B5A2B)
    static let woodDark = c(0xFF5E3A1A)
    static let stone = c(0xFFE3D3B0)
    static let stoneShade = c(0xFFB89E74)
    static let parchment = c(0xFFF6E9C8)
    static let parchmentShade = c(0xFFDCC79A)
    static let leaf = c(0xFF4E8F43)
    static let leafLight = c(0xFF7DB55E)
    static let olive = c(0xFF7D8F4C)
    static let white = c(0xFFFFFDF7)
    static let ink = c(0xFF3B2618)
    static let red = c(0xFFC0392B)
    static let water = c(0xFF2F7DBF)
    static let waterLight = c(0xFF7FC0E8)
    static let silhouette = c(0xFF2B1D14)
}

/** The colours of a light: sky from top to horizon, the far land, the near ground and the glow of the sun or moon. */
private struct LightColors {
    let skyTop, skyLow, far, ground, groundDeep, glow: Color
}

private func colors(_ light: BookLight) -> LightColors {
    let c = BookInk.c
    switch light {
    case .dawn: return LightColors(skyTop: c(0xFF8FB3DE), skyLow: c(0xFFFFD9A8), far: c(0xFFB59BB0), ground: c(0xFF9DBF7C), groundDeep: c(0xFF5F8A4A), glow: c(0xFFFFE2A0))
    case .day: return LightColors(skyTop: c(0xFF7FB8E6), skyLow: c(0xFFFFF1CF), far: c(0xFF9CC28C), ground: c(0xFFB7D58A), groundDeep: c(0xFF73A456), glow: c(0xFFFFF0B0))
    case .sunset: return LightColors(skyTop: c(0xFF6A4C8C), skyLow: c(0xFFFFA96A), far: c(0xFFB8705A), ground: c(0xFFC89A58), groundDeep: c(0xFF8A5A2E), glow: c(0xFFFFC777))
    case .dusk: return LightColors(skyTop: c(0xFF3C3F73), skyLow: c(0xFFE58E6A), far: c(0xFF7D5A6E), ground: c(0xFF8C7056), groundDeep: c(0xFF4E3B2E), glow: c(0xFFFFB27A))
    case .night: return LightColors(skyTop: c(0xFF141B3D), skyLow: c(0xFF3D4A7E), far: c(0xFF2C3358), ground: c(0xFF3A3A4E), groundDeep: c(0xFF1F2030), glow: c(0xFFF5EBC8))
    case .desert: return LightColors(skyTop: c(0xFFF2C487), skyLow: c(0xFFFFEFCB), far: c(0xFFD9A867), ground: c(0xFFEFC67A), groundDeep: c(0xFFC28A44), glow: c(0xFFFFF0B8))
    case .sea: return LightColors(skyTop: c(0xFF7CB6E2), skyLow: c(0xFFF3F1DE), far: c(0xFF7FA5C2), ground: c(0xFF3C8CC6), groundDeep: c(0xFF1F5E96), glow: c(0xFFFFF3C2))
    case .gold: return LightColors(skyTop: c(0xFF7A4E1E), skyLow: c(0xFFF4C86A), far: c(0xFFB98A3E), ground: c(0xFF9C6B2C), groundDeep: c(0xFF5E3C17), glow: c(0xFFFFE9A8))
    }
}

// MARK: - The painter

private struct BookPainter {
    let ctx: GraphicsContext
    let w: CGFloat
    let h: CGFloat

    // Unit coordinates: x and y from 0 to 1 across the card; sizes `r` in fractions of the card's height.
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }

    func path(_ build: (inout Path) -> Void) -> Path {
        var p = Path()
        build(&p)
        return p
    }

    func move(_ p: inout Path, _ x: CGFloat, _ y: CGFloat) { p.move(to: pt(x, y)) }
    func line(_ p: inout Path, _ x: CGFloat, _ y: CGFloat) { p.addLine(to: pt(x, y)) }
    func quad(_ p: inout Path, _ cx: CGFloat, _ cy: CGFloat, _ x: CGFloat, _ y: CGFloat) { p.addQuadCurve(to: pt(x, y), control: pt(cx, cy)) }
    func curve(_ p: inout Path, _ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        p.addCurve(to: pt(x, y), control1: pt(c1x, c1y), control2: pt(c2x, c2y))
    }

    func fill(_ p: Path, _ color: Color) { ctx.fill(p, with: .color(color)) }
    func fill(_ p: Path, top: Color, bottom: Color, from y0: CGFloat, to y1: CGFloat) {
        ctx.fill(p, with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: pt(0, y0), endPoint: pt(0, y1)))
    }
    func stroke(_ p: Path, _ color: Color, _ width: CGFloat) {
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width * h, lineCap: .round, lineJoin: .round))
    }

    func poly(_ points: [(CGFloat, CGFloat)], _ color: Color) {
        guard let first = points.first else { return }
        var p = Path()
        p.move(to: pt(first.0, first.1))
        for q in points.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
        p.closeSubpath()
        fill(p, color)
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ rw: CGFloat, _ rh: CGFloat, _ color: Color, corner: CGFloat = 0) {
        let box = CGRect(x: x * w, y: y * h, width: rw * w, height: rh * h)
        fill(corner > 0 ? Path(roundedRect: box, cornerRadius: corner * h) : Path(box), color)
    }

    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        let c = pt(x, y), rr = r * h
        fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), color)
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        let c = pt(x, y)
        fill(Path(ellipseIn: CGRect(x: c.x - rx * h, y: c.y - ry * h, width: rx * h * 2, height: ry * h * 2)), color)
    }

    func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        let c = pt(x, y), rr = r * h
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)),
                 with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: c, startRadius: 0, endRadius: rr))
    }

    func segment(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ color: Color, _ width: CGFloat) {
        var p = Path()
        p.move(to: pt(x1, y1))
        p.addLine(to: pt(x2, y2))
        stroke(p, color, width)
    }

    /** A small flame standing on (x, y), `s` tall. */
    func flame(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        glow(x, y - s * 0.5, s * 1.6, BookInk.flame.opacity(0.45))
        let outer = path { p in
            move(&p, x - s * 0.22 * h / w, y)
            quad(&p, x - s * 0.3 * h / w, y - s * 0.55, x, y - s)
            quad(&p, x + s * 0.3 * h / w, y - s * 0.55, x + s * 0.22 * h / w, y)
            p.closeSubpath()
        }
        fill(outer, BookInk.flame)
        oval(x, y - s * 0.28, s * 0.09, s * 0.18, BookInk.flameCore)
    }

    /** Rolling hills from left to right at `base` (fraction of the height), swelling by `amp`. */
    func hills(_ base: CGFloat, _ amp: CGFloat, _ phase: CGFloat, top: Color, bottom: Color) {
        let p = path { p in
            move(&p, 0, base)
            let steps = 5
            for i in 1...steps {
                let x0 = CGFloat(i - 1) / CGFloat(steps), x1 = CGFloat(i) / CGFloat(steps)
                let y1 = base - amp * sin(CGFloat(i) * 1.7 + phase)
                let cy = base - amp * 1.1 * sin((CGFloat(i) - 0.5) * 1.7 + phase)
                curve(&p, x0 + (x1 - x0) * 0.5, cy, x1 - (x1 - x0) * 0.3, y1, x1, y1)
            }
            line(&p, 1, 1); line(&p, 0, 1); p.closeSubpath()
        }
        fill(p, top: top, bottom: bottom, from: base - amp, to: 1)
    }

    func water(_ top: CGFloat, _ color: Color, seed: UInt64) {
        let p = path { p in
            move(&p, 0, top)
            curve(&p, 0.3, top - 0.03, 0.6, top + 0.03, 1, top - 0.01)
            line(&p, 1, 1); line(&p, 0, 1); p.closeSubpath()
        }
        fill(p, top: color.blend(.white, 0.25), bottom: color, from: top, to: 1)
        var r = SeededRandom(seed: seed)
        for _ in 0..<7 {
            let x = CGFloat.random(in: 0.05...0.95, using: &r)
            let y = top + CGFloat.random(in: 0.03...(1 - top) * 0.9, using: &r)
            segment(x - 0.04, y, x + 0.04, y, Color.white.opacity(0.35), 0.008)
        }
    }

    // MARK: Light

    func backdrop(_ light: BookLight, seed: UInt64) {
        let k = colors(light)
        fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), top: k.skyTop, bottom: k.skyLow, from: 0, to: 0.75)
        var r = SeededRandom(seed: seed)
        switch light {
        case .night, .dusk:
            let n = light == .night ? 34 : 14
            for _ in 0..<n {
                let x = CGFloat.random(in: 0...1, using: &r), y = CGFloat.random(in: 0...0.5, using: &r)
                let big = CGFloat.random(in: 0...1, using: &r) < 0.15
                circle(x, y, big ? 0.009 : 0.004, BookInk.c(0xFFFFF4C2).opacity(Double.random(in: 0.4...1, using: &r)))
            }
            if light == .night {
                glow(0.8, 0.2, 0.2, k.glow.opacity(0.35))
                circle(0.8, 0.2, 0.06, k.glow)
                circle(0.82, 0.19, 0.052, k.skyTop.blend(k.skyLow, 0.3))
            } else {
                glow(0.2, 0.62, 0.45, k.glow.opacity(0.55))
            }
        case .gold:
            glow(0.5, 0.35, 0.75, k.glow.opacity(0.7))
            for i in 0..<12 {
                let a = CGFloat(i) / 12 * 2 * .pi
                segment(0.5, 0.35, 0.5 + cos(a) * 0.9, 0.35 + sin(a) * 0.9 * w / h, k.glow.opacity(0.12), 0.05)
            }
        default:
            let sx: CGFloat = seed % 2 == 0 ? 0.8 : 0.2
            let sy: CGFloat = light == .sunset ? 0.55 : light == .dawn ? 0.5 : 0.22
            glow(sx, sy, 0.4, k.glow.opacity(0.75))
            circle(sx, sy, light == .sunset ? 0.11 : 0.075, k.glow)
            for i in 0..<2 {
                let cx = CGFloat.random(in: 0.1...0.9, using: &r), cy = CGFloat.random(in: 0.08...0.3, using: &r)
                let s = CGFloat(i == 0 ? 0.07 : 0.05)
                let tint = Color.white.opacity(light == .sunset ? 0.35 : 0.7)
                oval(cx, cy, s * 1.6, s * 0.5, tint); oval(cx - s * 0.4, cy - s * 0.25, s * 0.8, s * 0.5, tint)
            }
        }
        switch light {
        case .sea:
            hills(0.56, 0.05, CGFloat(seed % 7), top: k.far, bottom: k.far.blend(k.groundDeep, 0.3))
            water(0.62, k.ground, seed: seed)
        default:
            hills(0.6, 0.07, CGFloat(seed % 5), top: k.far, bottom: k.far.blend(k.groundDeep, 0.4))
            hills(0.78, 0.04, CGFloat(seed % 3) + 1.3, top: k.ground, bottom: k.groundDeep)
        }
    }

    /** A painterly finish: soft dabs of light and shade, and a warm vignette. */
    func finish(seed: UInt64) {
        var r = SeededRandom(seed: seed &+ 99)
        for _ in 0..<18 {
            let x = CGFloat.random(in: 0...1, using: &r), y = CGFloat.random(in: 0...1, using: &r)
            let s = CGFloat.random(in: 0.04...0.12, using: &r)
            let light = Bool.random(using: &r)
            oval(x, y, s * 1.6, s * 0.6, (light ? Color.white : Color.black).opacity(light ? 0.05 : 0.045))
        }
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(
            Gradient(colors: [BookInk.c(0x18FFD27A), .clear]), startPoint: pt(0, 0), endPoint: pt(0, 0.5)))
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .radialGradient(
            Gradient(colors: [.clear, BookInk.c(0x33000000)]), center: pt(0.5, 0.42), startRadius: h * 0.35, endRadius: w * 0.8))
    }

    // MARK: Signs

    func sign(_ sign: BookSign, _ light: BookLight) {
        let k = colors(light)
        switch sign {
        case .treeOfLife: treeOfLife()
        case .partedSea: partedSea()
        case .menorah: menorah(0.5, 0.78, 0.5)
        case .cloudPillar: cloudPillar()
        case .mountNebo: mountNebo(k)
        case .jericho: jericho()
        case .torchJar: torchJar()
        case .wheat: wheat()
        case .hornOil: hornOil()
        case .harpCrown: harp(0.4, 0.86, 0.6); crown(0.72, 0.5, 0.16)
        case .temple: temple(0.5, 0.74, 0.5, glory: false)
        case .chariot: chariot()
        case .harp: harp(0.5, 0.88, 0.66)
        case .templeGlory: temple(0.5, 0.74, 0.48, glory: true)
        case .scrollLaw: temple(0.72, 0.62, 0.3, glory: false); scroll(0.42, 0.78, 0.2)
        case .wallTrowel: wallTrowel()
        case .fishAngel: fishAngel()
        case .sword: tent(0.3, 0.8, 0.28, k); sword(0.66, 0.84, 0.6)
        case .scepter: crown(0.38, 0.5, 0.2); scepter()
        case .hammerLamp: hammer(); lamp(0.66, 0.86, 0.12)
        case .harpStars: harp(0.5, 0.9, 0.66)
        case .incense: incense()
        case .whirlwind: whirlwind()
        case .lampScroll: scroll(0.42, 0.82, 0.18); lamp(0.72, 0.84, 0.1)
        case .hourglassSun: hourglass()
        case .lilies: lilies(0.5, 0.95)
        case .sevenPillars: sevenPillars()
        case .oliveScroll: oliveBranch(0.5, 0.36); scroll(0.5, 0.8, 0.2)
        case .seraphCoal: seraphCoal()
        case .almondJar: almondJar()
        case .ruinsMoon: ruins()
        case .willowRiver: willowRiver()
        case .wheels: wheels()
        case .lion: lion(0.5, 0.84, 0.36)
        case .furnace: furnace()
        case .gardenLily: lilies(0.3, 0.95); pool()
        case .brokenIdol: brokenIdol()
        case .vineRing: vine()
        case .locusts: locusts()
        case .plumbLine: plumbLine()
        case .eagleRock: rocks(); eagle(0.5, 0.36, 0.3)
        case .greatFish: greatFish()
        case .bethlehem: bethlehem(); star(0.5, 0.2, 0.1)
        case .ninevehFlood: nineveh()
        case .watchtower: watchtower()
        case .trumpet: trumpet()
        case .foundation: foundation()
        case .lampstandOlives: olive(0.2, 0.86, 0.5); olive(0.8, 0.86, 0.5); menorah(0.5, 0.82, 0.38)
        case .wingedSun: wingedSun()
        case .nativityStar: bethlehem(); star(0.5, 0.2, 0.13); manger()
        case .winged: angel(0.5, 0.6, 0.5)
        case .ox: ox()
        case .eagle: eagle(0.5, 0.5, 0.5)
        case .tongues: tongues()
        case .shipLetter: ship(0.68, 0.7, 0.42); letter(0.3, 0.84, 0.18)
        case .letterSeal: columns(0.75, 0.76, 0.34); letter(0.38, 0.8, 0.24)
        case .censer: veil(); censer()
        case .heavenlyCity: heavenlyCity()
        }
    }

    // The Law

    private func treeOfLife() {
        // The river that went out of Eden (Genesis 2:10), then the tree of life in the midst of the garden.
        let river = path { p in
            move(&p, 0.42, 0.78); curve(&p, 0.52, 0.84, 0.34, 0.92, 0.46, 1)
            line(&p, 0.62, 1); curve(&p, 0.5, 0.92, 0.62, 0.84, 0.5, 0.78); p.closeSubpath()
        }
        fill(river, top: BookInk.waterLight, bottom: BookInk.water, from: 0.78, to: 1)
        glow(0.5, 0.42, 0.45, BookInk.goldLight.opacity(0.55))
        let trunk = path { p in
            move(&p, 0.47, 0.82); curve(&p, 0.48, 0.66, 0.44, 0.56, 0.4, 0.48); line(&p, 0.49, 0.53); line(&p, 0.5, 0.44)
            line(&p, 0.52, 0.53); line(&p, 0.61, 0.47); curve(&p, 0.56, 0.56, 0.53, 0.66, 0.54, 0.82); p.closeSubpath()
        }
        fill(trunk, BookInk.wood)
        for (x, y, r) in [(0.36, 0.42, 0.17), (0.64, 0.42, 0.17), (0.5, 0.28, 0.2), (0.43, 0.32, 0.13), (0.58, 0.32, 0.13)] as [(CGFloat, CGFloat, CGFloat)] {
            circle(x, y, r, BookInk.leaf)
        }
        for (x, y, r) in [(0.47, 0.24, 0.12), (0.34, 0.38, 0.08), (0.62, 0.36, 0.08)] as [(CGFloat, CGFloat, CGFloat)] {
            circle(x, y, r, BookInk.leafLight)
        }
        for (x, y) in [(0.36, 0.46), (0.45, 0.36), (0.57, 0.27), (0.66, 0.44), (0.52, 0.45), (0.41, 0.24), (0.6, 0.38)] as [(CGFloat, CGFloat)] {
            circle(x, y, 0.025, BookInk.c(0xFFE3463A)); circle(x - 0.006, y - 0.01, 0.008, Color.white.opacity(0.6))
        }
        for (x, c) in [(0.16, 0xFFF28DB2), (0.26, 0xFFFFFFFF), (0.8, 0xFFF6C744), (0.88, 0xFFF28DB2)] as [(CGFloat, UInt32)] {
            circle(x, 0.9, 0.022, BookInk.c(c)); circle(x, 0.9, 0.009, BookInk.gold)
        }
    }

    private func partedSea() {
        // The way through the sea on dry ground, the waters a wall on the right hand and on the left (Exodus 14:22).
        fill(path { p in move(&p, 0.36, 0.62); line(&p, 0.64, 0.62); line(&p, 0.86, 1); line(&p, 0.14, 1); p.closeSubpath() },
             top: BookInk.c(0xFFEED39A), bottom: BookInk.c(0xFFC9A066), from: 0.62, to: 1)
        for side: CGFloat in [-1, 1] {
            let wall = path { p in
                move(&p, 0.5 + side * 0.14, 0.62)
                curve(&p, 0.5 + side * 0.12, 0.4, 0.5 + side * 0.22, 0.3, 0.5 + side * 0.3, 0.3)
                line(&p, 0.5 + side * 0.5, 0.36); line(&p, 0.5 + side * 0.5, 1); line(&p, 0.5 + side * 0.36, 1); p.closeSubpath()
            }
            fill(wall, top: BookInk.waterLight, bottom: BookInk.c(0xFF1E5A92), from: 0.3, to: 1)
            for i in 0..<4 {
                let y = 0.42 + CGFloat(i) * 0.13
                segment(0.5 + side * 0.17, y, 0.5 + side * 0.42, y - 0.03, Color.white.opacity(0.35), 0.01)
            }
            // White spray along the crest of the wall.
            for i in 0..<5 { circle(0.5 + side * (0.22 + CGFloat(i) * 0.06), 0.31 + CGFloat(i % 2) * 0.012, 0.02, Color.white.opacity(0.75)) }
        }
        // The pillar of fire going before them.
        fill(path { p in move(&p, 0.47, 0.62); line(&p, 0.53, 0.62); line(&p, 0.52, 0.18); line(&p, 0.48, 0.18); p.closeSubpath() },
             top: BookInk.flame.opacity(0.1), bottom: BookInk.flame.opacity(0.85), from: 0.18, to: 0.62)
        glow(0.5, 0.5, 0.22, BookInk.flame.opacity(0.4))
        flame(0.5, 0.64, 0.12)
    }

    private func menorah(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        // The lampstand of pure gold with its seven lamps (Exodus 25:31–37).
        let gold = BookInk.gold
        glow(x, base - s * 0.75, s * 0.9, BookInk.goldLight.opacity(0.5))
        rect(x - s * 0.16 * h / w, base - s * 0.06, s * 0.32 * h / w, s * 0.06, BookInk.goldDeep, corner: 0.01)
        segment(x, base - s * 0.04, x, base - s * 0.72, gold, s * 0.05)
        for i in 1...3 {
            let r = CGFloat(i) * s * 0.18
            let arm = path { p in
                move(&p, x - r * h / w, base - s * 0.72)
                quad(&p, x - r * h / w, base - s * 0.72 + r * 1.4, x, base - s * 0.72 + r * 1.2)
                quad(&p, x + r * h / w, base - s * 0.72 + r * 1.4, x + r * h / w, base - s * 0.72)
            }
            stroke(arm, gold, s * 0.045)
        }
        for i in -3...3 {
            let lx = x + CGFloat(i) * s * 0.18 * h / w
            oval(lx, base - s * 0.74, s * 0.05, s * 0.025, BookInk.goldDeep)
            flame(lx, base - s * 0.76, s * 0.14)
        }
    }

    private func tent(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat, _ k: LightColors) {
        let a = s * 0.6 * h / w
        poly([(x - a, base), (x, base - s), (x + a, base)], BookInk.c(0xFFE2C79A))
        poly([(x, base - s), (x + a, base), (x + a * 0.25, base)], BookInk.c(0xFFB98F5A))
        poly([(x - a * 0.18, base), (x, base - s * 0.45), (x + a * 0.18, base)], BookInk.c(0xFF5E3A1A))
        segment(x - a * 0.7, base - s * 0.3, x - a * 0.4, base - s * 0.05, BookInk.c(0xFFA0784C), 0.006)
    }

    private func cloudPillar() {
        let k = colors(.desert)
        // The cloud over the tabernacle by day, the camp around it (Numbers 9:15–23).
        fill(path { p in move(&p, 0.44, 0.7); line(&p, 0.56, 0.7); line(&p, 0.58, 0.12); line(&p, 0.42, 0.12); p.closeSubpath() },
             top: Color.white.opacity(0.9), bottom: Color.white.opacity(0.25), from: 0.12, to: 0.7)
        for i in 0..<7 {
            let y = 0.14 + CGFloat(i) * 0.08
            circle(0.5 + (i % 2 == 0 ? -0.025 : 0.025), y, 0.075 - CGFloat(i) * 0.004, Color.white.opacity(0.55))
        }
        for (x, s) in [(0.16, 0.2), (0.32, 0.24), (0.7, 0.24), (0.86, 0.19)] as [(CGFloat, CGFloat)] { tent(x, 0.88, s, k) }
        rect(0.43, 0.7, 0.14, 0.12, BookInk.c(0xFFF4E9D2))
        rect(0.43, 0.7, 0.14, 0.02, BookInk.c(0xFF7A3B6E))
    }

    private func mountNebo(_ k: LightColors) {
        // From the top of Pisgah the land of the promise lies spread out, green and gold (Deuteronomy 34:1).
        glow(0.72, 0.68, 0.35, BookInk.goldLight.opacity(0.5))
        hills(0.74, 0.03, 2, top: BookInk.c(0xFFB9C77A), bottom: BookInk.c(0xFF7E9A52))
        segment(0.62, 0.86, 0.98, 0.8, BookInk.waterLight.opacity(0.8), 0.012)
        let mountain = path { p in
            move(&p, 0, 1); line(&p, 0, 0.5); curve(&p, 0.08, 0.36, 0.16, 0.24, 0.26, 0.22)
            curve(&p, 0.34, 0.24, 0.46, 0.5, 0.6, 1); p.closeSubpath()
        }
        fill(mountain, top: BookInk.c(0xFF9C6B4E), bottom: BookInk.c(0xFF4E3424), from: 0.22, to: 1)
        fill(path { p in move(&p, 0.2, 0.25); line(&p, 0.26, 0.22); line(&p, 0.32, 0.25); line(&p, 0.27, 0.3); p.closeSubpath() },
             BookInk.c(0xFFC79A7A))
        // Moses' staff planted on the summit.
        segment(0.27, 0.22, 0.26, 0.08, BookInk.woodDark, 0.012)
        segment(0.26, 0.08, 0.29, 0.06, BookInk.woodDark, 0.012)
    }

    // History

    private func walls(_ y: CGFloat, _ height: CGFloat, from x0: CGFloat, to x1: CGFloat, tumble: Bool) {
        rect(x0, y - height, x1 - x0, height, BookInk.stone)
        rect(x0, y - height, x1 - x0, height * 0.18, BookInk.stoneShade)
        var x = x0
        while x < x1 - 0.02 {
            rect(x, y - height - 0.035, 0.03, 0.035, BookInk.stone)
            x += 0.055
        }
        for r in 0..<3 {
            let yy = y - height * (0.3 + CGFloat(r) * 0.22)
            segment(x0, yy, x1, yy, BookInk.stoneShade.opacity(0.6), 0.004)
        }
        if tumble {
            // And the wall fell down flat (Joshua 6:20).
            for (bx, by) in [(0.46, 0.84), (0.52, 0.86), (0.49, 0.8), (0.56, 0.83), (0.43, 0.87)] as [(CGFloat, CGFloat)] {
                rect(bx, by, 0.045, 0.04, BookInk.stoneShade, corner: 0.005)
            }
        }
    }

    private func jericho() {
        walls(0.82, 0.26, from: 0.1, to: 0.42, tumble: false)
        walls(0.82, 0.26, from: 0.58, to: 0.9, tumble: true)
        rect(0.24, 0.4, 0.1, 0.16, BookInk.stone); rect(0.66, 0.4, 0.1, 0.16, BookInk.stone)
        // Seven priests' trumpets of rams' horns.
        for (x, flip) in [(0.32, false), (0.7, true)] as [(CGFloat, Bool)] {
            let d: CGFloat = flip ? -1 : 1
            let horn = path { p in
                move(&p, x, 0.94); curve(&p, x + d * 0.04, 0.86, x + d * 0.1, 0.84, x + d * 0.16, 0.8)
                line(&p, x + d * 0.17, 0.85); curve(&p, x + d * 0.1, 0.88, x + d * 0.05, 0.9, x + d * 0.012, 0.96); p.closeSubpath()
            }
            fill(horn, top: BookInk.c(0xFFF1DDB2), bottom: BookInk.c(0xFFB98F5A), from: 0.8, to: 0.96)
        }
    }

    private func torchJar() {
        // Gideon's three hundred with torches in their jars, and the trumpets (Judges 7:20).
        for (x, s) in [(0.22, 0.9), (0.5, 1.1), (0.78, 0.9)] as [(CGFloat, CGFloat)] {
            let base: CGFloat = 0.92
            let jar = path { p in
                move(&p, x - 0.05 * s, base); curve(&p, x - 0.09 * s, base - 0.12 * s, x - 0.05 * s, base - 0.2 * s, x - 0.03 * s, base - 0.22 * s)
                line(&p, x + 0.03 * s, base - 0.22 * s); curve(&p, x + 0.05 * s, base - 0.2 * s, x + 0.09 * s, base - 0.12 * s, x + 0.05 * s, base)
                p.closeSubpath()
            }
            fill(jar, top: BookInk.c(0xFFC77D4E), bottom: BookInk.c(0xFF8A4E2A), from: base - 0.22 * s, to: base)
            flame(x, base - 0.21 * s, 0.22 * s)
        }
    }

    private func wheat() {
        // The fields of Boaz at harvest, the sheaves standing in the last light (Ruth 2).
        for (x, s) in [(0.2, 0.32), (0.38, 0.4), (0.62, 0.42), (0.8, 0.34)] as [(CGFloat, CGFloat)] { sheaf(x, 0.95, s) }
        for i in 0..<14 {
            let x = 0.03 + CGFloat(i) * 0.072
            segment(x, 1, x + 0.01, 0.84, BookInk.c(0xFFD9A84A), 0.006)
            oval(x + 0.012, 0.83, 0.008, 0.024, BookInk.c(0xFFE8BE5C))
        }
    }

    private func sheaf(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        for i in 0..<9 {
            let a = CGFloat(i - 4) * 0.12
            let tx = x + sin(a) * s * h / w, ty = y - cos(a) * s
            segment(x, y, tx, ty, BookInk.c(0xFFD9A84A), s * 0.04)
            oval(tx, ty - s * 0.06, s * 0.035, s * 0.09, BookInk.c(0xFFEFC968))
        }
        rect(x - s * 0.14 * h / w, y - s * 0.42, s * 0.28 * h / w, s * 0.06, BookInk.c(0xFFB98B3A))
    }

    private func hornOil() {
        // Samuel's horn of oil for the anointing of David (1 Samuel 16:13), and the oil running down.
        glow(0.5, 0.4, 0.35, BookInk.goldLight.opacity(0.55))
        let horn = path { p in
            move(&p, 0.28, 0.3); curve(&p, 0.36, 0.22, 0.5, 0.22, 0.6, 0.36)
            line(&p, 0.66, 0.44); line(&p, 0.6, 0.48); line(&p, 0.54, 0.42); curve(&p, 0.46, 0.32, 0.36, 0.32, 0.3, 0.36); p.closeSubpath()
        }
        fill(horn, top: BookInk.c(0xFFF3E2BC), bottom: BookInk.c(0xFFB98F5A), from: 0.22, to: 0.48)
        stroke(path { p in move(&p, 0.3, 0.31); curve(&p, 0.36, 0.26, 0.48, 0.26, 0.56, 0.36) }, BookInk.goldDeep, 0.008)
        for i in 0..<4 { oval(0.64, 0.52 + CGFloat(i) * 0.07, 0.014, 0.022, BookInk.gold.opacity(0.9 - Double(i) * 0.15)) }
        crown(0.64, 0.86, 0.12)
    }

    private func crown(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let a = s * h / w
        glow(x, y - s * 0.3, s * 1.2, BookInk.goldLight.opacity(0.45))
        poly([(x - a, y), (x - a, y - s * 0.6), (x - a * 0.5, y - s * 0.3), (x, y - s * 0.8),
              (x + a * 0.5, y - s * 0.3), (x + a, y - s * 0.6), (x + a, y)], BookInk.gold)
        rect(x - a, y - s * 0.12, a * 2, s * 0.14, BookInk.goldDeep)
        for (dx, c) in [(-0.55, 0xFFC0392B), (0, 0xFF2F7DBF), (0.55, 0xFF2E8B57)] as [(CGFloat, UInt32)] {
            circle(x + dx * a, y - s * 0.05, s * 0.06, BookInk.c(c))
        }
        for dx: CGFloat in [-1, 0, 1] { circle(x + dx * a, y - (dx == 0 ? s * 0.8 : s * 0.6), s * 0.06, BookInk.goldLight) }
    }

    private func harp(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        // The kinnor, David's lyre: two arms of wood, a yoke and the strings.
        let a = h / w
        glow(x, base - s * 0.5, s * 0.6, BookInk.goldLight.opacity(0.45))
        oval(x, base - s * 0.02, s * 0.3 * a, s * 0.04, Color.black.opacity(0.2))
        rect(x - s * 0.26 * a, base - s * 0.2, s * 0.52 * a, s * 0.18, BookInk.wood, corner: s * 0.06)
        let left = path { p in move(&p, x - s * 0.2 * a, base - s * 0.06); curve(&p, x - s * 0.34 * a, base - s * 0.4, x - s * 0.18 * a, base - s * 0.6, x - s * 0.3 * a, base - s * 0.9) }
        let right = path { p in move(&p, x + s * 0.2 * a, base - s * 0.06); curve(&p, x + s * 0.34 * a, base - s * 0.4, x + s * 0.18 * a, base - s * 0.6, x + s * 0.3 * a, base - s * 0.86) }
        stroke(left, BookInk.woodDark, s * 0.07); stroke(right, BookInk.woodDark, s * 0.07)
        stroke(left, BookInk.wood, s * 0.045); stroke(right, BookInk.wood, s * 0.045)
        segment(x - s * 0.34 * a, base - s * 0.84, x + s * 0.34 * a, base - s * 0.79, BookInk.woodDark, s * 0.06)
        segment(x - s * 0.34 * a, base - s * 0.84, x + s * 0.34 * a, base - s * 0.79, BookInk.gold, s * 0.02)
        for i in 0..<7 {
            let sx = x - s * 0.15 * a + CGFloat(i) * s * 0.05 * a
            segment(sx, base - s * 0.81 + CGFloat(i) * s * 0.004, sx, base - s * 0.12, BookInk.c(0xFFFFF1C8), s * 0.008)
        }
        circle(x, base - s * 0.11, s * 0.03, BookInk.gold)
    }

    private func temple(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat, glory: Bool) {
        // Solomon's house of the Lord: the porch with its two pillars, Jachin and Boaz (1 Kings 7:21).
        let a = h / w
        if glory {
            // The cloud and the glory filling the house (2 Chronicles 5:14).
            glow(x, base - s * 0.6, s * 1.1, BookInk.goldLight.opacity(0.8))
            for i in 0..<9 {
                let ang = CGFloat.pi * (1.1 + CGFloat(i) * 0.1)
                segment(x, base - s * 0.7, x + cos(ang) * s * 1.4 * a, base - s * 0.7 + sin(ang) * s * 1.2, BookInk.goldLight.opacity(0.3), 0.025)
            }
        }
        rect(x - s * 0.8 * a, base - s * 0.08, s * 1.6 * a, s * 0.08, BookInk.stoneShade)
        rect(x - s * 0.7 * a, base - s * 0.62, s * 1.4 * a, s * 0.54, BookInk.stone)
        poly([(x - s * 0.78 * a, base - s * 0.62), (x, base - s * 0.92), (x + s * 0.78 * a, base - s * 0.62)], BookInk.c(0xFFEADDBE))
        rect(x - s * 0.78 * a, base - s * 0.66, s * 1.56 * a, s * 0.05, BookInk.gold)
        rect(x - s * 0.16 * a, base - s * 0.46, s * 0.32 * a, s * 0.38, BookInk.c(0xFF7A4E1E), corner: s * 0.04)
        glow(x, base - s * 0.28, s * 0.2, BookInk.flame.opacity(0.5))
        for d: CGFloat in [-1, 1] {
            let px = x + d * s * 0.42 * a
            rect(px - s * 0.06 * a, base - s * 0.6, s * 0.12 * a, s * 0.52, BookInk.c(0xFFD9B566))
            circle(px, base - s * 0.62, s * 0.08, BookInk.gold)
        }
        segment(x, base - s * 0.92, x, base - s * 1.02, BookInk.gold, s * 0.02)
    }

    private func chariot() {
        // A chariot of fire and horses of fire, and Elijah went up by a whirlwind into heaven (2 Kings 2:11).
        glow(0.55, 0.38, 0.4, BookInk.flame.opacity(0.55))
        for i in 0..<6 {
            let x = 0.3 + CGFloat(i) * 0.08
            flame(x, 0.6 - CGFloat(i % 2) * 0.03, 0.14 + CGFloat(i % 3) * 0.03)
        }
        let body = path { p in move(&p, 0.38, 0.46); line(&p, 0.62, 0.46); quad(&p, 0.64, 0.34, 0.56, 0.32); line(&p, 0.42, 0.4); p.closeSubpath() }
        fill(body, top: BookInk.c(0xFFFFC46B), bottom: BookInk.c(0xFFD46A2A), from: 0.32, to: 0.46)
        circle(0.47, 0.48, 0.07, BookInk.c(0xFFE07A30)); circle(0.47, 0.48, 0.045, BookInk.c(0xFFFFD27A))
        for i in 0..<6 {
            let a = CGFloat(i) / 6 * .pi
            segment(0.47 - cos(a) * 0.06 * h / w, 0.48 - sin(a) * 0.06, 0.47 + cos(a) * 0.06 * h / w, 0.48 + sin(a) * 0.06, BookInk.c(0xFFB8521C), 0.006)
        }
        // The horses, leaping ahead in flame.
        let horse = path { p in
            move(&p, 0.62, 0.42); curve(&p, 0.7, 0.36, 0.76, 0.36, 0.8, 0.3); line(&p, 0.84, 0.26); line(&p, 0.86, 0.3)
            line(&p, 0.82, 0.34); curve(&p, 0.8, 0.4, 0.74, 0.44, 0.7, 0.46); line(&p, 0.74, 0.54); line(&p, 0.7, 0.54)
            line(&p, 0.66, 0.47); line(&p, 0.62, 0.52); line(&p, 0.59, 0.5); p.closeSubpath()
        }
        fill(horse, top: BookInk.c(0xFFFFE0A0), bottom: BookInk.c(0xFFE58E3A), from: 0.26, to: 0.54)
    }

    private func scroll(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let a = h / w
        oval(x, y + s * 0.5, s * 1.6 * a * w / h, s * 0.08, Color.black.opacity(0.18))
        rect(x - s * 1.4 * a, y - s * 0.4, s * 2.8 * a, s * 0.8, BookInk.parchment)
        for d: CGFloat in [-1, 1] {
            rect(x + d * s * 1.45 * a - s * 0.16 * a, y - s * 0.5, s * 0.32 * a, s * 1.0, BookInk.parchmentShade, corner: s * 0.15)
            segment(x + d * s * 1.45 * a, y - s * 0.62, x + d * s * 1.45 * a, y + s * 0.62, BookInk.woodDark, s * 0.07)
        }
        for i in 0..<4 {
            let yy = y - s * 0.24 + CGFloat(i) * s * 0.15
            segment(x - s * 1.15 * a, yy, x - s * 0.1 * a, yy, BookInk.ink.opacity(0.35), s * 0.03)
            segment(x + s * 0.1 * a, yy, x + s * (1.15 - CGFloat(i % 2) * 0.3) * a, yy, BookInk.ink.opacity(0.35), s * 0.03)
        }
    }

    private func wallTrowel() {
        // The wall of Jerusalem built again, the builders with their trowels (Nehemiah 4:17).
        walls(0.86, 0.3, from: 0.05, to: 0.95, tumble: false)
        rect(0.46, 0.62, 0.1, 0.24, BookInk.c(0xFF6B4A2E), corner: 0.02)
        poly([(0.62, 0.48), (0.78, 0.46), (0.74, 0.56)], BookInk.c(0xFFB0B6BC))
        segment(0.62, 0.48, 0.56, 0.44, BookInk.wood, 0.02)
        for i in 0..<3 { rect(0.2 + CGFloat(i) * 0.06, 0.5 - CGFloat(i % 2) * 0.03, 0.05, 0.035, BookInk.stoneShade, corner: 0.005) }
    }

    private func fishAngel() {
        // Tobias and the great fish by the Tigris, with Raphael's wing over them (Tobit 6).
        let wing = path { p in
            move(&p, 0.2, 0.62); curve(&p, 0.18, 0.3, 0.34, 0.1, 0.52, 0.12)
            curve(&p, 0.42, 0.2, 0.4, 0.3, 0.46, 0.34); curve(&p, 0.36, 0.38, 0.34, 0.46, 0.38, 0.5); curve(&p, 0.3, 0.52, 0.26, 0.58, 0.2, 0.62); p.closeSubpath()
        }
        fill(wing, top: Color.white.opacity(0.95), bottom: BookInk.c(0xFFD7E2EE), from: 0.1, to: 0.62)
        for i in 0..<4 { stroke(path { p in move(&p, 0.24 + CGFloat(i) * 0.04, 0.56 - CGFloat(i) * 0.05); quad(&p, 0.3 + CGFloat(i) * 0.04, 0.32, 0.46, 0.16 + CGFloat(i) * 0.04) }, BookInk.c(0xFFB9C9D9), 0.005) }
        fish(0.6, 0.78, 0.22, BookInk.c(0xFFB9C9D6))
    }

    private func fish(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: Color) {
        let a = h / w
        let body = path { p in
            move(&p, x - s * 0.8 * a, y); curve(&p, x - s * 0.4 * a, y - s * 0.4, x + s * 0.5 * a, y - s * 0.36, x + s * 0.8 * a, y)
            curve(&p, x + s * 0.5 * a, y + s * 0.36, x - s * 0.4 * a, y + s * 0.4, x - s * 0.8 * a, y); p.closeSubpath()
        }
        fill(body, top: color.blend(.white, 0.3), bottom: color.blend(.black, 0.2), from: y - s * 0.4, to: y + s * 0.4)
        poly([(x - s * 0.7 * a, y), (x - s * 1.1 * a, y - s * 0.34), (x - s * 1.1 * a, y + s * 0.34)], color.blend(.black, 0.1))
        circle(x + s * 0.5 * a, y - s * 0.08, s * 0.06, BookInk.ink)
        for i in 0..<3 { stroke(path { p in move(&p, x - s * (0.2 - CGFloat(i) * 0.2) * a, y - s * 0.25); quad(&p, x - s * (0.1 - CGFloat(i) * 0.2) * a, y, x - s * (0.2 - CGFloat(i) * 0.2) * a, y + s * 0.25) }, Color.white.opacity(0.35), s * 0.03) }
    }

    private func sword(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        let a = h / w
        glow(x, base - s * 0.6, s * 0.45, BookInk.goldLight.opacity(0.4))
        poly([(x - s * 0.04 * a, base - s * 0.2), (x, base - s), (x + s * 0.04 * a, base - s * 0.2)], BookInk.c(0xFFD8DEE4))
        segment(x, base - s * 0.25, x, base - s * 0.9, Color.white.opacity(0.6), s * 0.01)
        rect(x - s * 0.16 * a, base - s * 0.22, s * 0.32 * a, s * 0.04, BookInk.gold, corner: s * 0.02)
        rect(x - s * 0.025 * a, base - s * 0.18, s * 0.05 * a, s * 0.14, BookInk.woodDark)
        circle(x, base - s * 0.03, s * 0.035, BookInk.gold)
    }

    private func scepter() {
        // The golden sceptre that Ahasuerus held out to Esther (Esther 5:2).
        segment(0.56, 0.9, 0.76, 0.3, BookInk.gold, 0.03)
        segment(0.56, 0.9, 0.76, 0.3, BookInk.goldLight, 0.01)
        glow(0.77, 0.27, 0.12, BookInk.goldLight.opacity(0.6))
        circle(0.77, 0.27, 0.045, BookInk.gold); circle(0.77, 0.27, 0.02, BookInk.c(0xFFC0392B))
        let curtain = path { p in move(&p, 0, 0); line(&p, 0.16, 0); curve(&p, 0.12, 0.3, 0.2, 0.6, 0.08, 1); line(&p, 0, 1); p.closeSubpath() }
        fill(curtain, top: BookInk.c(0xFF7A2E5E), bottom: BookInk.c(0xFF4A1838), from: 0, to: 1)
        let right = path { p in move(&p, 1, 0); line(&p, 0.86, 0); curve(&p, 0.9, 0.3, 0.82, 0.6, 0.94, 1); line(&p, 1, 1); p.closeSubpath() }
        fill(right, top: BookInk.c(0xFF7A2E5E), bottom: BookInk.c(0xFF4A1838), from: 0, to: 1)
    }

    private func hammer() {
        // Judas called the Maccabee, "the hammer", and the lamp of the rededicated Temple.
        poly([(0.22, 0.42), (0.44, 0.36), (0.47, 0.48), (0.25, 0.54)], BookInk.c(0xFF8E9AA6))
        poly([(0.22, 0.42), (0.44, 0.36), (0.45, 0.4), (0.23, 0.46)], BookInk.c(0xFFC4CDD6))
        segment(0.35, 0.46, 0.42, 0.92, BookInk.wood, 0.035)
    }

    private func lamp(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let a = h / w
        glow(x + s * 0.7 * a, y - s * 0.7, s * 2.6, BookInk.c(0x99FFD27A))
        let body = path { p in
            move(&p, x - s * a, y); curve(&p, x - s * a, y - s * 0.6, x + s * 0.4 * a, y - s * 0.6, x + s * 0.9 * a, y - s * 0.3)
            line(&p, x + s * 1.1 * a, y - s * 0.35); line(&p, x + s * 0.9 * a, y); p.closeSubpath()
        }
        fill(body, BookInk.c(0xFFB0703F))
        oval(x - s * 0.15 * a, y - s * 0.32, s * 0.35, s * 0.1, BookInk.c(0xFF8A522A))
        flame(x + s * 1.0 * a, y - s * 0.38, s * 0.9)
    }

    // Wisdom

    private func incense() {
        // Let my prayer be set forth before thee as incense (Psalm 141:2): the smoke rising from the censer.
        let a = h / w
        for i in 0..<3 {
            let d = CGFloat(i) * 0.05
            stroke(path { p in move(&p, 0.5, 0.62); curve(&p, 0.42 + d, 0.48, 0.6 - d, 0.36, 0.48 + d, 0.2); quad(&p, 0.42, 0.12, 0.5 + d, 0.06) },
                   Color.white.opacity(0.5 - Double(i) * 0.12), 0.02)
        }
        oval(0.5, 0.66, 0.12 * a * w / h, 0.06, BookInk.gold)
        let bowl = path { p in move(&p, 0.38, 0.66); quad(&p, 0.5, 0.86, 0.62, 0.66); p.closeSubpath() }
        fill(bowl, top: BookInk.gold, bottom: BookInk.goldDeep, from: 0.66, to: 0.8)
        rect(0.5 - 0.03 * a, 0.76, 0.06 * a, 0.1, BookInk.goldDeep)
        rect(0.5 - 0.08 * a, 0.86, 0.16 * a, 0.03, BookInk.gold, corner: 0.01)
        glow(0.5, 0.64, 0.1, BookInk.flame.opacity(0.6))
        // The chains of Manasseh, loosed.
        for i in 0..<5 { stroke(Path(ellipseIn: CGRect(x: (0.12 + CGFloat(i) * 0.04) * w, y: (0.82 + CGFloat(i % 2) * 0.02) * h, width: 0.045 * w, height: 0.035 * h)), BookInk.c(0xFF9AA4AE), 0.008) }
    }

    private func whirlwind() {
        // Then the Lord answered Job out of the whirlwind (Job 38:1).
        for i in 0..<7 {
            let y = 0.12 + CGFloat(i) * 0.09
            let rx = 0.3 - CGFloat(i) * 0.035
            let ring = Path(ellipseIn: CGRect(x: (0.55 - rx + CGFloat(i % 2) * 0.02) * w, y: y * h, width: rx * 2 * w, height: 0.06 * h))
            ctx.stroke(ring, with: .color(Color.white.opacity(0.55 - Double(i) * 0.04)), style: StrokeStyle(lineWidth: 0.018 * h, lineCap: .round))
        }
        glow(0.5, 0.2, 0.3, BookInk.goldLight.opacity(0.35))
        // Job on the ash heap, a small figure bowed.
        oval(0.24, 0.9, 0.12, 0.03, Color.black.opacity(0.25))
        let figure = path { p in move(&p, 0.18, 0.9); curve(&p, 0.18, 0.78, 0.24, 0.74, 0.28, 0.76); curve(&p, 0.3, 0.8, 0.3, 0.86, 0.3, 0.9); p.closeSubpath() }
        fill(figure, BookInk.c(0xFF6B4E3A))
        circle(0.27, 0.72, 0.035, BookInk.c(0xFFC98F67))
    }

    private func hourglass() {
        // For everything there is a season (Ecclesiastes 3:1): the hourglass in the setting sun.
        let a = h / w
        rect(0.5 - 0.16 * a, 0.18, 0.32 * a, 0.04, BookInk.wood, corner: 0.01)
        rect(0.5 - 0.16 * a, 0.84, 0.32 * a, 0.04, BookInk.wood, corner: 0.01)
        for d: CGFloat in [-1, 1] { segment(0.5 + d * 0.14 * a, 0.22, 0.5 + d * 0.14 * a, 0.84, BookInk.woodDark, 0.014) }
        let glass = path { p in
            move(&p, 0.5 - 0.11 * a, 0.22); quad(&p, 0.5 - 0.11 * a, 0.48, 0.5 - 0.01 * a, 0.53); quad(&p, 0.5 - 0.11 * a, 0.58, 0.5 - 0.11 * a, 0.84)
            line(&p, 0.5 + 0.11 * a, 0.84); quad(&p, 0.5 + 0.11 * a, 0.58, 0.5 + 0.01 * a, 0.53); quad(&p, 0.5 + 0.11 * a, 0.48, 0.5 + 0.11 * a, 0.22); p.closeSubpath()
        }
        fill(glass, Color.white.opacity(0.35))
        poly([(0.5 - 0.07 * a, 0.36), (0.5 + 0.07 * a, 0.36), (0.5, 0.5)], BookInk.c(0xFFE8C27A))
        poly([(0.5 - 0.1 * a, 0.84), (0.5, 0.7), (0.5 + 0.1 * a, 0.84)], BookInk.c(0xFFE8C27A))
        segment(0.5, 0.5, 0.5, 0.72, BookInk.c(0xFFE8C27A), 0.005)
    }

    private func lilies(_ x0: CGFloat, _ base: CGFloat) {
        // I am the rose of Sharon, and the lily of the valleys (Song of Songs 2:1).
        let spots: [(CGFloat, CGFloat)] = [(0, 0.42), (0.14, 0.5), (0.28, 0.4), (0.4, 0.52), (0.52, 0.44)]
        for (dx, top) in spots {
            let x = x0 - 0.26 + dx
            segment(x, base, x + 0.01, top, BookInk.leaf, 0.012)
            oval(x + 0.03, (base + top) / 2, 0.02, 0.05, BookInk.leafLight)
            for d: CGFloat in [-1, 0, 1] {
                let petal = path { p in
                    move(&p, x, top); quad(&p, x + d * 0.05, top - 0.04, x + d * 0.045, top - 0.12)
                    quad(&p, x + d * 0.01, top - 0.06, x, top); p.closeSubpath()
                }
                fill(petal, Color.white.opacity(0.95))
            }
            circle(x, top - 0.02, 0.012, BookInk.gold)
        }
        // The dove of the Song.
        dove(0.74, 0.24, 0.08)
    }

    private func dove(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let a = h / w
        oval(x, y, s * a * w / h * 1.0, s * 0.32, BookInk.white)
        let wing = path { p in move(&p, x - s * 0.2 * a, y - s * 0.1); curve(&p, x - s * 0.5 * a, y - s * 1.3, x + s * 0.6 * a, y - s * 1.4, x + s * 0.8 * a, y - s); curve(&p, x + s * 0.4 * a, y - s * 0.6, x + s * 0.3 * a, y - s * 0.2, x - s * 0.2 * a, y - s * 0.1); p.closeSubpath() }
        fill(wing, BookInk.c(0xFFE3E7EC))
        circle(x + s * 0.95 * a, y - s * 0.1, s * 0.3, BookInk.white)
        poly([(x + s * 1.2 * a, y - s * 0.1), (x + s * 1.45 * a, y), (x + s * 1.2 * a, y + s * 0.06)], BookInk.c(0xFFE9A13B))
    }

    private func sevenPillars() {
        // Wisdom hath builded her house, she hath hewn out her seven pillars (Proverbs 9:1).
        rect(0.1, 0.84, 0.8, 0.05, BookInk.stoneShade)
        poly([(0.08, 0.3), (0.5, 0.14), (0.92, 0.3)], BookInk.c(0xFFF3E6C4))
        rect(0.08, 0.3, 0.84, 0.05, BookInk.gold)
        for i in 0..<7 {
            let x = 0.14 + CGFloat(i) * 0.115
            rect(x, 0.35, 0.05, 0.49, BookInk.c(0xFFF6EDD6))
            rect(x + 0.034, 0.35, 0.016, 0.49, Color.black.opacity(0.08))
            rect(x - 0.008, 0.35, 0.066, 0.025, BookInk.stoneShade)
        }
        glow(0.5, 0.55, 0.18, BookInk.flame.opacity(0.45))
        flame(0.5, 0.66, 0.12)
    }

    private func oliveBranch(_ x: CGFloat, _ y: CGFloat) {
        segment(x - 0.3, y + 0.1, x + 0.3, y - 0.08, BookInk.c(0xFF6B4E2A), 0.014)
        for i in 0..<8 {
            let t = CGFloat(i) / 7
            let lx = x - 0.28 + t * 0.56, ly = y + 0.09 - t * 0.16
            let up: CGFloat = i % 2 == 0 ? -1 : 1
            oval(lx + 0.02, ly + up * 0.035, 0.035, 0.014, BookInk.olive)
            if i % 3 == 1 { circle(lx, ly + up * 0.05, 0.016, BookInk.c(0xFF3E4A2A)) }
        }
    }

    // The Prophets

    private func seraphCoal() {
        // A seraph with a live coal from the altar, touching the prophet's lips (Isaiah 6:6–7).
        glow(0.5, 0.42, 0.45, BookInk.goldLight.opacity(0.6))
        for d: CGFloat in [-1, 1] {
            for i in 0..<3 {
                let y0 = 0.26 + CGFloat(i) * 0.16
                let wing = path { p in
                    move(&p, 0.5 + d * 0.04, y0 + 0.04)
                    curve(&p, 0.5 + d * 0.16, y0 - 0.1, 0.5 + d * 0.3, y0 - 0.06, 0.5 + d * 0.38, y0 + 0.02)
                    curve(&p, 0.5 + d * 0.26, y0 + 0.04, 0.5 + d * 0.14, y0 + 0.08, 0.5 + d * 0.04, y0 + 0.08); p.closeSubpath()
                }
                fill(wing, top: BookInk.c(0xFFFFE6A8), bottom: BookInk.c(0xFFE9763A).opacity(0.85), from: y0 - 0.08, to: y0 + 0.08)
            }
        }
        circle(0.5, 0.3, 0.06, BookInk.c(0xFFFFF1C8))
        // The tongs and the glowing coal.
        segment(0.58, 0.86, 0.66, 0.68, BookInk.c(0xFF6E6E78), 0.012)
        segment(0.6, 0.86, 0.7, 0.7, BookInk.c(0xFF6E6E78), 0.012)
        glow(0.68, 0.67, 0.08, BookInk.flame.opacity(0.8))
        circle(0.68, 0.67, 0.03, BookInk.c(0xFFFF6A2A))
    }

    private func almondJar() {
        // A rod of an almond tree (Jeremiah 1:11) and the potter's vessel (Jeremiah 18).
        stroke(path { p in move(&p, 0.22, 0.95); curve(&p, 0.24, 0.6, 0.18, 0.4, 0.3, 0.16) }, BookInk.c(0xFF6B4E2A), 0.016)
        for (x, y) in [(0.24, 0.7), (0.2, 0.5), (0.26, 0.34), (0.3, 0.2), (0.22, 0.26)] as [(CGFloat, CGFloat)] {
            for i in 0..<5 {
                let a = CGFloat(i) / 5 * 2 * .pi
                circle(x + cos(a) * 0.018 * h / w, y + sin(a) * 0.018, 0.016, BookInk.c(0xFFFBE3EA))
            }
            circle(x, y, 0.008, BookInk.c(0xFFE58AA8))
        }
        let jar = path { p in
            move(&p, 0.56, 0.95); curve(&p, 0.46, 0.84, 0.48, 0.62, 0.58, 0.56); line(&p, 0.58, 0.48); line(&p, 0.74, 0.48); line(&p, 0.74, 0.56)
            curve(&p, 0.84, 0.62, 0.86, 0.84, 0.76, 0.95); p.closeSubpath()
        }
        fill(jar, top: BookInk.c(0xFFD08A58), bottom: BookInk.c(0xFF8C4E2A), from: 0.48, to: 0.95)
        oval(0.66, 0.48, 0.09, 0.02, BookInk.c(0xFF6B3A1E))
        stroke(path { p in move(&p, 0.52, 0.72); quad(&p, 0.66, 0.78, 0.8, 0.72) }, BookInk.c(0xFFF0C18F), 0.008)
    }

    private func ruins() {
        // How doth the city sit solitary (Lamentations 1:1): broken walls under the moon.
        walls(0.86, 0.22, from: 0.06, to: 0.3, tumble: false)
        walls(0.86, 0.12, from: 0.36, to: 0.6, tumble: false)
        walls(0.86, 0.3, from: 0.68, to: 0.94, tumble: false)
        for (x, y) in [(0.44, 0.86), (0.5, 0.88), (0.62, 0.9), (0.33, 0.9)] as [(CGFloat, CGFloat)] { rect(x, y, 0.04, 0.035, BookInk.stoneShade, corner: 0.004) }
        // A small lamp still burning in the ruins.
        lamp(0.46, 0.8, 0.05)
    }

    private func willowRiver() {
        // By the rivers of Babylon, the harps hanged upon the willows (Psalm 137; Baruch).
        water(0.8, BookInk.c(0xFF4C8FB0), seed: 31)
        segment(0.3, 0.8, 0.32, 0.3, BookInk.c(0xFF5E3A1A), 0.03)
        for i in 0..<12 {
            let x = 0.12 + CGFloat(i) * 0.035
            stroke(path { p in move(&p, 0.32, 0.3); quad(&p, x, 0.3, x - 0.02, 0.62 + CGFloat(i % 3) * 0.05) }, BookInk.c(0xFF8DAA5A), 0.008)
        }
        harp(0.44, 0.62, 0.22)
        scroll(0.72, 0.72, 0.12)
    }

    private func wheels() {
        // A wheel in the middle of a wheel, full of eyes (Ezekiel 1:16–18).
        glow(0.5, 0.48, 0.42, BookInk.goldLight.opacity(0.4))
        for (rx, ry, rot) in [(0.3, 0.3, 0.0), (0.3, 0.12, 0.0), (0.12, 0.3, 0.0)] as [(CGFloat, CGFloat, Double)] {
            let ring = Path(ellipseIn: CGRect(x: (0.5 - rx * h / w) * w, y: (0.48 - ry) * h, width: rx * 2 * h, height: ry * 2 * h))
            ctx.stroke(ring, with: .color(BookInk.gold), lineWidth: 0.022 * h)
            ctx.stroke(ring, with: .color(BookInk.goldLight), lineWidth: 0.008 * h)
            _ = rot
        }
        for i in 0..<10 {
            let a = CGFloat(i) / 10 * 2 * .pi
            let ex = 0.5 + cos(a) * 0.3 * h / w, ey = 0.48 + sin(a) * 0.3
            oval(ex, ey, 0.02, 0.012, Color.white); circle(ex, ey, 0.007, BookInk.c(0xFF2F4F7F))
        }
    }

    private func lion(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        // The lion: Daniel's den, and Saint Mark's sign.
        let a = h / w
        oval(x, base, s * 0.9, s * 0.08, Color.black.opacity(0.2))
        let body = path { p in
            move(&p, x - s * 0.9 * a, base); curve(&p, x - s * 0.95 * a, base - s * 0.5, x - s * 0.4 * a, base - s * 0.62, x + s * 0.1 * a, base - s * 0.56)
            line(&p, x + s * 0.45 * a, base - s * 0.5); line(&p, x + s * 0.5 * a, base); line(&p, x + s * 0.3 * a, base)
            line(&p, x + s * 0.28 * a, base - s * 0.25); line(&p, x - s * 0.5 * a, base - s * 0.25); line(&p, x - s * 0.55 * a, base); p.closeSubpath()
        }
        fill(body, top: BookInk.c(0xFFE7B45C), bottom: BookInk.c(0xFFB97A2E), from: base - s * 0.6, to: base)
        // The tail with its tuft.
        stroke(path { p in move(&p, x - s * 0.9 * a, base - s * 0.3); curve(&p, x - s * 1.2 * a, base - s * 0.4, x - s * 1.1 * a, base - s * 0.8, x - s * 1.25 * a, base - s * 0.85) }, BookInk.c(0xFFC98A3A), s * 0.05)
        circle(x - s * 1.25 * a, base - s * 0.86, s * 0.07, BookInk.c(0xFF8A4E1E))
        // The mane and the head.
        circle(x + s * 0.42 * a, base - s * 0.62, s * 0.34, BookInk.c(0xFFA8621E))
        circle(x + s * 0.42 * a, base - s * 0.62, s * 0.26, BookInk.c(0xFFC07A2E))
        circle(x + s * 0.5 * a, base - s * 0.6, s * 0.2, BookInk.c(0xFFEEC273))
        circle(x + s * 0.44 * a, base - s * 0.66, s * 0.03, BookInk.ink); circle(x + s * 0.58 * a, base - s * 0.66, s * 0.03, BookInk.ink)
        oval(x + s * 0.52 * a, base - s * 0.54, s * 0.06, s * 0.04, BookInk.c(0xFF6B3A1E))
    }

    private func furnace() {
        // The burning fiery furnace, and the fourth like the Son of God walking with the three (Daniel 3:25).
        rect(0.18, 0.4, 0.64, 0.52, BookInk.c(0xFF7A4E3A), corner: 0.02)
        for r in 0..<5 { for col in 0..<6 { rect(0.19 + CGFloat(col) * 0.105 + CGFloat(r % 2) * 0.05, 0.42 + CGFloat(r) * 0.1, 0.09, 0.08, BookInk.c(0xFF8C5A44), corner: 0.005) } }
        let mouth = path { p in move(&p, 0.3, 0.92); line(&p, 0.3, 0.6); quad(&p, 0.5, 0.42, 0.7, 0.6); line(&p, 0.7, 0.92); p.closeSubpath() }
        fill(mouth, top: BookInk.c(0xFFFFE6A0), bottom: BookInk.c(0xFFFF7A2A), from: 0.5, to: 0.92)
        for (i, x) in [0.37, 0.46, 0.55, 0.63].enumerated() {
            let fx = CGFloat(x)
            rect(fx - 0.015, 0.7, 0.03, 0.18, i == 3 ? Color.white.opacity(0.95) : BookInk.c(0xFF5E3A1A).opacity(0.75), corner: 0.01)
            circle(fx, 0.68, 0.022, i == 3 ? Color.white : BookInk.c(0xFF5E3A1A).opacity(0.75))
        }
        glow(0.63, 0.74, 0.1, Color.white.opacity(0.7))
        for i in 0..<5 { flame(0.32 + CGFloat(i) * 0.09, 0.94, 0.1) }
    }

    private func pool() {
        // The garden of Susanna, with its pool.
        oval(0.68, 0.86, 0.3, 0.06, BookInk.c(0xFF5EA7CF))
        oval(0.68, 0.85, 0.24, 0.035, Color.white.opacity(0.3))
        olive(0.82, 0.78, 0.4)
    }

    private func brokenIdol() {
        // Bel's idol fallen and broken, its feet of clay (Bel and the Dragon; Daniel 2).
        rect(0.34, 0.8, 0.32, 0.08, BookInk.stoneShade)
        rect(0.42, 0.56, 0.16, 0.24, BookInk.c(0xFFB0905A))
        rect(0.4, 0.5, 0.2, 0.08, BookInk.c(0xFFC9A66A))
        poly([(0.2, 0.84), (0.34, 0.74), (0.38, 0.8), (0.26, 0.9)], BookInk.c(0xFFE9B949))
        circle(0.68, 0.84, 0.06, BookInk.c(0xFFE9B949))
        poly([(0.62, 0.9), (0.78, 0.86), (0.8, 0.92), (0.64, 0.95)], BookInk.c(0xFFC9A66A))
        segment(0.42, 0.62, 0.5, 0.7, BookInk.ink.opacity(0.4), 0.006); segment(0.5, 0.7, 0.47, 0.78, BookInk.ink.opacity(0.4), 0.006)
    }

    private func vine() {
        // I will betroth thee unto me for ever (Hosea 2:19): the vine with its grapes and the ring.
        stroke(path { p in move(&p, 0.1, 0.95); curve(&p, 0.3, 0.6, 0.6, 0.8, 0.86, 0.3) }, BookInk.c(0xFF6B4E2A), 0.02)
        for (x, y) in [(0.32, 0.6), (0.58, 0.58), (0.76, 0.42)] as [(CGFloat, CGFloat)] {
            oval(x + 0.05, y - 0.06, 0.07, 0.04, BookInk.leaf)
            for (dx, dy) in [(0.0, 0.0), (-0.02, 0.04), (0.02, 0.04), (0.0, 0.08), (-0.01, 0.12), (0.03, 0.08)] as [(CGFloat, CGFloat)] {
                circle(x + dx, y + dy, 0.025, BookInk.c(0xFF6B3A7A))
            }
        }
        let ring = Path(ellipseIn: CGRect(x: 0.14 * w, y: 0.22 * h, width: 0.16 * h, height: 0.16 * h))
        ctx.stroke(ring, with: .color(BookInk.gold), lineWidth: 0.02 * h)
        glow(0.14 + 0.08 * h / w, 0.3, 0.12, BookInk.goldLight.opacity(0.5))
    }

    private func locusts() {
        // The locusts, and then: I will pour out my spirit upon all flesh (Joel 1:4; 2:28).
        var r = SeededRandom(seed: 7)
        for _ in 0..<16 {
            let x = CGFloat.random(in: 0.05...0.95, using: &r), y = CGFloat.random(in: 0.15...0.6, using: &r)
            oval(x, y, 0.018, 0.007, BookInk.c(0xFF5E5A2E).opacity(0.8))
            oval(x - 0.004, y - 0.008, 0.012, 0.005, Color.white.opacity(0.4))
        }
        for i in 0..<5 { flame(0.2 + CGFloat(i) * 0.15, 0.9, 0.08) }
    }

    private func plumbLine() {
        // Behold, the Lord stood upon a wall made by a plumbline, with a plumbline in his hand (Amos 7:7).
        walls(0.9, 0.36, from: 0.1, to: 0.46, tumble: false)
        segment(0.66, 0.1, 0.66, 0.7, BookInk.c(0xFF3B2618), 0.006)
        poly([(0.64, 0.7), (0.68, 0.7), (0.66, 0.78)], BookInk.c(0xFF7E8894))
        segment(0.6, 0.1, 0.72, 0.1, BookInk.wood, 0.02)
        // The basket of summer fruit (Amos 8:1).
        let basket = path { p in move(&p, 0.6, 0.86); line(&p, 0.88, 0.86); line(&p, 0.84, 0.96); line(&p, 0.64, 0.96); p.closeSubpath() }
        fill(basket, BookInk.c(0xFFB98B4A))
        for (x, c) in [(0.66, 0xFFE3463A), (0.72, 0xFFF29B38), (0.78, 0xFF6B3A7A), (0.84, 0xFFE3463A)] as [(CGFloat, UInt32)] { circle(x, 0.84, 0.03, BookInk.c(c)) }
    }

    private func rocks() {
        // Though thou exalt thyself as the eagle, and set thy nest among the stars (Obadiah 4): Edom's cliffs.
        let cliff = path { p in
            move(&p, 0, 1); line(&p, 0, 0.62); line(&p, 0.12, 0.52); line(&p, 0.22, 0.6); line(&p, 0.34, 0.5); line(&p, 0.42, 0.66)
            line(&p, 0.58, 0.56); line(&p, 0.7, 0.64); line(&p, 0.84, 0.5); line(&p, 1, 0.58); line(&p, 1, 1); p.closeSubpath()
        }
        fill(cliff, top: BookInk.c(0xFFC5765A), bottom: BookInk.c(0xFF6E3A2A), from: 0.5, to: 1)
    }

    private func eagle(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        // The eagle with its wings spread: Saint John's sign, soaring.
        let a = h / w
        glow(x, y, s * 0.9, BookInk.goldLight.opacity(0.5))
        for d: CGFloat in [-1, 1] {
            let wing = path { p in
                move(&p, x, y)
                curve(&p, x + d * s * 0.4 * a, y - s * 0.5, x + d * s * 1.1 * a, y - s * 0.7, x + d * s * 1.5 * a, y - s * 0.5)
                line(&p, x + d * s * 1.3 * a, y - s * 0.38); line(&p, x + d * s * 1.4 * a, y - s * 0.28); line(&p, x + d * s * 1.2 * a, y - s * 0.2)
                line(&p, x + d * s * 1.25 * a, y - s * 0.1); curve(&p, x + d * s * 0.8 * a, y, x + d * s * 0.4 * a, y + s * 0.1, x, y + s * 0.1); p.closeSubpath()
            }
            fill(wing, top: BookInk.c(0xFFB0773A), bottom: BookInk.c(0xFF6B4122), from: y - s * 0.7, to: y + s * 0.1)
            for i in 0..<4 { segment(x + d * s * (0.4 + CGFloat(i) * 0.25) * a, y - s * (0.2 + CGFloat(i) * 0.06), x + d * s * (0.5 + CGFloat(i) * 0.25) * a, y - s * (0.05 + CGFloat(i) * 0.05), BookInk.goldLight.opacity(0.5), s * 0.02) }
        }
        oval(x, y + s * 0.15, s * 0.18 * a * w / h, s * 0.32, BookInk.c(0xFF7A4A26))
        circle(x, y - s * 0.22, s * 0.14, BookInk.white)
        poly([(x + s * 0.1 * a, y - s * 0.24), (x + s * 0.24 * a, y - s * 0.2), (x + s * 0.1 * a, y - s * 0.16)], BookInk.gold)
        circle(x + s * 0.04 * a, y - s * 0.25, s * 0.025, BookInk.ink)
        poly([(x - s * 0.14 * a, y + s * 0.42), (x, y + s * 0.62), (x + s * 0.14 * a, y + s * 0.42)], BookInk.c(0xFF6B4122))
    }

    private func greatFish() {
        // The great fish that swallowed Jonah, and the gourd over Nineveh.
        let a = h / w
        let body = path { p in
            move(&p, 0.12, 0.74); curve(&p, 0.2, 0.5, 0.56, 0.44, 0.76, 0.6); line(&p, 0.92, 0.48); line(&p, 0.88, 0.7); line(&p, 0.94, 0.86)
            line(&p, 0.76, 0.76); curve(&p, 0.56, 0.92, 0.22, 0.92, 0.12, 0.74); p.closeSubpath()
        }
        fill(body, top: BookInk.c(0xFF5E7E9C), bottom: BookInk.c(0xFF2E4A66), from: 0.44, to: 0.92)
        stroke(path { p in move(&p, 0.12, 0.74); quad(&p, 0.3, 0.8, 0.5, 0.76) }, BookInk.c(0xFF1E3046), 0.01)
        circle(0.26, 0.64, 0.02, Color.white); circle(0.26, 0.64, 0.01, BookInk.ink)
        // The spout of water.
        for i in 0..<3 { stroke(path { p in move(&p, 0.42, 0.5); quad(&p, 0.38 + CGFloat(i) * 0.04, 0.34, 0.34 + CGFloat(i) * 0.08, 0.38) }, Color.white.opacity(0.7), 0.01) }
        _ = a
    }

    private func bethlehem() {
        // The little town of Bethlehem on its hill, its windows lit.
        for (x, y, bw, bh) in [(0.18, 0.7, 0.14, 0.14), (0.32, 0.66, 0.12, 0.18), (0.46, 0.68, 0.16, 0.16), (0.62, 0.64, 0.12, 0.2), (0.74, 0.7, 0.14, 0.14)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            rect(x, y, bw, bh, BookInk.c(0xFFCDB28A))
            rect(x, y, bw, 0.02, BookInk.c(0xFFA88C62))
            rect(x + bw * 0.4, y + bh * 0.4, bw * 0.2, bh * 0.25, BookInk.c(0xFFFFD27A))
            glow(x + bw * 0.5, y + bh * 0.52, 0.05, BookInk.flame.opacity(0.4))
        }
        rect(0.4, 0.56, 0.04, 0.1, BookInk.c(0xFFCDB28A))
        poly([(0.39, 0.56), (0.42, 0.5), (0.45, 0.56)], BookInk.c(0xFFA88C62))
    }

    private func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        // The star which they saw in the east went before them (Matthew 2:9).
        glow(x, y, r * 3, BookInk.goldLight.opacity(0.6))
        segment(x, y, x, 0.62, BookInk.goldLight.opacity(0.35), r * 0.2)
        let a = h / w
        let d = r * 0.2
        let p = path { p in
            move(&p, x, y - r); quad(&p, x + d * a, y - d, x + r * a, y); quad(&p, x + d * a, y + d, x, y + r * 1.4)
            quad(&p, x - d * a, y + d, x - r * a, y); quad(&p, x - d * a, y - d, x, y - r); p.closeSubpath()
        }
        fill(p, BookInk.c(0xFFFFF6D6))
    }

    private func manger() {
        let base: CGFloat = 0.94
        poly([(0.4, base - 0.1), (0.6, base - 0.1), (0.57, base), (0.43, base)], BookInk.wood)
        segment(0.41, base - 0.1, 0.38, base, BookInk.woodDark, 0.01); segment(0.59, base - 0.1, 0.62, base, BookInk.woodDark, 0.01)
        oval(0.5, base - 0.11, 0.07, 0.025, BookInk.c(0xFFE8C27A))
        glow(0.5, base - 0.12, 0.08, Color.white.opacity(0.6))
        circle(0.52, base - 0.13, 0.018, BookInk.c(0xFFF3D2B4))
    }

    private func nineveh() {
        // The gates of the rivers shall be opened (Nahum 2:6): the great city with the waters rising.
        for (x, top) in [(0.14, 0.46), (0.3, 0.38), (0.48, 0.3), (0.66, 0.4), (0.82, 0.48)] as [(CGFloat, CGFloat)] {
            rect(x - 0.07, top, 0.14, 0.86 - top, BookInk.c(0xFFB98A5E))
            for i in 0..<3 { rect(x - 0.07 + CGFloat(i) * 0.05, top - 0.03, 0.03, 0.03, BookInk.c(0xFFB98A5E)) }
            rect(x - 0.02, top + 0.1, 0.04, 0.06, BookInk.c(0xFF5E3A2A))
        }
        water(0.78, BookInk.c(0xFF3E7EA8), seed: 5)
    }

    private func watchtower() {
        // I will stand upon my watch, and set me upon the tower (Habakkuk 2:1).
        rect(0.4, 0.3, 0.2, 0.62, BookInk.stone)
        rect(0.4, 0.3, 0.2, 0.06, BookInk.stoneShade)
        for i in 0..<4 { rect(0.38 + CGFloat(i) * 0.065, 0.24, 0.04, 0.06, BookInk.stone) }
        rect(0.47, 0.46, 0.06, 0.1, BookInk.c(0xFF3B2618))
        rect(0.46, 0.76, 0.08, 0.16, BookInk.c(0xFF6B4A2E), corner: 0.02)
        // The vision written plainly upon tables (Habakkuk 2:2).
        rect(0.68, 0.7, 0.14, 0.2, BookInk.stone, corner: 0.02)
        for i in 0..<4 { segment(0.7, 0.74 + CGFloat(i) * 0.04, 0.8, 0.74 + CGFloat(i) * 0.04, BookInk.stoneShade, 0.006) }
    }

    private func trumpet() {
        // The great day of the Lord is near, a day of the trumpet (Zephaniah 1:14–16).
        let horn = path { p in
            move(&p, 0.16, 0.56); line(&p, 0.62, 0.46); quad(&p, 0.76, 0.3, 0.84, 0.32); line(&p, 0.84, 0.74)
            quad(&p, 0.76, 0.74, 0.62, 0.56); line(&p, 0.16, 0.6); p.closeSubpath()
        }
        fill(horn, top: BookInk.goldLight, bottom: BookInk.goldDeep, from: 0.3, to: 0.74)
        oval(0.84, 0.53, 0.04, 0.21, BookInk.goldDeep)
        rect(0.12, 0.55, 0.05, 0.06, BookInk.gold, corner: 0.01)
        for i in 0..<3 { stroke(path { p in move(&p, 0.9, 0.36 + CGFloat(i) * 0.16); quad(&p, 0.96, 0.44 + CGFloat(i) * 0.16, 0.9, 0.52 + CGFloat(i) * 0.16) }, Color.white.opacity(0.5), 0.008) }
    }

    private func foundation() {
        // The foundation of the Lord's house laid again (Haggai 2:18): the corner stone and the builders' line.
        for r in 0..<3 {
            for col in 0..<(6 - r) {
                let x = 0.14 + CGFloat(col) * 0.12 + CGFloat(r) * 0.06
                rect(x, 0.86 - CGFloat(r) * 0.09, 0.11, 0.08, r == 0 && col == 0 ? BookInk.gold : BookInk.stone, corner: 0.006)
                rect(x, 0.86 - CGFloat(r) * 0.09, 0.11, 0.015, BookInk.stoneShade)
            }
        }
        segment(0.12, 0.6, 0.88, 0.6, BookInk.c(0xFFC0392B), 0.004)
        temple(0.5, 0.56, 0.18, glory: false)
    }

    private func olive(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        let a = h / w
        stroke(path { p in move(&p, x, base); curve(&p, x - s * 0.1 * a, base - s * 0.3, x + s * 0.1 * a, base - s * 0.4, x, base - s * 0.6) }, BookInk.c(0xFF6B4E2A), s * 0.08)
        for (dx, dy, r) in [(-0.22, 0.66, 0.22), (0.22, 0.64, 0.22), (0, 0.8, 0.26)] as [(CGFloat, CGFloat, CGFloat)] {
            circle(x + dx * s * a, base - dy * s, r * s, BookInk.olive)
        }
        for (dx, dy) in [(-0.2, 0.7), (0.1, 0.84), (0.24, 0.62)] as [(CGFloat, CGFloat)] { circle(x + dx * s * a, base - dy * s, s * 0.035, BookInk.c(0xFF3E4A2A)) }
    }

    private func wingedSun() {
        // Unto you that fear my name shall the Sun of righteousness arise with healing in his wings (Malachi 4:2).
        glow(0.5, 0.48, 0.5, BookInk.goldLight.opacity(0.7))
        for d: CGFloat in [-1, 1] {
            for i in 0..<4 {
                let y = 0.4 + CGFloat(i) * 0.05
                let wing = path { p in
                    move(&p, 0.5 + d * 0.1, y); quad(&p, 0.5 + d * 0.3, y - 0.12 + CGFloat(i) * 0.02, 0.5 + d * (0.46 - CGFloat(i) * 0.05), y - 0.04)
                    quad(&p, 0.5 + d * 0.3, y + 0.02, 0.5 + d * 0.1, y + 0.04); p.closeSubpath()
                }
                fill(wing, BookInk.gold.blend(.white, 0.15 * Double(i)))
            }
        }
        circle(0.5, 0.46, 0.13, BookInk.c(0xFFFFD27A))
        circle(0.5, 0.46, 0.09, BookInk.c(0xFFFFF1C8))
    }

    private func angel(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        glow(x, y - s * 0.4, s, BookInk.goldLight.opacity(0.5))
        fill(path { p in move(&p, x - s * 0.3, y + s * 0.6); quad(&p, x, y - s * 0.5, x + s * 0.3, y + s * 0.6); p.closeSubpath() }, Color.white.opacity(0.9))
        circle(x, y - s * 0.3, s * 0.1, BookInk.c(0xFFF3D2B4))
        let ring = Path(ellipseIn: CGRect(x: (x - 0.06) * w, y: (y - s * 0.5) * h, width: 0.12 * w, height: 0.05 * h))
        ctx.stroke(ring, with: .color(BookInk.gold), lineWidth: 0.008 * h)
    }

    private func ox() {
        // The ox of Saint Luke, the sacrifice: strong and patient, in the evening light.
        let a = h / w
        let x: CGFloat = 0.48, base: CGFloat = 0.88, s: CGFloat = 0.42
        oval(x, base, s * 0.9, s * 0.06, Color.black.opacity(0.2))
        let body = path { p in
            move(&p, x - s * 0.9 * a, base - s * 0.2); curve(&p, x - s * 0.95 * a, base - s * 0.7, x - s * 0.3 * a, base - s * 0.75, x + s * 0.4 * a, base - s * 0.7)
            line(&p, x + s * 0.5 * a, base - s * 0.25); line(&p, x + s * 0.45 * a, base); line(&p, x + s * 0.32 * a, base); line(&p, x + s * 0.3 * a, base - s * 0.25)
            line(&p, x - s * 0.55 * a, base - s * 0.25); line(&p, x - s * 0.58 * a, base); line(&p, x - s * 0.72 * a, base); p.closeSubpath()
        }
        fill(body, top: BookInk.c(0xFF9A5E36), bottom: BookInk.c(0xFF5E3620), from: base - s * 0.75, to: base)
        let head = path { p in
            move(&p, x + s * 0.35 * a, base - s * 0.72); line(&p, x + s * 0.8 * a, base - s * 0.62); line(&p, x + s * 0.86 * a, base - s * 0.36)
            line(&p, x + s * 0.66 * a, base - s * 0.32); line(&p, x + s * 0.42 * a, base - s * 0.45); p.closeSubpath()
        }
        fill(head, BookInk.c(0xFF7A4528))
        oval(x + s * 0.82 * a, base - s * 0.4, s * 0.08, s * 0.06, BookInk.c(0xFFC79A7A))
        stroke(path { p in move(&p, x + s * 0.5 * a, base - s * 0.72); quad(&p, x + s * 0.4 * a, base - s * 0.95, x + s * 0.55 * a, base - s * 1.0) }, BookInk.c(0xFFF1E3C2), s * 0.05)
        stroke(path { p in move(&p, x + s * 0.7 * a, base - s * 0.68); quad(&p, x + s * 0.85 * a, base - s * 0.9, x + s * 0.75 * a, base - s * 0.98) }, BookInk.c(0xFFF1E3C2), s * 0.05)
        circle(x + s * 0.62 * a, base - s * 0.6, s * 0.03, BookInk.ink)
    }

    private func tongues() {
        // There appeared unto them cloven tongues like as of fire, and it sat upon each of them (Acts 2:3).
        glow(0.5, 0.3, 0.45, BookInk.goldLight.opacity(0.6))
        dove(0.46, 0.22, 0.07)
        for i in 0..<6 {
            let x = 0.16 + CGFloat(i) * 0.135
            let y: CGFloat = 0.68 + (i % 2 == 0 ? 0 : -0.04)
            flame(x, y, 0.16)
            // The apostles below, gathered in one place.
            fill(path { p in move(&p, x - 0.05, 1); quad(&p, x, y + 0.08, x + 0.05, 1); p.closeSubpath() }, BookInk.c(0xFF6B3A5E).blend(BookInk.c(0xFF2E5A7A), Double(i) / 6))
            circle(x, y + 0.1, 0.035, BookInk.c(0xFFE6B48C))
        }
    }

    private func ship(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        // The ship of Paul's voyages under a full sail.
        let a = h / w
        let hull = path { p in
            move(&p, x - s * 0.8 * a, base - s * 0.25); line(&p, x + s * 0.8 * a, base - s * 0.25)
            quad(&p, x + s * 0.6 * a, base, x + s * 0.4 * a, base); line(&p, x - s * 0.5 * a, base); quad(&p, x - s * 0.7 * a, base, x - s * 0.8 * a, base - s * 0.25); p.closeSubpath()
        }
        fill(hull, top: BookInk.c(0xFFA0683A), bottom: BookInk.woodDark, from: base - s * 0.25, to: base)
        segment(x, base - s * 0.25, x, base - s * 1.1, BookInk.woodDark, s * 0.03)
        let sail = path { p in
            move(&p, x - s * 0.45 * a, base - s); quad(&p, x, base - s * 0.95, x + s * 0.45 * a, base - s)
            quad(&p, x + s * 0.55 * a, base - s * 0.6, x + s * 0.45 * a, base - s * 0.35); line(&p, x - s * 0.45 * a, base - s * 0.35)
            quad(&p, x - s * 0.35 * a, base - s * 0.6, x - s * 0.45 * a, base - s); p.closeSubpath()
        }
        fill(sail, top: BookInk.c(0xFFFBF3DF), bottom: BookInk.c(0xFFE2CFA6), from: base - s, to: base - s * 0.35)
        segment(x - s * 0.45 * a, base - s * 0.68, x + s * 0.5 * a, base - s * 0.68, BookInk.c(0xFFC0392B).opacity(0.7), s * 0.04)
        poly([(x, base - s * 1.1), (x + s * 0.2 * a, base - s * 1.05), (x, base - s * 1.0)], BookInk.c(0xFFC0392B))
        for i in 0..<3 { segment(x - s * (0.5 - CGFloat(i) * 0.3) * a, base - s * 0.12, x - s * (0.4 - CGFloat(i) * 0.3) * a, base - s * 0.12, Color.white.opacity(0.4), s * 0.02) }
    }

    private func letter(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        // The letter, folded and sealed with red wax, and the reed pen beside it.
        let a = h / w
        oval(x, y + s * 0.5, s * 1.0 * a * w / h, s * 0.08, Color.black.opacity(0.2))
        rect(x - s * 0.9 * a, y - s * 0.45, s * 1.8 * a, s * 0.9, BookInk.parchment, corner: s * 0.04)
        poly([(x - s * 0.9 * a, y - s * 0.45), (x, y + s * 0.1), (x + s * 0.9 * a, y - s * 0.45)], BookInk.parchmentShade)
        circle(x, y + s * 0.06, s * 0.16, BookInk.c(0xFFB0302A))
        circle(x, y + s * 0.06, s * 0.09, BookInk.c(0xFFD0503A))
        segment(x + s * 0.7 * a, y + s * 0.4, x + s * 1.4 * a, y - s * 0.7, BookInk.c(0xFFCDB37A), s * 0.06)
        segment(x + s * 1.3 * a, y - s * 0.55, x + s * 1.4 * a, y - s * 0.7, BookInk.ink, s * 0.06)
    }

    private func columns(_ x: CGFloat, _ base: CGFloat, _ s: CGFloat) {
        let a = h / w
        rect(x - s * 0.9 * a, base - s * 0.08, s * 1.8 * a, s * 0.08, BookInk.stone)
        poly([(x - s * 0.95 * a, base - s * 0.78), (x, base - s), (x + s * 0.95 * a, base - s * 0.78)], BookInk.c(0xFFEADDBE))
        rect(x - s * 0.95 * a, base - s * 0.78, s * 1.9 * a, s * 0.08, BookInk.stoneShade)
        for i in 0..<4 {
            let cx = x - s * 0.7 * a + CGFloat(i) * s * 0.47 * a
            rect(cx - s * 0.07 * a, base - s * 0.7, s * 0.14 * a, s * 0.62, BookInk.c(0xFFF3E8CF))
            rect(cx + s * 0.03 * a, base - s * 0.7, s * 0.04 * a, s * 0.62, Color.black.opacity(0.08))
        }
    }

    private func veil() {
        // The veil of the Holy of Holies, blue, purple and scarlet (Hebrews 9:3; Exodus 26:31).
        let colors: [UInt32] = [0xFF2E4E8A, 0xFF6B3A7A, 0xFFA8302A, 0xFF6B3A7A, 0xFF2E4E8A]
        for (i, c) in colors.enumerated() {
            let x = 0.1 + CGFloat(i) * 0.16
            fill(path { p in move(&p, x, 0.08); line(&p, x + 0.16, 0.08); quad(&p, x + 0.13, 0.5, x + 0.16, 0.9); line(&p, x, 0.9); quad(&p, x + 0.03, 0.5, x, 0.08); p.closeSubpath() },
                 BookInk.c(c).opacity(0.85))
        }
        rect(0.08, 0.06, 0.84, 0.035, BookInk.gold)
        fill(path { p in move(&p, 0.5, 0.08); line(&p, 0.54, 0.9); line(&p, 0.46, 0.9); p.closeSubpath() }, BookInk.goldLight.opacity(0.7))
    }

    private func censer() {
        // The golden censer of the high priest (Hebrews 9:4).
        for d: CGFloat in [-1, 1] { segment(0.5, 0.36, 0.5 + d * 0.06, 0.66, BookInk.gold, 0.006) }
        segment(0.5, 0.2, 0.5, 0.36, BookInk.gold, 0.006)
        let bowl = path { p in move(&p, 0.42, 0.66); quad(&p, 0.5, 0.86, 0.58, 0.66); p.closeSubpath() }
        fill(bowl, top: BookInk.goldLight, bottom: BookInk.goldDeep, from: 0.66, to: 0.8)
        poly([(0.43, 0.66), (0.5, 0.58), (0.57, 0.66)], BookInk.gold)
        for i in 0..<2 { stroke(path { p in move(&p, 0.5, 0.6); quad(&p, 0.42 + CGFloat(i) * 0.16, 0.48, 0.5, 0.36) }, Color.white.opacity(0.45), 0.012) }
        glow(0.5, 0.7, 0.12, BookInk.flame.opacity(0.5))
    }

    private func heavenlyCity() {
        // The holy city, new Jerusalem, coming down from God out of heaven, of pure gold (Revelation 21).
        for (x, y, r) in [(0.18, 0.84, 0.12), (0.36, 0.9, 0.12), (0.64, 0.9, 0.12), (0.82, 0.84, 0.12)] as [(CGFloat, CGFloat, CGFloat)] {
            circle(x, y, r, Color.white.opacity(0.85))
        }
        let a = h / w
        rect(0.5 - 0.36 * a, 0.42, 0.72 * a, 0.4, BookInk.gold)
        rect(0.5 - 0.36 * a, 0.42, 0.72 * a, 0.04, BookInk.goldLight)
        for i in 0..<5 { rect(0.5 - 0.36 * a + CGFloat(i) * 0.16 * a, 0.36, 0.08 * a, 0.06, BookInk.gold) }
        for d: CGFloat in [-1, 0, 1] {
            let gx = 0.5 + d * 0.22 * a
            let gate = path { p in move(&p, gx - 0.05 * a, 0.82); line(&p, gx - 0.05 * a, 0.6); quad(&p, gx, 0.5, gx + 0.05 * a, 0.6); line(&p, gx + 0.05 * a, 0.82); p.closeSubpath() }
            fill(gate, BookInk.c(0xFFFFF8DC))
            // Every several gate was of one pearl.
            circle(gx, 0.56, 0.02, Color.white)
        }
        for (x, c) in [(0.4, 0xFF8FD3E8), (0.6, 0xFFE85A4F), (0.5, 0xFF6CC070)] as [(CGFloat, UInt32)] { circle(x, 0.48, 0.015, BookInk.c(c)) }
        rect(0.5 - 0.03 * a, 0.2, 0.06 * a, 0.16, BookInk.gold)
        circle(0.5, 0.2, 0.04, BookInk.goldLight)
        circle(0.86, 0.66, 0.12, Color.white.opacity(0.8)); circle(0.12, 0.66, 0.12, Color.white.opacity(0.8))
    }
}
