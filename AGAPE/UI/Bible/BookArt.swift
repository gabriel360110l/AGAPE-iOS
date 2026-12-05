import SwiftUI

// The painted pictures behind the books on the Bible tab's grid (BookArt.kt, Android #256). Every book of the canon, the
// deuterocanonical books included, has its own small scene, painted in warm colours like an icon or the pictures of a
// children's Bible: Eden for Genesis, the parted sea for Exodus, the menorah in the tabernacle for Leviticus, and so on
// to the heavenly Jerusalem of Revelation. They are drawn in vector, so they stay sharp at any size and weigh nothing
// in the app. At night every scene turns to dusk (lights keep their glow), so the grid never glares in dark mode. The
// pictures are decoration only: the card itself names the book for VoiceOver.
//
// Each scene is drawn on a canvas 100 units wide; the height follows the card (about 85 units for a book card). The
// main sign of a scene sits in the upper half, because the book's name and chapter count lie over the lower part.
// This file is a line-by-line port of the Android painter, so both apps paint the same scenes.

/** 0xAARRGGBB as a colour of the painter. */
private func C(_ argb: UInt32) -> GameRGB { GameRGB(argb: argb) }

private func lerp(_ a: GameRGB, _ b: GameRGB, _ t: CGFloat) -> GameRGB { a.lerp(b, Double(t)) }

private extension GameRGB {
    func alpha(_ v: CGFloat) -> GameRGB { var c = self; c.a = Double(v); return c }
}

private extension CGFloat {
    /** Kotlin's toInt(), kept as a number of the painter. */
    var cfInt: CGFloat { rounded(.towardZero) }
}

private func % (a: CGFloat, b: CGFloat) -> CGFloat { a.truncatingRemainder(dividingBy: b) }

private extension Array {
    subscript(i: CGFloat) -> Element { self[Int(i)] }
}

/** Kotlin's forEachIndexed, with the index as a number of the painter. */
private func indexed<T>(_ a: [T]) -> [(CGFloat, T)] { a.enumerated().map { (CGFloat($0.offset), $0.element) } }

/** Kotlin's `a..b`, as numbers of the painter. */
private func cfRange(_ a: CGFloat, _ b: CGFloat) -> [CGFloat] { a <= b ? Array(stride(from: a, through: b, by: 1)) : [] }

/** Kotlin's `a until b` and `repeat(n)`. */
private func cfUntil(_ a: CGFloat, _ b: CGFloat) -> [CGFloat] { a < b ? Array(stride(from: a, to: b, by: 1)) : [] }
private func cfUntil(_ a: CGFloat, _ b: Int) -> [CGFloat] { cfUntil(a, CGFloat(b)) }

/**
 * Kotlin's `Random(seed)` (XorWow), number for number, so the stars and flowers fall where they fall on Android.
 */
final class KRandom {
    private var x: Int32, y: Int32, z: Int32, w: Int32, v: Int32, addend: Int32

    init(_ seed: Int) {
        let s1 = Int32(truncatingIfNeeded: seed)
        let s2 = s1 >> 31
        x = s1; y = s2; z = 0; w = 0; v = ~s1
        addend = (s1 << 10) ^ Int32(bitPattern: UInt32(bitPattern: s2) >> 4)
        for _ in 0..<64 { _ = nextInt() }
    }

    convenience init(_ seed: CGFloat) { self.init(Int(seed)) }

    func nextInt() -> Int32 {
        var t = x
        t ^= Int32(bitPattern: UInt32(bitPattern: t) >> 2)
        x = y; y = z; z = w
        let v0 = v
        w = v0
        t = (t ^ (t << 1)) ^ v0 ^ (v0 << 4)
        v = t
        addend = addend &+ 362437
        return t &+ addend
    }

    func nextBits(_ bitCount: Int) -> Int32 {
        let u = UInt32(bitPattern: nextInt()) >> UInt32(32 - bitCount)
        return Int32(bitPattern: u) & (Int32(-bitCount) >> 31)
    }

    func nextFloat() -> CGFloat { CGFloat(Float(nextBits(24)) / Float(1 << 24)) }

    /** A whole number from 0 up to, not including, `until`. */
    func nextInt(_ until: Int) -> Int {
        let n = Int32(until)
        precondition(n > 0)
        if n & -n == n {
            return Int(nextBits(31 - n.leadingZeroBitCount))
        }
        var bits: Int32, value: Int32
        repeat {
            bits = Int32(bitPattern: UInt32(bitPattern: nextInt()) >> 1)
            value = bits % n
        } while bits &- value &+ (n - 1) < 0
        return Int(value)
    }
}

private let Dusk = C(0xFF0D1222)

/** How far, in scene units, every scene is lifted on the card. */
let bookSceneLift: CGFloat = 10

private enum P {
    static let gold = C(GameColors.ARGB.gold)
    static let goldLight = C(GameColors.ARGB.goldLight)
    static let goldDeep = C(GameColors.ARGB.goldDeep)
    static let flame = C(0xFFE8A85A)
    static let flameCore = C(0xFFFFF1B8)
    static let fire = C(0xFFB5652E)
    static let wood = C(0xFF8B5A2B)
    static let woodDark = C(0xFF5E3A1A)
    static let stone = C(0xFFE3D3B0)
    static let stoneShade = C(0xFFBFA77E)
    static let stoneDark = C(0xFF8E7A58)
    static let leaf = C(0xFF4E8F43)
    static let leafLight = C(0xFF79B45E)
    static let leafDark = C(0xFF2F6B34)
    static let olive = C(0xFF7D8F4C)
    static let parchment = C(GameColors.ARGB.parchment)
    static let parchmentShade = C(GameColors.ARGB.parchmentShade)
    static let crimson = C(GameColors.ARGB.crimson)
    static let royal = C(0xFF4B3A8C)
    static let lapis = C(0xFF2D4F9E)
    static let sea = C(0xFF2F7DBF)
    static let seaDeep = C(0xFF1F4F86)
    static let foam = C(0xFFE8F4FB)
    static let white = C(0xFFFFFDF7)
    static let ink = C(GameColors.ARGB.sepiaInk)
    static let star = C(0xFFFFF4C2)
    static let sand = C(0xFFF0C978)
    static let sandDeep = C(0xFFCF9845)
    static let wheat = C(0xFFE8B850)
    static let grape = C(0xFF6B3A7A)
    static let pome = C(GameColors.ARGB.crimson)
    static let iron = C(0xFF5B5F6B)
    static let cloud = C(0xFFFFFBF2)
    static let wool = C(0xFFF7F1E3)
}

/** The light of a scene: the colours of its sky from the top down to the horizon. */
private enum Sky {
    case DAY, DAWN, SUNSET, NIGHT, DESERT, GOLD, STORM, EMBER, ROSE, TEAL

    var top: GameRGB {
        switch self {
        case .DAY: return C(0xFFA7BFC8)
        case .DAWN: return C(0xFF6F8CC9)
        case .SUNSET: return C(0xFF5B4A8E)
        case .NIGHT: return C(0xFF141B3F)
        case .DESERT: return C(0xFFE9B56E)
        case .GOLD: return C(0xFFC99332)
        case .STORM: return C(0xFF4B5670)
        case .EMBER: return C(0xFF5C2E2A)
        case .ROSE: return C(0xFFD9BFB4)
        case .TEAL: return C(0xFF3C7F9A)
        }
    }

    var low: GameRGB {
        switch self {
        case .DAY: return C(0xFFF4E9D0)
        case .DAWN: return C(0xFFFFCF94)
        case .SUNSET: return C(0xFFFFA866)
        case .NIGHT: return C(0xFF3D4380)
        case .DESERT: return C(0xFFFFF0CC)
        case .GOLD: return C(0xFFF6D98A)
        case .STORM: return C(0xFFC9B48F)
        case .EMBER: return C(0xFFC98A5E)
        case .ROSE: return C(0xFFF4E9D0)
        case .TEAL: return C(0xFFF7E3B5)
        }
    }
}

/** A small painter over one card: 100 units wide, `h` units high, with the dusk of night mode built in. */
private final class Art {
    private(set) var ctx: GraphicsContext
    let night: Bool
    let k: CGFloat
    let h: CGFloat

    init(_ ctx: GraphicsContext, size: CGSize, night: Bool, lift: CGFloat = 0) {
        self.ctx = ctx
        self.night = night
        k = size.width / 100
        h = size.height / k + lift
    }

    func o(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }

    /** A colour of the landscape, as an earth pigment (`iconTone`); deep dusk at night. */
    fileprivate func d(_ c: GameRGB) -> GameRGB { iconTone(night ? lerp(c, Dusk, 0.5) : c) }

    /** A colour that gives light (gold, fire, stars), as an earth pigment; it stays light at night. */
    fileprivate func g(_ c: GameRGB) -> GameRGB { iconTone(night ? lerp(c, Dusk, 0.1) : c) }

    func path(_ block: (Pb) -> Void) -> Path { let b = Pb(k); block(b); return b.path }
    func fill(_ p: Path, _ c: GameRGB) { ctx.fill(p, with: .color(c.color)) }
    func stroke(_ p: Path, _ c: GameRGB, _ w: CGFloat) {
        ctx.stroke(p, with: .color(c.color), style: StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round))
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB) {
        fill(Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k)), c)
    }
    func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB, _ w: CGFloat) {
        ctx.stroke(Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k)),
                   with: .color(c.color), style: StrokeStyle(lineWidth: w * k))
    }
    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ hh: CGFloat, _ c: GameRGB) {
        fill(Path(ellipseIn: CGRect(x: (x - w / 2) * k, y: (y - hh / 2) * k, width: w * k, height: hh * k)), c)
    }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ hh: CGFloat, _ c: GameRGB, _ r: CGFloat = 0) {
        let box = CGRect(x: x * k, y: y * k, width: w * k, height: hh * k)
        fill(r > 0 ? Path(roundedRect: box, cornerRadius: r * k) : Path(box), c)
    }
    func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ c: GameRGB, _ w: CGFloat) {
        var p = Path()
        p.move(to: o(x1, y1)); p.addLine(to: o(x2, y2))
        ctx.stroke(p, with: .color(c.color), style: StrokeStyle(lineWidth: w * k, lineCap: .round))
    }
    /** An open arc as Compose draws it: from `start` degrees (0 at three o'clock), `sweep` degrees clockwise. */
    func arc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ start: CGFloat, _ sweep: CGFloat, _ c: GameRGB, _ w: CGFloat) {
        var p = Path()
        let steps = max(8, Int(abs(sweep) / 6))
        for i in 0...steps {
            let a = (start + sweep * CGFloat(i) / CGFloat(steps)) * .pi / 180
            let pt = o(x + cos(a) * r, y + sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        ctx.stroke(p, with: .color(c.color), style: StrokeStyle(lineWidth: w * k, lineCap: .round))
    }

    /** A closed polygon through the given x, y pairs. */
    func poly(_ c: GameRGB, _ xy: CGFloat...) {
        fill(path { pb in
            pb.m(xy[0], xy[1])
            var i = 2
            while i < xy.count { pb.l(xy[i], xy[i + 1]); i += 2 }
            pb.z()
        }, c)
    }

    /** Draws `block` moved to `x`, `y`, scaled by `s` and turned by `deg` degrees about that point. */
    func at(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat = 1, _ deg: CGFloat = 0, _ block: () -> Void) {
        let saved = ctx
        ctx.translateBy(x: x * k, y: y * k)
        ctx.rotate(by: .degrees(Double(deg)))
        ctx.scaleBy(x: s, y: s)
        block()
        ctx = saved
    }

    /** Draws `block` stretched by `sx`, `sy` about the current origin (a negative `sx` mirrors it). */
    func scaled(_ sx: CGFloat, _ sy: CGFloat, _ block: () -> Void) {
        let saved = ctx
        ctx.scaleBy(x: sx, y: sy)
        block()
        ctx = saved
    }

    /** The outline of an oval whose box starts at `x`, `y` (its top left corner). */
    func ovalStroke(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ hh: CGFloat, _ c: GameRGB, _ sw: CGFloat) {
        ctx.stroke(Path(ellipseIn: CGRect(x: x * k, y: y * k, width: w * k, height: hh * k)),
                   with: .color(c.color), style: StrokeStyle(lineWidth: sw * k))
    }

    /** Moves everything after it by `dy` scene units. */
    func lift(_ dy: CGFloat) { ctx.translateBy(x: 0, y: -dy * k) }
}

/** Builds a path in the units of an `Art`. */
private final class Pb {
    private(set) var path = Path()
    private let k: CGFloat
    private var lx: CGFloat = 0
    private var ly: CGFloat = 0

    init(_ k: CGFloat) { self.k = k }

    func m(_ x: CGFloat, _ y: CGFloat) { path.move(to: CGPoint(x: x * k, y: y * k)); lx = x; ly = y }
    func l(_ x: CGFloat, _ y: CGFloat) { path.addLine(to: CGPoint(x: x * k, y: y * k)); lx = x; ly = y }
    func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        path.addCurve(to: CGPoint(x: x * k, y: y * k), control1: CGPoint(x: x1 * k, y: y1 * k),
                      control2: CGPoint(x: x2 * k, y: y2 * k))
        lx = x; ly = y
    }
    /** A quadratic curve, written as the cubic it equals. */
    func q(_ x1: CGFloat, _ y1: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        c(lx + 2 / 3 * (x1 - lx), ly + 2 / 3 * (y1 - ly), x + 2 / 3 * (x1 - x), y + 2 / 3 * (y1 - y), x, y)
    }
    func z() { path.closeSubpath() }
}

enum BookArtPainter {
    /**
     * Paints the picture of `book` over the whole canvas, in dusk when `night`. The scenes are painted on a canvas a
     * little taller than the card and lifted, so their main sign sits in the open upper part of the card and their
     * ground still runs down behind the book's name.
     */
    static func paint(_ book: String, night: Bool, in ctx: GraphicsContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let a = Art(ctx, size: size, night: night, lift: bookSceneLift)
        a.lift(bookSceneLift)
        if !a.paintScene(book) {
            // A fallback for a book without its own scene: an open scroll in golden light.
            a.sky(.GOLD)
            a.at(50, 38, 1.6) { a.scroll() }
        }
    }
}

private extension Art {
// ---------------------------------------------------------------------------------------------------------------
    // The landscape: sky, light, hills, water.
    
    /** The sky: one flat colour between its zenith and its horizon, then a lighter band above the land. */
        func sky(_ s: Sky) {
        rect(0, 0, 100, h, d(lerp(s.top, s.low, 0.35)))
        rect(0, 30, 100, h - 30, d(lerp(s.top, s.low, 0.75)))
    }
    
    /** The sun, the moon or a light from heaven: a plain disc, as on an icon. */
        func sun(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB = P.goldLight) { circle(x, y, r, g(c)) }
    
        func stars(_ n: CGFloat, _ seed: CGFloat, _ maxY: CGFloat, _ c: GameRGB = P.star) {
        let r = KRandom(seed * 31 + 7)
        for _ in cfUntil(0, n) {
            let big = r.nextFloat() < 0.12
            let x = r.nextFloat() * 100
            let y = r.nextFloat() * maxY
            let col = g(c).alpha(0.45 + r.nextFloat() * 0.55)
            if big { sparkle(x, y, 1.8, col) } else { circle(x, y, 0.25 + r.nextFloat() * 0.45, col) }
        }
    }
    
    /** A four-pointed star with long rays. */
        func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB) { fill(path { pb in
        let i = r * 0.2
        pb.m(x, y - r); pb.q(x + i, y - i, x + r, y); pb.q(x + i, y + i, x, y + r); pb.q(x - i, y + i, x - r, y); pb.q(x - i, y - i, x, y - r); pb.z()
    }, c) }
    
    /** An eight-pointed star, as in the icons of the Mother of God. */
        func star8(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB) {
        sparkle(x, y, r, c)
        at(x, y, 1, 45) { sparkle(0, 0, r * 0.62, c) }
    }
    
    /** Rolling hills from [base] down to the bottom of the card. */
        func hills(_ base: CGFloat, _ amp: CGFloat, _ phase: CGFloat, _ c: GameRGB, _ freq: CGFloat = 1) { fill(path { pb in
        pb.m(0, h)
        var x: CGFloat = 0
        while (x <= 100) {
            let w1: CGFloat = 0.6 * sin((x / 100 * 2.2 * freq + phase) * CGFloat.pi)
            let w2: CGFloat = 0.4 * sin((x / 100 * 5.1 * freq + phase * 1.7) * CGFloat.pi)
            pb.l(x, base - amp * (w1 + w2))
            x += 4
        }
        pb.l(100, h); pb.z()
    }, d(c)) }
    
    /** The ground from [base] down, flat, with a darker strip of [c2] near the foot of the card. */
        func ground(_ base: CGFloat, _ c: GameRGB, _ c2: GameRGB) {
        rect(0, base, 100, h - base, d(c))
        rect(0, max(base, h - 10), 100, 10, d(lerp(c, c2, 0.5)))
    }
    
        func sea(_ top: CGFloat, _ c: GameRGB = P.sea, _ deep: GameRGB = P.seaDeep) {
        ground(top, c, deep)
        let crest = g(P.foam).alpha(0.45)
        var y = top + 3
        var row: CGFloat = 0
        while (y < h) {
            var x = (row % 2) * 7 - 4
            while (x < 104) { arc(x, y + 1.6, 3.2, 200, 140, crest, 0.45); x += 14 }
            y += 4.5; row += 1
        }
    }
    
        func cloud(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: GameRGB = P.cloud) {
        let col = d(c)
        circle(x - r * 1.1, y + r * 0.3, r * 0.75, col)
        circle(x + r * 1.1, y + r * 0.35, r * 0.7, col)
        circle(x, y, r, col)
        rect(x - r * 1.8, y + r * 0.3, r * 3.6, r * 0.75, col, r * 0.35)
    }
    
        func mountain(_ peakX: CGFloat, _ peakY: CGFloat, _ halfWidth: CGFloat, _ base: CGFloat, _ c: GameRGB, _ snow: GameRGB? = nil) {
        poly(d(c), peakX - halfWidth, base, peakX - halfWidth * 0.35, peakY + (base - peakY) * 0.35, peakX, peakY, peakX + halfWidth * 0.4, peakY + (base - peakY) * 0.3, peakX + halfWidth, base)
        if let snow { poly(d(snow), peakX - halfWidth * 0.17, peakY + (base - peakY) * 0.17, peakX, peakY, peakX + halfWidth * 0.2, peakY + (base - peakY) * 0.2, peakX + 1, peakY + (base - peakY) * 0.24) }
    }
    
    // ---------------------------------------------------------------------------------------------------------------
    // Signs and landmarks. Each one is drawn about its foot at 0, 0, roughly 30 units high; place it with [Art.at].
    
        func tree(_ leaf: GameRGB = P.leaf, _ fruit: GameRGB? = nil) {
        fill(path { pb in pb.m(-2, 0); pb.c(-1.5, -8, -2, -14, -4, -18); pb.l(4, -18); pb.c(2, -14, 1.5, -8, 2, 0); pb.z() }, d(P.wood))
        circle(-7, -22, 8, d(leaf)); circle(7, -22, 8, d(leaf)); circle(0, -29, 10, d(leaf))
        circle(-3, -32, 4.5, d(P.leafLight).alpha(0.55))
        if let f = fruit { for (fx, fy) in ([(-8, -20), (6, -25), (0, -34), (9, -18), (-4, -26), (3, -19)] as [(CGFloat, CGFloat)]) { circle(fx, fy, 1.6, g(f)) } }
    }
    
        func palm() {
        stroke(path { pb in pb.m(0, 0); pb.c(1, -10, 3, -20, 1, -28) }, d(P.wood), 2)
        let leaf = d(P.leaf)
        for a in ([-150, -120, -60, -30, 10, 170] as [CGFloat]) {
            at(1, -28, 1, a) { fill(path { pb in pb.m(0, 0); pb.q(6, -4, 13, 1); pb.q(6, -1, 0, 0); pb.z() }, leaf) }
        }
    }
    
        func olive() {
        fill(path { pb in pb.m(-1.5, 0); pb.c(-3, -6, 1, -9, -1, -14); pb.l(2, -14); pb.c(3, -9, 0, -6, 1.5, 0); pb.z() }, d(P.woodDark))
        oval(-5, -17, 12, 8, d(P.olive)); oval(5, -18, 12, 8, d(P.olive)); oval(0, -22, 13, 8, d(lerp(P.olive, P.leafLight, 0.3)))
    }
    
        func cypress(_ c: GameRGB = P.leafDark) {
        rect(-0.8, -3, 1.6, 3, d(P.woodDark))
        fill(path { pb in pb.m(0, -30); pb.c(5, -20, 5, -8, 0, -2); pb.c(-5, -8, -5, -20, 0, -30); pb.z() }, d(c))
    }
    
        func cedar() {
        rect(-1.2, -6, 2.4, 6, d(P.woodDark))
        for (y, w) in ([(-6, 14), (-13, 11), (-20, 8), (-26, 5)] as [(CGFloat, CGFloat)]) {
            fill(path { pb in pb.m(-w, y); pb.q(0, y - 7, w, y); pb.q(0, y - 2, -w, y); pb.z() }, d(P.leafDark))
        }
    }
    
        func flowers(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat, _ seed: CGFloat, _ colors: [GameRGB]) {
        let r = KRandom(seed)
        for _ in cfUntil(0, ((x1 - x0) / 3).cfInt) {
            let x = x0 + r.nextFloat() * (x1 - x0)
            let yy = y + r.nextFloat() * 6
            circle(x, yy, 0.9, g(colors[r.nextInt(colors.count)]))
        }
    }
    
        func lily() {
        stroke(path { pb in pb.m(0, 0); pb.c(0, -8, 1, -14, 0, -20) }, d(P.leaf), 0.9)
        fill(path { pb in pb.m(0, -4); pb.q(-5, -8, -3, -12); pb.q(-1, -7, 0, -4); pb.z() }, d(P.leaf))
        let w = g(P.white)
        fill(path { pb in pb.m(0, -20); pb.q(-4, -24, -3, -30); pb.q(-1, -25, 0, -20); pb.z() }, w)
        fill(path { pb in pb.m(0, -20); pb.q(4, -24, 3, -30); pb.q(1, -25, 0, -20); pb.z() }, w)
        fill(path { pb in pb.m(0, -20); pb.q(-1.6, -26, 0, -32); pb.q(1.6, -26, 0, -20); pb.z() }, lerp(w, P.parchmentShade, 0.25))
        circle(0, -23, 0.8, g(P.gold))
    }
    
        func sheaf() {
        let stalk = g(P.wheat)
        for i in cfRange(-4, 4) { line(i * 0.6, 0, i * 1.6, -18, stalk, 0.7) }
        for i in cfRange(-4, 4) { oval(i * 1.6, -19.5, 1.8, 4.5, g(lerp(P.wheat, P.goldDeep, 0.2))) }
        rect(-3, -9, 6, 1.6, d(P.goldDeep))
    }
    
        func sheep(_ face: Bool = true) {
        let wool = d(P.wool)
        line(-3.5, 0, -3.5, -3, d(P.ink), 0.9); line(3, 0, 3, -3, d(P.ink), 0.9)
        oval(0, -5, 10, 6.5, wool); circle(-3, -7.5, 2.6, wool); circle(1.5, -8, 2.8, wool)
        if face { oval(5.6, -6.2, 3.2, 3.8, d(P.ink)) }
    }
    
        func tent(_ c: GameRGB = P.parchment, _ stripe: GameRGB = P.crimson) {
        poly(d(c), -9, 0, 0, -11, 9, 0)
        poly(d(stripe).alpha(0.7), -4.5, -5.5, 0, -11, 4.5, -5.5, 3, -5.5, 0, -9, -3, -5.5)
        poly(d(P.woodDark), -2, 0, 0, -5, 2, 0)
    }
    
        func lamp(_ flame: Bool = true) {
        fill(path { pb in pb.m(-6, -2); pb.q(-6, -6, 0, -6); pb.l(7, -6); pb.q(9, -5.5, 8, -4); pb.q(3, -1, 0, 0); pb.q(-6, 0, -6, -2); pb.z() }, d(lerp(P.wood, P.sandDeep, 0.4)))
        arc(-6.5, -3.5, 2, 90, 180, d(P.woodDark), 0.8)
        if flame {
            fill(path { pb in pb.m(7, -6); pb.q(9.5, -9, 7.5, -13); pb.q(5.5, -9, 7, -6); pb.z() }, g(P.flame))
            fill(path { pb in pb.m(7.2, -6.5); pb.q(8.4, -8.5, 7.5, -10.5); pb.q(6.4, -8.5, 7.2, -6.5); pb.z() }, g(P.flameCore))
        }
    }
    
        func flame(_ s: CGFloat = 1) {
        fill(path { pb in pb.m(0, 0); pb.c(-5 * s, -2 * s, -4 * s, -9 * s, 0, -14 * s); pb.c(1 * s, -9 * s, 5 * s, -7 * s, 4 * s, -2 * s); pb.q(2 * s, 0, 0, 0); pb.z() }, g(P.flame))
        fill(path { pb in pb.m(0, 0); pb.c(-2.5 * s, -1.5 * s, -2 * s, -5 * s, 0.5 * s, -8 * s); pb.c(1 * s, -5 * s, 3 * s, -4 * s, 2 * s, -1 * s); pb.q(1 * s, 0, 0, 0); pb.z() }, g(P.flameCore))
    }
    
        func scroll(_ open: Bool = true) {
        if open {
            fill(path { pb in pb.m(-12, -8); pb.q(0, -10, 12, -8); pb.l(12, 2); pb.q(0, 0, -12, 2); pb.z() }, d(P.parchment))
            for i in cfRange(0, 3) { line(-9, -5 + i * 2, 9, -5 + i * 2, d(P.parchmentShade), 0.5) }
            rect(-14, -10, 3, 13, d(P.parchmentShade), 1.5); rect(11, -10, 3, 13, d(P.parchmentShade), 1.5)
            rect(-13.2, -11.5, 1.4, 16, d(P.wood), 0.7); rect(11.8, -11.5, 1.4, 16, d(P.wood), 0.7)
        } else {
            rect(-10, -4, 20, 6, d(P.parchment), 3)
            circle(10, -1, 3, d(P.parchmentShade)); circle(10, -1, 1.2, d(P.wood))
            rect(-1, -4, 2, 6, d(P.crimson)); circle(0, 2.5, 1.6, d(P.crimson))
        }
    }
    
        func crown(_ c: GameRGB = P.gold) {
        fill(path { pb in pb.m(-10, 0); pb.l(-12, -12); pb.l(-6, -6); pb.l(0, -15); pb.l(6, -6); pb.l(12, -12); pb.l(10, 0); pb.z() }, g(c))
        rect(-10.5, -2.5, 21, 3, g(P.goldDeep), 1)
        circle(-12, -12.5, 1.3, g(P.goldLight)); circle(0, -15.5, 1.5, g(P.goldLight)); circle(12, -12.5, 1.3, g(P.goldLight))
        circle(-5, -1, 1, g(P.crimson)); circle(0, -1, 1, g(P.lapis)); circle(5, -1, 1, g(P.crimson))
    }
    
        func harp() {
        let gold = g(P.gold)
        stroke(path { pb in pb.m(-8, 0); pb.c(-12, -10, -10, -22, -4, -26); pb.c(2, -28, 8, -24, 8, -18) }, gold, 2.2)
        line(-8, 0, 8, -18, gold, 2)
        rect(-10, -1, 6, 2, g(P.goldDeep), 1)
        for i in cfRange(0, 5) {
            let t = i / 5
            line(-8.5 + t * 13, -1.5 - t * 15, -8.5 + t * 13, -1.5 - t * 15 - (13 + 9 * sin(t * CGFloat.pi)) * (1 - t * 0.3), g(P.goldLight).alpha(0.85), 0.35)
        }
    }
    
        func temple(_ gold: GameRGB = P.gold, _ wide: CGFloat = 1) {
        let stone = d(P.stone)
        rect(-18 * wide, -3, 36 * wide, 3, d(P.stoneShade))
        rect(-15 * wide, -20, 30 * wide, 17, stone)
        rect(-5, -14, 10, 11, d(P.woodDark), 4)
        poly(g(gold), -17 * wide, -20, 0, -29, 17 * wide, -20)
        poly(g(P.goldLight).alpha(0.5), -11 * wide, -21.5, 0, -27, 11 * wide, -21.5)
        for i in ([-12, -8, 8, 12] as [CGFloat]) { rect(i * wide - 1, -19, 2, 16, d(P.stoneShade)) }
        rect(-15 * wide, -21, 30 * wide, 1.5, g(P.goldDeep))
    }
    
        func wall(_ x0: CGFloat, _ x1: CGFloat, _ base: CGFloat, _ top: CGFloat, _ c: GameRGB = P.stone, _ broken: Bool = false) {
        let col = d(c)
        rect(x0, top, x1 - x0, base - top, col)
        var x = x0
        var i: CGFloat = 0
        while (x < x1 - 1) {
            if !broken || i % 3 != 1 { rect(x, top - 3, 2.6, 3, col) }
            x += 5; i += 1
        }
        let joint = d(P.stoneShade)
        var y = top + 3
        var row: CGFloat = 0
        while (y < base) {
            line(x0, y, x1, y, joint, 0.35)
            var jx = x0 + ((row % 2 == 0) ? 2 : 5)
            while (jx < x1) { line(jx, y - 3, jx, y, joint, 0.35); jx += 6 }
            y += 3; row += 1
        }
    }
    
        func tower(_ c: GameRGB = P.stone, _ w: CGFloat = 8, _ hh: CGFloat = 22) {
        rect(-w / 2, -hh, w, hh, d(c))
        for i in cfRange(0, 2) { rect(-w / 2 + i * w / 2.5, -hh - 2.5, w / 5, 2.5, d(c)) }
        rect(-1, -hh * 0.7, 2, 3.5, d(P.woodDark), 1)
    }
    
        func city(_ x0: CGFloat, _ x1: CGFloat, _ base: CGFloat, _ c: GameRGB = P.stone, _ lights: Bool = false, _ seed: CGFloat = 3) {
        let r = KRandom(seed)
        var x = x0
        while (x < x1) {
            let w = 5 + r.nextFloat() * 5
            let hh = 5 + r.nextFloat() * 9
            rect(x, base - hh, w, hh, d(lerp(c, P.stoneShade, r.nextFloat() * 0.5)))
            if r.nextFloat() < 0.35 { circle(x + w / 2, base - hh, w / 2.2, d(lerp(c, P.stoneShade, 0.3))) }
            if lights && r.nextFloat() < 0.7 { rect(x + w * 0.4, base - hh * 0.6, 1.2, 1.6, g(P.flame)) }
            x += w - 0.5
        }
    }
    
        func menorah(_ c: GameRGB = P.gold) {
        let gold = g(c)
        rect(-1, -24, 2, 22, gold)
        poly(gold, -6, 0, 0, -4, 6, 0)
        for i in cfRange(1, 3) {
            let r = i * 4.5
            arc(0, -24 + 0, r, 0, 180, gold, 1.6)
        }
        for i in cfRange(-3, 3) {
            let x = i * 4.5
            rect(x - 1.6, -25.5, 3.2, 1.6, g(P.goldDeep), 0.6)
            at(x, -25.5, 0.32) { flame() }
        }
    }
    
        func tablets() {
        let s = d(P.stone)
        fill(path { pb in pb.m(-11, 0); pb.l(-11, -14); pb.q(-11, -20, -5.5, -20); pb.q(0, -20, 0, -14); pb.l(0, 0); pb.z() }, s)
        fill(path { pb in pb.m(1, 0); pb.l(1, -14); pb.q(1, -20, 6.5, -20); pb.q(12, -20, 12, -14); pb.l(12, 0); pb.z() }, s)
        let ink = d(P.stoneDark)
        for i in cfRange(0, 4) { line(-9, -14 + i * 3, -2, -14 + i * 3, ink, 0.6); line(3, -14 + i * 3, 10, -14 + i * 3, ink, 0.6) }
    }
    
        func dove(_ c: GameRGB = P.white) {
        let col = g(c)
        oval(0, 0, 10, 4, col)
        circle(5, -1.2, 2, col)
        poly(g(P.flame), 6.8, -1.3, 8.6, -0.8, 6.8, -0.4)
        fill(path { pb in pb.m(-1, -1); pb.q(-4, -9, -10, -11); pb.q(-5, -5, -4, 0); pb.z() }, col)
        fill(path { pb in pb.m(1, -1); pb.q(1, -9, 6, -12); pb.q(4, -6, 3, -1); pb.z() }, lerp(col, P.parchmentShade, 0.25))
        poly(col, -5, 0, -10, -1, -9, 2)
    }
    
        func fish(_ c: GameRGB = C(0xFF7FA8C9)) {
        let col = d(c)
        oval(0, 0, 12, 5, col)
        poly(col, -5, 0, -10, -3.5, -10, 3.5)
        circle(3.5, -0.6, 0.6, d(P.ink))
        arc(1, 0, 2.5, -60, 120, d(P.foam).alpha(0.6), 0.4)
    }
    
        func wings(_ c: GameRGB = P.white, _ span: CGFloat = 1) {
        let col = g(c)
        let shade = lerp(col, P.goldLight, 0.4)
        for side in ([-1, 1] as [CGFloat]) { scaled(side * span, 1) {
            fill(path { pb in
                pb.m(-1, -2); pb.c(-4, -12, -11, -22, -20, -25)
                pb.q(-17, -19, -18.5, -15); pb.q(-14.5, -14, -15, -10); pb.q(-11, -10, -11, -6); pb.q(-7, -6.5, -6, -2); pb.q(-3, -3, -1, -2); pb.z()
            }, col)
            stroke(path { pb in pb.m(-3, -5); pb.c(-6, -12, -11, -18, -17, -21) }, shade, 0.5)
            stroke(path { pb in pb.m(-5, -4); pb.q(-9, -8, -13, -11) }, shade, 0.4)
        } }
    }
    
    /** A standing angel: robe, wings and a golden halo. */
        func angel(_ robe: GameRGB = P.white, _ cloak: GameRGB = P.crimson) {
        at(0, -15, 0.62) { wings(P.white, 1.15) }
        fill(path { pb in pb.m(-6, 0); pb.q(-4, -10, -3, -18); pb.l(3, -18); pb.q(4, -10, 6, 0); pb.z() }, d(robe))
        fill(path { pb in pb.m(-3, -18); pb.q(-6, -10, -6, 0); pb.l(-2, 0); pb.q(-2, -9, 0, -16); pb.z() }, d(cloak))
        circle(0, -21, 4, g(P.gold)); circle(0, -21, 2.4, d(C(0xFFE6B48C)))
    }
    
        func lion(_ c: GameRGB = C(0xFFD9A04E), _ mane: GameRGB = C(0xFF9C5B2A)) {
        let body = d(c)
        oval(-3, -5, 16, 7, body)
        rect(-10, -4, 2.5, 4, body, 1); rect(-4, -4, 2.5, 4, body, 1); rect(2, -4, 2.5, 4, body, 1)
        stroke(path { pb in pb.m(-11, -5); pb.q(-15, -7, -14, -11) }, body, 1)
        circle(-14, -11.5, 1.2, d(mane))
        circle(6, -9, 5.5, d(mane))
        circle(7, -8.5, 3.4, body)
        circle(8.2, -9.3, 0.45, d(P.ink))
        rect(6.5, -4.5, 2.5, 4.5, body, 1)
    }
    
        func ox(_ c: GameRGB = C(0xFFA0673A)) {
        let body = d(c)
        rect(-11, -11, 17, 8, body, 3.5)
        for it in ([-10, -6, 1, 4] as [CGFloat]) { rect(it, -4, 2, 4, body, 0.8) }
        fill(path { pb in pb.m(5, -11); pb.l(11, -11); pb.l(12, -5); pb.q(9, -3, 7, -5); pb.z() }, body)
        stroke(path { pb in pb.m(6, -11); pb.q(4, -15, 2, -14) }, d(P.parchment), 0.9)
        stroke(path { pb in pb.m(10, -11); pb.q(12, -15, 14, -14) }, d(P.parchment), 0.9)
        circle(9.5, -8.5, 0.45, d(P.ink))
        stroke(path { pb in pb.m(-11, -9); pb.q(-13, -6, -12, -3) }, body, 0.7)
    }
    
        func eagle(_ c: GameRGB = C(0xFF7A4E2A)) {
        let col = d(c)
        fill(path { pb in
            pb.m(0, 0); pb.c(-6, -4, -14, -10, -22, -9); pb.c(-17, -6, -12, -4, -9, -1)
            pb.c(-14, -1, -18, 1, -21, 4); pb.c(-12, 3, -6, 3, -2, 4)
            pb.l(-2, 8); pb.l(2, 8); pb.l(2, 4)
            pb.c(6, 3, 12, 3, 21, 4); pb.c(18, 1, 14, -1, 9, -1)
            pb.c(12, -4, 17, -6, 22, -9); pb.c(14, -10, 6, -4, 0, 0); pb.z()
        }, col)
        circle(0, -2, 2.6, d(lerp(c, P.white, 0.75)))
        poly(g(P.gold), 1.8, -2.2, 4, -1.5, 1.8, -0.8)
        for i in cfRange(0, 3) { line(-9 - i * 3, -4 - i * 1.2, -10 - i * 3, 0, d(lerp(c, P.ink, 0.3)), 0.4); line(9 + i * 3, -4 - i * 1.2, 10 + i * 3, 0, d(lerp(c, P.ink, 0.3)), 0.4) }
    }
    
        func ship(_ sail: GameRGB = P.parchment) {
        fill(path { pb in pb.m(-14, -4); pb.l(14, -4); pb.q(11, 2, 0, 2); pb.q(-11, 2, -14, -4); pb.z() }, d(P.wood))
        line(-13, -3, 13, -3, d(P.woodDark), 0.6)
        line(0, -4, 0, -26, d(P.woodDark), 0.9)
        fill(path { pb in pb.m(-9, -24); pb.q(0, -22, 9, -24); pb.q(10, -14, 9, -7); pb.q(0, -9, -9, -7); pb.q(-10, -14, -9, -24); pb.z() }, d(sail))
        rect(-9, -17, 18, 2, d(P.crimson).alpha(0.7))
        poly(d(P.crimson), 0, -26, 5, -27, 0, -28.5)
    }
    
        func boat() {
        fill(path { pb in pb.m(-10, -3); pb.l(10, -3); pb.q(8, 2, 0, 2); pb.q(-8, 2, -10, -3); pb.z() }, d(P.wood))
        line(0, -3, 0, -16, d(P.woodDark), 0.7)
        poly(d(P.parchment), 0.6, -15, 8, -5, 0.6, -5)
    }
    
        func chalice() {
        let gold = g(P.gold)
        fill(path { pb in pb.m(-7, -18); pb.l(7, -18); pb.q(7, -10, 1.2, -8); pb.l(1.2, -3); pb.l(5, 0); pb.l(-5, 0); pb.l(-1.2, -3); pb.l(-1.2, -8); pb.q(-7, -10, -7, -18); pb.z() }, gold)
        oval(0, -18, 14, 2.4, g(P.goldDeep))
        rect(-6.5, -15, 13, 1, g(P.goldLight).alpha(0.6))
        circle(0, -12, 1, g(P.crimson))
    }
    
        func bread() {
        oval(0, -3, 14, 6, d(C(0xFFC98A45)))
        oval(0, -4, 11, 3.5, d(C(0xFFE0A65C)))
        line(-3, -5, 3, -5, d(P.woodDark), 0.5); line(0, -6.5, 0, -3.5, d(P.woodDark), 0.5)
    }
    
        func jar(_ c: GameRGB = C(0xFFB8673D)) {
        let col = d(c)
        fill(path { pb in pb.m(-3, -18); pb.l(3, -18); pb.l(3, -15); pb.q(9, -12, 7, -5); pb.q(5, 0, 0, 0); pb.q(-5, 0, -7, -5); pb.q(-9, -12, -3, -15); pb.z() }, col)
        rect(-4, -19, 8, 1.8, d(lerp(c, P.ink, 0.25)), 0.8)
        arc(0, -8, 5, 200, 60, d(lerp(c, P.white, 0.35)).alpha(0.6), 0.7)
        stroke(path { pb in pb.m(-5, -9); pb.q(0, -7.5, 5, -9) }, d(lerp(c, P.ink, 0.3)), 0.5)
    }
    
        func shofar() {
        fill(path { pb in pb.m(0, 0); pb.c(4, -2, 10, -8, 9, -16); pb.l(12, -17); pb.c(14, -8, 6, 1, 0, 2); pb.z() }, d(C(0xFFD8B98A)))
        for i in cfRange(1, 4) { line(2 + i * 2, -i * 2.8 + 0.5, 4 + i * 2, -i * 3.2 + 1.5, d(C(0xFFA88456)), 0.4) }
        oval(10.5, -16.5, 3.4, 1.6, d(C(0xFF8A6A3E)))
    }
    
        func shield(_ c: GameRGB = P.crimson) {
        fill(path { pb in pb.m(-8, -18); pb.l(8, -18); pb.q(8, -6, 0, 0); pb.q(-8, -6, -8, -18); pb.z() }, g(P.goldDeep))
        fill(path { pb in pb.m(-6.5, -16.5); pb.l(6.5, -16.5); pb.q(6.5, -6.5, 0, -2); pb.q(-6.5, -6.5, -6.5, -16.5); pb.z() }, d(c))
        rect(-0.8, -15, 1.6, 11, g(P.gold)); rect(-4.5, -12, 9, 1.6, g(P.gold))
    }
    
        func sword() {
        poly(g(C(0xFFDDE3EA)), -0.9, -4, 0, -26, 0.9, -4)
        line(0, -6, 0, -22, g(C(0xFFAAB4C0)), 0.3)
        rect(-4, -4.5, 8, 1.4, g(P.gold), 0.6)
        rect(-0.6, -3.2, 1.2, 3.2, d(P.woodDark))
        circle(0, 0.3, 0.9, g(P.gold))
    }
    
        func helmet() {
        fill(path { pb in pb.m(-6, 0); pb.l(-6, -6); pb.q(-6, -13, 0, -13); pb.q(6, -13, 6, -6); pb.l(6, 0); pb.l(3, 0); pb.l(3, -5); pb.l(-3, -5); pb.l(-3, 0); pb.z() }, g(P.gold))
        fill(path { pb in pb.m(-1, -13); pb.q(4, -20, 9, -16); pb.q(4, -15, 1, -12); pb.z() }, d(P.crimson))
    }
    
        func anchor() {
        let c = g(P.gold)
        ring(0, -24, 2.4, c, 1.2)
        line(0, -21.5, 0, -2, c, 1.6)
        line(-5, -18, 5, -18, c, 1.4)
        stroke(path { pb in pb.m(-9, -8); pb.q(-8, 0, 0, -1); pb.q(8, 0, 9, -8) }, c, 1.6)
        poly(c, -9, -8, -11, -5, -7, -6); poly(c, 9, -8, 11, -5, 7, -6)
    }
    
        func chain(_ links: CGFloat, _ broken: CGFloat = -1, _ c: GameRGB = P.iron) {
        for i in cfUntil(0, links) {
            if i == broken { continue }
            let x = i * 4.2
            if i % 2 == 0 { ovalStroke(x - 2.6, -1.5, 5.2, 3, d(c), 0.9) } else { ovalStroke(x - 1, -2.4, 2, 4.8, d(c), 0.9) }
        }
    }
    
        func trumpet() {
        let c = g(P.gold)
        rect(-12, -1, 18, 2, c, 1)
        fill(path { pb in pb.m(6, -1); pb.l(12, -5); pb.l(12, 5); pb.l(6, 1); pb.z() }, c)
        oval(12, 0, 1.6, 10, g(P.goldDeep))
        rect(-14, -1.5, 2.5, 3, g(P.goldDeep), 0.8)
    }
    
        func cross(_ c: GameRGB = P.gold, _ s: CGFloat = 1) {
        rect(-1.1 * s, -16 * s, 2.2 * s, 16 * s, g(c))
        rect(-5.5 * s, -12.5 * s, 11 * s, 2.2 * s, g(c))
    }
    
        func heartShape(_ c: GameRGB) { fill(path { pb in
        pb.m(0, 0); pb.c(-12, -7, -9, -17, -4.5, -17); pb.c(-2, -17, -0.5, -15.5, 0, -14)
        pb.c(0.5, -15.5, 2, -17, 4.5, -17); pb.c(9, -17, 12, -7, 0, 0); pb.z()
    }, c) }
    
        func laurel(_ r: CGFloat = 11) {
        let leaf = g(lerp(P.gold, P.olive, 0.25))
        for side in ([-1, 1] as [CGFloat]) {
            for i in cfRange(0, 7) {
                let a = (110 + i * 17) * (CGFloat.pi / 180)
                let x = side * cos(a) * r * -1
                let y = -sin(a) * r
                at(x, y, 1, side * (i * 17 - 20)) { oval(0, 0, 2.2, 4.6, leaf) }
            }
        }
        poly(g(P.crimson), -2, r + 0.5, 0, r - 1, 2, r + 0.5, 3, r + 5, 0, r + 2.5, -3, r + 5)
    }
    
        func ziggurat(_ c: GameRGB = C(0xFFC79A6B)) {
        for (i, (y, w)) in indexed(([(0, 30), (-6, 22), (-12, 15), (-17, 9)] as [(CGFloat, CGFloat)])) {
            rect(-w / 2, y - 6, w, 6, d(lerp(c, P.stoneDark, i * 0.08)))
        }
        rect(-1.5, -6, 3, 6, d(P.woodDark))
        line(0, -6, 0, -18, d(lerp(c, P.ink, 0.15)), 1.4)
    }
    
        func columns(_ n: CGFloat, _ x0: CGFloat, _ x1: CGFloat, _ base: CGFloat, _ top: CGFloat, _ c: GameRGB = P.stone) {
        let step = (x1 - x0) / (n - 1)
        rect(x0 - 3, top - 3, x1 - x0 + 6, 3, d(c))
        rect(x0 - 4, base, x1 - x0 + 8, 2.4, d(lerp(c, P.stoneShade, 0.6)))
        for i in cfUntil(0, n) {
            let x = x0 + i * step
            rect(x - 1.4, top, 2.8, base - top, d(c))
            line(x, top + 1, x, base - 1, d(P.stoneShade), 0.35)
            rect(x - 2, top - 0.5, 4, 1.2, d(P.stoneShade))
        }
    }
    
        func house(_ lit: Bool = true) {
        rect(-10, -12, 20, 12, d(P.stone))
        poly(d(P.crimson), -12, -12, 0, -21, 12, -12)
        rect(-2.5, -8, 5, 8, ((lit) ? g(P.flame) : d(P.woodDark)), 1)
        if lit { rect(-8, -9, 3.5, 3.5, ((lit) ? g(P.goldLight) : d(P.woodDark))) }; rect(4.5, -9, 3.5, 3.5, ((lit) ? g(P.goldLight) : d(P.woodDark)))
    }
    
        func wheel(_ r: CGFloat, _ c: GameRGB = P.gold) {
        ring(0, 0, r, g(c), r * 0.12)
        for i in cfUntil(0, 8) {
            let a = i * CGFloat.pi / 4
            line(0, 0, cos(a) * r, sin(a) * r, g(c), r * 0.06)
        }
        circle(0, 0, r * 0.15, g(c))
    }
    
        func cloudPillar(_ fire: Bool) {
        let c0 = ((fire) ? g(P.fire) : d(P.cloud))
        let c1 = ((fire) ? g(P.flameCore) : d(C(0xFFE6E0D4)))
        if fire { fill(path { pb in pb.m(-4, 0); pb.c(-6, -12, -2, -24, -6, -36); pb.l(6, -36); pb.c(2, -24, 6, -12, 4, 0); pb.z() }, c0) }
        fill(path { pb in pb.m(-2, 0); pb.c(-3, -12, -1, -24, -3, -34); pb.l(3, -34); pb.c(1, -24, 3, -12, 2, 0); pb.z() }, c1)
        circle(-4, -36, 5, c1); circle(3, -38, 6, c1); circle(8, -35, 4, c1)
    }
    
        func figure(_ robe: GameRGB, _ cloak: GameRGB? = nil, _ staff: Bool = false) {
        fill(path { pb in pb.m(-3.5, 0); pb.q(-3, -6, -2, -11); pb.l(2, -11); pb.q(3, -6, 3.5, 0); pb.z() }, d(robe))
        if let it = cloak { fill(path { pb in pb.m(-2, -11); pb.q(-4, -6, -4, 0); pb.l(-1, 0); pb.q(-1, -6, 0, -10); pb.z() }, d(it)) }
        circle(0, -13, 2.1, d(C(0xFFC98F67)))
        if staff { line(4, 1, 5, -17, d(P.woodDark), 0.8) }
    }
    
        func grapes(_ c: GameRGB = P.grape) {
        let col = g(c)
        for (x, y) in ([(0, 0), (-2, -2.4), (2, -2.4), (-4, -5), (0, -5), (4, -5), (-2, -7.6), (2, -7.6)] as [(CGFloat, CGFloat)]) { circle(x, y, 1.4, col) }
        for p in ([(-1, -1), (1, -6)] as [(CGFloat, CGFloat)]) { circle(p.0, p.1, 0.45, g(C(0xFFFFFFFF)).alpha(0.5)) }
        line(0, -8.5, 1, -11, d(P.woodDark), 0.5)
        oval(4, -10.5, 5, 3, d(P.leaf))
    }
    
        func vine(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat) {
        stroke(path { pb in pb.m(x0, y); var x = x0; while (x < x1) { pb.q(x + 5, y - 4, x + 10, y); x += 10 } }, d(P.woodDark), 0.9)
        var x = x0 + 5
        var i: CGFloat = 0
        while (x < x1) { oval(x, y - 4 + (i % 2) * 6, 5, 3, d(((i % 2 == 0) ? P.leaf : P.leafLight))); x += 7; i += 1 }
    }
    
        func pomegranate() {
        circle(0, 0, 4.5, g(P.pome))
        poly(g(lerp(P.pome, P.ink, 0.2)), -1.5, -4, -2, -6.5, 0, -5, 2, -6.5, 1.5, -4)
        circle(-1.4, -1.4, 1.2, g(C(0xFFFFFFFF)).alpha(0.35))
    }
    
        func mirrorSun(_ r: CGFloat) {
        for i in cfUntil(0, 16) {
            let a = i * CGFloat.pi / 8
            line(cos(a) * r * 1.3, sin(a) * r * 1.3, cos(a) * r * (((i % 2 == 0) ? 2.4 : 1.9)), sin(a) * r * (((i % 2 == 0) ? 2.4 : 1.9)), g(P.gold), r * 0.07)
        }
        sun(0, 0, r, P.goldLight)
        ring(0, 0, r * 0.82, g(P.goldDeep).alpha(0.5), r * 0.06)
        star8(0, 0, r * 0.62, g(P.white).alpha(0.85))
    }
    
        func elephant(_ c: GameRGB = C(0xFF8F8A84)) {
        let col = d(c)
        oval(0, -10, 18, 11, col)
        for it in ([-7, -3, 3, 6] as [CGFloat]) { rect(it - 1.4, -6, 2.8, 6, col) }
        circle(9, -12, 5, col)
        fill(path { pb in pb.m(12, -11); pb.q(15, -6, 13, 0); pb.l(11.5, 0); pb.q(12.5, -6, 10, -9); pb.z() }, col)
        oval(7, -11, 4, 6, d(lerp(c, P.ink, 0.2)))
        poly(d(P.white), 12, -9, 15, -8, 12, -8.3)
        rect(-8, -19, 12, 4, d(P.crimson), 1); rect(-8, -16, 12, 1, g(P.gold))
    }
    
        func dog(_ c: GameRGB = C(0xFFB98A5A)) {
        let col = d(c)
        oval(0, -4, 8, 3.4, col)
        rect(-3.5, -3, 1.2, 3, col); rect(2.4, -3, 1.2, 3, col)
        circle(4.2, -6.2, 1.9, col); poly(col, 5, -7, 8, -6, 5, -5)
        poly(d(lerp(c, P.ink, 0.3)), 3.4, -7.5, 3.6, -9.5, 4.6, -7.6)
        stroke(path { pb in pb.m(-4, -4.5); pb.q(-6.5, -7, -6, -8) }, col, 0.8)
    }
    
        func donkey(_ c: GameRGB = C(0xFF9A8C7C)) {
        let col = d(c)
        rect(-8, -11, 13, 6.5, col, 3)
        for it in ([-7, -4.5, 1, 3.3] as [CGFloat]) { rect(it, -5, 1.6, 5, col) }
        fill(path { pb in pb.m(3, -10); pb.l(6, -15); pb.l(10, -13); pb.l(11, -11); pb.l(8, -10); pb.l(6, -8); pb.z() }, col)
        poly(col, 6, -15, 5.5, -20, 7.5, -15.5); poly(col, 7.5, -15, 8.5, -19.5, 9, -14.5)
        circle(8.2, -13.2, 0.4, d(P.ink))
        rect(-6, -12, 8, 3, d(P.crimson), 1)
    }
    
        func whale(_ c: GameRGB = C(0xFF3E5E7E)) {
        let col = d(c)
        fill(path { pb in pb.m(-20, 0); pb.c(-20, -10, 4, -12, 14, -5); pb.l(20, -10); pb.l(18, -2); pb.l(21, 3); pb.l(14, 1); pb.c(6, 6, -18, 6, -20, 0); pb.z() }, col)
        fill(path { pb in pb.m(-20, 0); pb.c(-14, 4, 4, 4, 12, 1); pb.c(4, 5, -16, 5, -20, 0); pb.z() }, d(lerp(c, P.white, 0.4)))
        circle(-13, -3.5, 0.8, d(P.ink))
        stroke(path { pb in pb.m(-8, -9); pb.q(-10, -15, -13, -16) }, g(P.foam).alpha(0.8), 0.7)
        stroke(path { pb in pb.m(-8, -9); pb.q(-6, -15, -3, -16) }, g(P.foam).alpha(0.8), 0.7)
    }
    
        func locust(_ c: GameRGB = C(0xFF5E5130)) {
        let col = d(c)
        oval(0, 0, 5, 1.6, col)
        poly(col.alpha(0.7), -1, 0, -3, -3, 1, -0.5)
        line(2, 0.5, 3.5, 2, col, 0.3); line(0, 0.5, -1, 2, col, 0.3)
    }
    
        func lighthouse() {
        fill(path { pb in pb.m(-4, 0); pb.l(-2.6, -22); pb.l(2.6, -22); pb.l(4, 0); pb.z() }, d(P.white))
        rect(-3.6, -8, 7.2, 2.5, d(P.crimson)); rect(-3, -16, 6, 2.5, d(P.crimson))
        rect(-3, -26, 6, 4, g(P.goldLight))
        poly(d(P.crimson), -3.5, -26, 0, -29, 3.5, -26)
        fill(path { pb in pb.m(0, -24); pb.l(28, -30); pb.l(28, -19); pb.z() }, g(P.goldLight).alpha(0.2))
    }
    
        func hourglass() {
        let frame = d(P.wood)
        rect(-7, -24, 14, 2, frame, 0.8); rect(-7, -2, 14, 2, frame, 0.8)
        line(-6, -22, -6, -2, frame, 0.8); line(6, -22, 6, -2, frame, 0.8)
        fill(path { pb in pb.m(-4.5, -22); pb.l(4.5, -22); pb.q(4.5, -15, 0.6, -12); pb.q(4.5, -9, 4.5, -2); pb.l(-4.5, -2); pb.q(-4.5, -9, -0.6, -12); pb.q(-4.5, -15, -4.5, -22); pb.z() }, d(C(0xFFDCEBF2)).alpha(0.85))
        poly(g(P.sand), -2.5, -17, 2.5, -17, 0, -12.5)
        line(0, -12, 0, -4, g(P.sand), 0.3)
        poly(g(P.sand), -4.2, -2, 0, -6, 4.2, -2)
    }
    
        func plumbLine() {
        line(0, -30, 0, -8, d(P.ink), 0.35)
        fill(path { pb in pb.m(-2, -8); pb.l(2, -8); pb.l(0, -2); pb.z() }, g(P.gold))
    }
    
        func basket() {
        fill(path { pb in pb.m(-9, -6); pb.l(9, -6); pb.l(7, 0); pb.l(-7, 0); pb.z() }, d(C(0xFFB98A4A)))
        for i in cfRange(0, 3) { line(-8.5 + i * 0.4, -4.5 + i * 1.2, 8.5 - i * 0.4, -4.5 + i * 1.2, d(P.woodDark), 0.35) }
        circle(-5, -7, 2.4, g(P.flame)); circle(-1, -8, 2.6, g(P.pome)); circle(3.5, -7.5, 2.4, g(C(0xFF8FB34A))); circle(6.5, -6.8, 1.8, g(P.grape))
    }
    
        func signetRing() {
        ring(0, 0, 5, g(P.gold), 1.4)
        do { oval(0, -5.5, 5, 3.5, g(P.goldDeep)); oval(0, -5.5, 3, 2, g(P.gold)); star8(0, -5.5, 1.2, g(P.goldLight)) }
    }
    
        func serpent(_ c: GameRGB = C(0xFF4F7A4A)) {
        let col = d(c)
        stroke(path { pb in pb.m(-14, 0); pb.c(-8, -6, -2, 4, 4, -2); pb.c(9, -7, 4, -14, 0, -14); pb.c(-4, -14, -2, -20, 3, -20) }, col, 2.6)
        oval(4.5, -20.3, 4.2, 2.8, col)
        circle(5.3, -20.8, 0.5, g(P.flame))
        for i in cfRange(0, 4) { circle(-10 + i * 3.5, -1 + (i % 2) * 1.5, 0.5, d(lerp(c, P.gold, 0.5))) }
    }
    
        func waterWall(_ x0: CGFloat, _ x1: CGFloat, _ top: CGFloat, _ base: CGFloat, _ faceRight: Bool) {
        let face = ((faceRight) ? x1 : x0)
        let back = ((faceRight) ? x0 : x1)
        fill(path { pb in
            pb.m(back, base); pb.l(back, top + 4)
            pb.q((x0 + x1) / 2, top - 3, face + (((faceRight) ? -2 : 2)), top + 2)
            pb.q(face + (((faceRight) ? 3 : -3)), top + 8, face, top + 12)
            pb.l(face + (((faceRight) ? 2 : -2)), base); pb.z()
        }, d(C(0xFF4F8DB8)))
        let foam = g(P.foam).alpha(0.7)
        for i in cfRange(0, 3) {
            let y = top + 6 + i * 6
            line(face + (((faceRight) ? -1 : 1)), y, face + (((faceRight) ? -7 : 7)), y + 2, foam, 0.5)
        }
        stroke(path { pb in pb.m(back, top + 4); pb.q((x0 + x1) / 2, top - 3, face + (((faceRight) ? -2 : 2)), top + 2) }, foam, 0.8)
    }
    
    // ---------------------------------------------------------------------------------------------------------------
    // The scenes, book by book.
    
    
    
        func palmFrond() {
        stroke(path { pb in pb.m(0, 0); pb.q(1, -12, 0, -24) }, d(P.leaf), 0.8)
        for i in cfRange(1, 9) {
            let y = -i * 2.4
            line(0, y, -5 + i * 0.3, y + 2.6, d(P.leafLight), 0.6)
            line(0, y, 5 - i * 0.3, y + 2.6, d(P.leaf), 0.6)
        }
    }
    
        func lampstand() {
        rect(-1, -20, 2, 18, g(P.gold))
        poly(g(P.gold), -6, 0, 0, -4, 6, 0)
        oval(0, -20, 8, 2.4, g(P.goldDeep))
        at(0, -21, 0.5) { flame() }
    }
    
    
    /** Paints the scene of `book`; false when it has none. */
    func paintScene(_ book: String) -> Bool {
        switch book {
        // The Law.
        case "GEN":
        sky(Sky.DAY)
        sun(84, 10, 6)
        hills(46, 6, 0.3, C(0xFF8CC7A0))
        hills(56, 4, 1.1, C(0xFFA6D67E))
        fill(path { pb in pb.m(46, 47); pb.c(52, 54, 30, 60, 44, 70); pb.c(54, 77, 40, 82, 46, h); pb.l(62, h); pb.c(56, 80, 66, 74, 56, 66); pb.c(46, 58, 58, 52, 50, 47); pb.z() }, d(C(0xFF4FA9D8)))
        at(20, 58, 0.75) { tree(P.leaf, P.flame) }
        at(82, 60, 0.7) { tree(P.leafLight, P.pome) }
        at(50, 50, 1.05) { tree(P.leaf, P.gold) }
        flowers(4, 96, 60, 1, [C(0xFFF28DB2), P.white, P.goldLight])
        at(30, 16, 0.35) { dove() }
        case "EXO":
        sky(Sky.DAWN)
        mountain(50, 14, 22, 40, C(0xFF9C6A4A))
        at(50, 16, 0.45) { flame() }
        ground(40, P.sand, P.sandDeep)
        waterWall(0, 36, 26, h, true)
        waterWall(64, 100, 24, h, false)
        fill(path { pb in pb.m(44, 40); pb.l(56, 40); pb.l(68, h); pb.l(32, h); pb.z() }, d(C(0xFFEBD3A0)))
        at(50, 50, 0.55) { cloudPillar(true) }
        at(56, 64, 0.5) { tablets() }
        case "LEV":
        rect(0, 0, 100, h, d(lerp(C(0xFF26215A), C(0xFF3B2A6E), 0.35)))
        for (i, c) in indexed([P.lapis, P.royal, P.crimson, P.royal, P.lapis, P.crimson, P.royal]) {
            rect(i * 15 - 4, 0, 15, h, d(c))
            rect(i * 15 + 7, 0, 4, h, d(lerp(c, Dusk, 0.3)))
            circle(i * 15 + 3.5, 2, 1.2, g(P.gold))
        }
        rect(0, 4, 100, 1.2, g(P.goldDeep))
        at(50, 58, 1.15) { menorah() }
        at(82, 60, 0.8) {
            rect(-5, -10, 10, 10, g(P.gold)); rect(-6, -11, 12, 1.5, g(P.goldDeep))
            for i in cfRange(0, 2) { stroke(path { pb in pb.m(i * 2 - 2, -12); pb.c(i * 2 - 6, -18, i * 2 + 2, -22, i * 2 - 3, -30) }, g(P.white).alpha(0.45), 1) }
        }
        ground(60, C(0xFF6B4A2E), C(0xFF3A2616))
        case "NUM":
        sky(Sky.DESERT)
        hills(44, 4, 0.5, C(0xFFDDA968))
        ground(48, P.sand, P.sandDeep)
        for row in cfRange(0, 1) { for i in cfRange(0, 5) { at(8 + i * 17 + row * 8, 52 + row * 9, 0.55 + row * 0.15) { tent(P.parchment, (((i + row) % 2 == 0) ? P.crimson : P.lapis)) } } }
        at(60, 46, 1) { cloudPillar(false) }
        at(28, 32, 0.45) { cloudPillar(true) }
        case "DEU":
        sky(Sky.SUNSET)
        sun(70, 30, 7, P.flameCore)
        hills(40, 3, 0.2, C(0xFF8BA77A))
        hills(46, 3, 0.9, C(0xFF7DA15F))
        fill(path { pb in pb.m(54, 50); pb.c(60, 48, 76, 52, 82, 49); pb.c(86, 54, 70, 56, 58, 54); pb.z() }, g(C(0xFF7FC0E0)).alpha(0.9))
        stroke(path { pb in pb.m(64, 40); pb.c(66, 44, 60, 47, 64, 52) }, g(C(0xFF7FC0E0)), 0.8)
        fill(path { pb in pb.m(0, 30); pb.c(10, 28, 22, 26, 30, 32); pb.c(40, 40, 48, 52, 60, h); pb.l(0, h); pb.z() }, d(C(0xFF6E5038)))
        at(22, 28, 0.9) { figure(P.parchment, P.crimson, true) }
        // History.
        case "JOS":
        sky(Sky.DAY)
        sun(18, 12, 5)
        ground(50, C(0xFFE2C78F), C(0xFFC9A466))
        wall(20, 80, 50, 26, P.stone, true)
        at(32, 30) { tower() }
        at(66, 30) { tower() }
        poly(d(P.stone), 44, 26, 47, 20, 50, 26)
        for (x, y) in ([(40, 22), (56, 18), (61, 24), (47, 16)] as [(CGFloat, CGFloat)]) { at(x, y, 1, x * 7) { rect(-1.5, -1, 3, 2, d(P.stoneShade)) } }
        stroke(path { pb in pb.m(42, 27); pb.l(45, 35); pb.l(42, 42); pb.l(46, 49) }, d(P.stoneDark), 0.5)
        at(26, 64, 0.8, -10) { shofar() }
        at(70, 64, 0.8, 0) { shofar() }
        case "JDG":
        sky(Sky.NIGHT)
        stars(40, 7, 40)
        hills(44, 5, 0.4, C(0xFF3A4A3A))
        hills(54, 3, 1.4, C(0xFF4A5A3A))
        at(44, 50, 1) {
            jar(); at(0, -18, 0.9) { flame() }
        }
        at(68, 46, 0.9, -25) { shofar() }
        at(20, 50, 0.9) { olive() }
        case "RUT":
        sky(Sky.SUNSET)
        sun(50, 36, 9, P.flameCore)
        hills(42, 2, 0.3, C(0xFFB88A4F))
        ground(44, C(0xFFE8B850), C(0xFFB98A2E))
        for i in cfRange(0, 24) { let x = i * 4.2; line(x, 44, x + 1, 40, g(P.wheat), 0.4) }
        at(26, 58, 1.1) { sheaf() }
        at(50, 60, 1.2) { sheaf() }
        at(74, 58, 1.1) { sheaf() }
        case "1SA":
        sky(Sky.DAWN)
        hills(40, 6, 0.2, C(0xFF8FB07A))
        hills(52, 4, 1.3, C(0xFF9EC57E))
        at(22, 58, 0.8) { sheep() }
        at(36, 62, 0.7) { sheep() }
        at(78, 60, 0.8) { sheep(false) }
        at(50, 30, 1.1, 150) { shofar() }
        circle(57, 36, 1.4, g(P.gold)); circle(57.5, 41, 1, g(P.gold).alpha(0.8))
        at(84, 32, 0.7) { lamp() }
        case "2SA":
        rect(0, 0, 100, h, d(lerp(C(0xFF4A2F6E), C(0xFFE6A66A), 0.35)))
        city(4, 96, 52, P.stone, false, 5)
        hills(56, 2, 0.4, C(0xFF8F7A5A))
        at(50, 32, 1.1) { crown() }
        at(50, 58, 0.85) { harp() }
        case "1KI":
        sky(Sky.GOLD)
        sun(50, 18, 8, P.white)
        ground(52, C(0xFFD9C29A), C(0xFFB89A62))
        at(14, 54, 0.9) { cedar() }
        at(86, 54, 0.9) { cedar() }
        at(50, 54, 1.35) { temple() }
        rect(33, 22, 3, 32, g(P.gold)); rect(64, 22, 3, 32, g(P.gold))
        circle(34.5, 21, 2.6, g(P.goldLight)); circle(65.5, 21, 2.6, g(P.goldLight))
        case "2KI":
        sky(Sky.EMBER)
        stars(14, 9, 20)
        hills(54, 3, 0.6, C(0xFF6E5A46))
        fill(path { pb in pb.m(0, 62); pb.c(30, 58, 60, 66, 100, 60); pb.l(100, 66); pb.c(60, 72, 30, 64, 0, 68); pb.z() }, d(C(0xFF4C8FB0)))
        for i in cfRange(0, 3) { stroke(path { pb in pb.m(20 + i * 3, 60); pb.c(30 + i * 6, 40 - i * 4, 70 - i * 4, 34, 86 - i * 3, 8 + i * 3) }, g(P.flame).alpha(0.35 + i * 0.12), 2.4 - i * 0.4) }
        at(70, 22, 1, -20) {
            fill(path { pb in pb.m(-8, 0); pb.l(6, 0); pb.l(8, -8); pb.l(-4, -6); pb.z() }, g(P.gold))
            at(-1, 1) { wheel(5, P.goldDeep) }
            for j in cfRange(0, 2) { at(12 + j * 5, -4 - j * 2, 0.7, 70) { flame() } }
        }
        at(30, 56, 0.9, 20) { fill(path { pb in pb.m(0, 0); pb.q(4, -6, 10, -4); pb.q(8, 2, 1, 3); pb.z() }, d(C(0xFF8E6A9E))) }
        at(18, 64, 0.85) { figure(P.parchment, C(0xFF6E4B2A)) }
        case "1CH":
        sky(Sky.DAY)
        hills(44, 5, 0.7, C(0xFF9DC08A))
        ground(50, C(0xFFD8C08E), C(0xFFB89A62))
        at(50, 44, 1.1) {
            rect(-14, -10, 28, 10, g(P.gold), 1)
            rect(-14, -11.5, 28, 2, g(P.goldDeep))
            rect(-11, -8, 22, 6, g(P.goldLight).alpha(0.35), 1)
            for side in ([-1, 1] as [CGFloat]) { scaled(side, 1) {
                fill(path { pb in pb.m(-12, -11); pb.c(-16, -20, -8, -26, -1, -21); pb.l(-2, -18); pb.c(-6, -21, -10, -17, -8, -11); pb.z() }, g(P.goldLight))
            } }
            rect(-22, -3, 44, 1.6, d(P.wood), 0.8)
        }
        for i in cfRange(0, 3) { at(26 + i * 16, 64, 0.85) { figure(P.white, ((i % 2 == 0) ? P.lapis : P.crimson)) } }
        case "2CH":
        sky(Sky.STORM)
        fill(path { pb in pb.m(42, 0); pb.l(58, 0); pb.l(54, 44); pb.l(46, 44); pb.z() }, g(P.flameCore).alpha(0.85))
        cloud(24, 10, 7, C(0xFFE8E0CF)); cloud(78, 12, 8, C(0xFFE8E0CF))
        ground(54, C(0xFFCDB58A), C(0xFFA58A5A))
        at(50, 54, 1.25) { temple(P.gold, 1.15) }
        at(50, 60, 0.9) { rect(-6, -6, 12, 6, d(P.stone)); at(0, -6, 0.9) { flame() } }
        case "1ES":
        sky(Sky.DAWN)
        sun(78, 30, 6, P.flameCore)
        hills(40, 4, 0.6, C(0xFFB6A27A))
        city(58, 92, 40, P.stone, false, 11)
        ground(44, C(0xFFE2C78F), C(0xFFC9A466))
        fill(path { pb in pb.m(68, 44); pb.l(74, 44); pb.l(60, h); pb.l(30, h); pb.z() }, d(C(0xFFF0DDB0)))
        at(26, 52, 0.9) { fill(path { pb in pb.m(-6, -8); pb.l(6, -8); pb.q(5, 0, 0, 0); pb.q(-5, 0, -6, -8); pb.z() }, g(P.gold)); oval(0, -8, 12, 2, g(P.goldDeep)) }
        at(38, 54, 1) {
            fill(path { pb in pb.m(-2, -16); pb.l(2, -16); pb.l(2, -13); pb.q(6, -10, 5, -4); pb.q(4, 0, 0, 0); pb.q(-4, 0, -5, -4); pb.q(-6, -10, -2, -13); pb.z() }, g(P.gold))
            stroke(path { pb in pb.m(4, -12); pb.q(9, -12, 6, -5) }, g(P.goldDeep), 0.8)
        }
        at(48, 52, 0.75) { chalice() }
        case "EZR":
        sky(Sky.DAY)
        hills(40, 4, 0.2, C(0xFFB6C48F))
        ground(46, C(0xFFE2C78F), C(0xFFC9A466))
        for row in cfRange(0, 2) { for i in cfRange(0, (6 - row)) { rect(30 + row * 4 + i * 6, 42 - row * 3.2, 5.6, 3, d((((i + row) % 2 == 0) ? P.stone : P.stoneShade)), 0.4) } }
        at(50, 34, 1.5) { scroll() }
        at(50, 42) { rect(-1.5, 0, 3, 12, d(P.wood)); rect(-6, 11, 12, 1.6, d(P.woodDark)) }
        case "NEH":
        sky(Sky.DAY)
        cloud(80, 12, 4)
        ground(56, C(0xFFE2C78F), C(0xFFC9A466))
        wall(0, 66, 56, 28)
        wall(66, 100, 56, 44, P.stone, true)
        for i in cfRange(0, 4) { rect(72 + i * 5, 36 - (i % 2) * 3, 4.6, 3, d(P.stoneShade), 0.3) }
        line(70, 56, 70, 22, d(P.wood), 0.9); line(92, 56, 92, 24, d(P.wood), 0.9); line(68, 34, 94, 34, d(P.wood), 0.8); line(68, 26, 94, 26, d(P.wood), 0.8)
        at(30, 28) { tower(P.stone, 12, 14) }
        fill(path { pb in pb.m(26, 56); pb.l(26, 46); pb.q(30, 40, 34, 46); pb.l(34, 56); pb.z() }, d(P.woodDark))
        at(52, 18, 0.8, -35) { sword() }
        at(52, 22, 0.9, 35) { rect(-1, -16, 2, 10, d(P.wood)); poly(g(C(0xFFCAD1D9)), -3, -6, 3, -6, 0, 2) }
        case "TOB":
        sky(Sky.DAY)
        hills(38, 5, 0.5, C(0xFF9DC08A))
        ground(42, C(0xFFA6D67E), C(0xFF6FAF55))
        fill(path { pb in pb.m(0, 52); pb.c(30, 48, 70, 56, 100, 50); pb.l(100, h); pb.l(0, h); pb.z() }, d(C(0xFF4F8DB8)))
        at(76, 40, 0.8) { palm() }
        at(36, 46, 1.15) { angel(P.white, C(0xFF3E8F7A)); line(5, 0, 7, -22, d(P.woodDark), 0.7) }
        at(64, 56, 1.2, -25) { fish() }
        arc(64, 60, 6, 200, 140, g(P.foam).alpha(0.8), 0.6)
        at(54, 44, 1.1) { dog() }
        case "JDT":
        sky(Sky.NIGHT)
        stars(36, 13, 34)
        at(78, 12) { circle(0, 0, 5, g(P.flameCore)); circle(2, -1.5, 4.4, d(Sky.NIGHT.top)) }
        fill(path { pb in pb.m(4, 44); pb.c(14, 22, 36, 18, 48, 44); pb.z() }, d(C(0xFF4A4A5E)))
        city(16, 38, 30, C(0xFFB9A98A), true, 17)
        hills(48, 2, 0.3, C(0xFF3B4A42))
        for i in cfRange(0, 3) { at(56 + i * 11, 54 - (i % 2) * 3, 0.6) { tent(C(0xFFB59A72), C(0xFF6E3B3B)) } }
        at(30, 54, 0.9) { lamp() }
        at(38, 52, 0.8, 20) { sword() }
        case "EST":
        rect(0, 0, 100, h, d(lerp(C(0xFF3A2A6E), C(0xFF7A4E9E), 0.35)))
        for i in cfRange(0, 3) {
            let x = 6 + i * 26
            fill(path { pb in pb.m(x, h); pb.l(x, 22); pb.q(x + 7, 8, x + 14, 22); pb.l(x + 14, h); pb.z() }, d(C(0xFF2A6E8E)).alpha(0.55))
            stroke(path { pb in pb.m(x, h); pb.l(x, 22); pb.q(x + 7, 8, x + 14, 22); pb.l(x + 14, h) }, g(P.goldDeep), 0.6)
        }
        at(44, 33, 1.2) { crown() }
        at(56, 54, 1.2, 40) {
            rect(-0.9, -28, 1.8, 28, g(P.gold)); circle(0, -29, 2.6, g(P.goldLight)); circle(0, -29, 1.2, g(P.crimson))
        }
        case "ESG":
        sky(Sky.DAWN)
        sun(50, 24, 7, P.white)
        hills(32, 5, 0.5, C(0xFF9DB08A))
        ground(36, C(0xFFA6C67E), C(0xFF6F9A55))
        fill(path { pb in pb.m(48, 38); pb.c(50, 44, 46, 50, 40, 58); pb.c(32, 68, 20, 76, 0, h); pb.l(100, h); pb.c(80, 76, 64, 68, 58, 58); pb.c(54, 50, 52, 44, 52, 38); pb.z() }, d(C(0xFF6FA8C8)))
        cloud(20, 18, 4.5, C(0xFFFFE9C7)); cloud(82, 16, 5, C(0xFFFFE9C7))
        at(72, 40, 0.9) { crown() }
        case "1MA":
        sky(Sky.SUNSET)
        hills(38, 7, 0.4, C(0xFF8E7A5A))
        hills(50, 5, 1.2, C(0xFF7A8A55))
        at(80, 40, 0.6) { temple() }
        for i in cfRange(0, 3) { line(14 + i * 6, 56, 18 + i * 6, 22, d(P.wood), 0.6); poly(g(C(0xFFCAD1D9)), 17 + i * 6, 23, 18 + i * 6, 18, 19 + i * 6, 23) }
        at(46, 50, 1.3) { shield(P.lapis) }
        at(60, 50, 1, 25) {
            rect(-1, -24, 2, 22, d(P.wood)); rect(-5, -30, 10, 7, d(P.iron), 1.5)
        }
        at(30, 8) { line(0, 0, 0, 20, d(P.wood), 0.6); poly(d(P.crimson), 0, 0, 10, 3, 0, 6) }
        case "2MA":
        sky(Sky.GOLD)
        ground(54, C(0xFFD9C29A), C(0xFFB89A62))
        at(50, 54, 1.3) { temple() }
        for i in cfRange(0, 5) { let x = 20 + i * 12; if i != 2 && i != 3 { at(x, 62, 0.45) { lamp() } } }
        at(20, 46, 1.1, -25) { palmFrond() }
        at(80, 46, 1.1, 25) { scaled(-1, 1) { palmFrond() } }
        case "3MA":
        sky(Sky.DESERT)
        sun(50, 8, 5, P.white)
        fill(path { pb in pb.m(36, 0); pb.l(64, 0); pb.l(70, 30); pb.l(30, 30); pb.z() }, g(P.white).alpha(0.28))
        columns(6, 8, 92, 50, 36, C(0xFFE8D8B6))
        at(40, 30, 0.6) { angel(P.white, P.lapis) }
        at(60, 30, 0.6) { angel(P.white, P.crimson) }
        ground(50, P.sand, P.sandDeep)
        at(24, 60, 1.1) { elephant() }
        at(78, 60, 1.1) { scaled(-1, 1) { elephant() } }
        case "4MA":
        rect(0, 0, 100, h, d(lerp(C(0xFFB0473E), C(0xFF4A1A22), 0.45)))
        for i in cfRange(0, 6) { let a = CGFloat.pi * (1.15 + i * 0.117); sparkle(50 + cos(a) * 30, 30 + sin(a) * 22, 2.2, g(P.goldLight)) }
        at(50, 28, 1.5) { laurel() }
        at(50, 36, 0.8) { flame() }
        at(50, 52, 0.9) {
            line(0, 0, 0, -14, g(P.gold), 0.9); line(-12, -12, 12, -12, g(P.gold), 0.9)
            line(-12, -12, -14, -6, g(P.gold), 0.3); line(-12, -12, -10, -6, g(P.gold), 0.3); line(12, -12, 10, -6, g(P.gold), 0.3); line(12, -12, 14, -6, g(P.gold), 0.3)
            arc(-12, -8, 2.4, 0, 180, g(P.gold), 0.9); arc(12, -8, 2.4, 0, 180, g(P.gold), 0.9)
        }
        // Psalms and wisdom.
        case "PSA":
        sky(Sky.NIGHT)
        stars(60, 21, 48)
        hills(54, 5, 0.3, C(0xFF3E4A6E))
        at(52, 48, 1.5) { harp() }
        at(80, 12) { circle(0, 0, 4.5, g(P.flameCore)); circle(2, -1, 4, d(Sky.NIGHT.top)) }
        case "PS2":
        sky(Sky.DAY)
        hills(40, 6, 0.8, C(0xFF8FB07A))
        ground(48, C(0xFFA6D67E), C(0xFF6FAF55))
        for i in cfRange(0, 4) { at(14 + i * 18, 62 + (i % 2) * 5, 0.7) { sheep(i % 2 == 0) } }
        at(46, 40, 0.9) { harp() }
        stroke(path { pb in pb.m(62, 16); pb.q(68, 30, 64, 40) }, d(P.woodDark), 0.6)
        stroke(path { pb in pb.m(62, 16); pb.q(74, 26, 64, 40) }, d(P.woodDark), 0.6)
        oval(66, 28, 3.4, 4.2, d(C(0xFF8A6A3E)))
        for i in cfRange(0, 4) { circle(68 + i * 3, 46, 1.2, d(C(0xFFBDB6AA))) }
        at(82, 44, 1) { line(0, 0, 1, -24, d(P.wood), 0.9); arc(-1.6, -24, 2.6, 180, 180, d(P.wood), 0.9) }
        case "MAN":
        rect(0, 0, 100, h, d(lerp(C(0xFF3A3340), C(0xFF221C24), 0.35)))
        for row in cfRange(0, 8) { for i in cfRange(0, 6) { rect(i * 16 - (row % 2) * 8, row * 9, 15.4, 8.4, d(C(0xFF4A424E)), 0.6) } }
        rect(56, 6, 22, 20, g(C(0xFFFFE6A8)))
        for i in cfRange(1, 3) { rect(56 + i * 5.5 - 0.8, 6, 1.6, 20, d(P.iron)) }
        fill(path { pb in pb.m(56, 26); pb.l(78, 26); pb.l(70, 66); pb.l(20, 66); pb.z() }, g(P.goldLight).alpha(0.25))
        at(36, 62) { chain(6, 3) }
        at(32, 56, 0.9) { rect(-5, -6, 10, 6, d(P.iron), 1) }
        for i in cfRange(0, 2) { stroke(path { pb in pb.m(32 + i * 2, 50); pb.c(28 + i * 2, 44, 40 + i * 2, 36, 52 + i * 3, 26) }, g(P.white).alpha(0.35), 0.9) }
        at(32, 50, 0.5) { flame() }
        case "JOB":
        sky(Sky.STORM)
        stars(34, 25, 26)
        sun(80, 40, 4, P.flameCore)
        fill(path { pb in pb.m(30, 6); pb.c(20, 10, 50, 14, 34, 20); pb.c(22, 24, 46, 30, 36, 36); pb.c(30, 40, 40, 44, 38, 50); pb.l(42, 50); pb.c(46, 42, 38, 38, 46, 34); pb.c(56, 28, 34, 24, 50, 18); pb.c(64, 12, 40, 8, 52, 4); pb.z() }, d(C(0xFFD8CCB4)).alpha(0.75))
        hills(50, 4, 0.4, C(0xFF6E6248))
        at(64, 60, 0.9) { figure(C(0xFF8E7A62)) }
        sparkle(14, 10, 3, g(P.goldLight)); sparkle(86, 8, 2.4, g(P.goldLight))
        case "PRO":
        sky(Sky.GOLD)
        ground(56, C(0xFFD9C29A), C(0xFFB89A62))
        columns(7, 20, 80, 54, 26)
        poly(d(P.stone), 14, 23, 50, 8, 86, 23)
        poly(g(P.gold).alpha(0.55), 24, 21.5, 50, 11, 76, 21.5)
        at(46, 46, 1) { lamp() }
        at(50, 15, 0.4) { star8(0, 0, 6, g(P.white)) }
        case "ECC":
        sky(Sky.TEAL)
        sea(46, C(0xFF3C8FB0), C(0xFF1F5F7A))
        arc(50, 46, 34, 180, 180, g(P.goldLight).alpha(0.4), 0.4)
        sun(16, 40, 4, P.flame); sun(84, 40, 4, P.flameCore); sun(50, 12, 5, P.goldLight)
        for i in cfRange(0, 2) { stroke(path { pb in pb.m(6, 22 + i * 5); pb.c(20, 18 + i * 5, 26, 26 + i * 5, 40, 22 + i * 5) }, g(P.white).alpha(0.4), 0.5) }
        at(68, 62, 1) { rect(-9, 0, 18, 3, d(P.woodDark)); hourglass() }
        case "SNG":
        sky(Sky.ROSE)
        hills(40, 4, 0.2, C(0xFFA6C690))
        ground(46, C(0xFF9FCF7F), C(0xFF5E9A4E))
        at(30, 52, 1.05) {
            tree(C(0xFF5E9A4E))
            for (x, y) in ([(-7, -21), (6, -24), (0, -32), (9, -17), (-3, -27)] as [(CGFloat, CGFloat)]) { at(x, y, 0.38) { pomegranate() } }
        }
        vine(56, 100, 40)
        for i in cfRange(0, 2) { at(64 + i * 12, 46, 0.5) { grapes() } }
        for i in cfRange(0, 3) { at(48 + i * 12, 66, 0.55) { lily() } }
        at(70, 20, 0.5) { dove() }
        at(80, 22, 0.45, 10) { dove() }
        case "WIS":
        sky(Sky.DAWN)
        stars(16, 31, 20)
        cloud(16, 46, 5, C(0xFFFFE9C7)); cloud(84, 44, 6, C(0xFFFFE9C7))
        at(50, 28) { mirrorSun(10) }
        hills(54, 3, 0.6, C(0xFFB6A27A))
        for i in cfRange(0, 1) { at(26 + i * 48, 62, 0.6) { lily() } }
        case "SIR":
        sky(Sky.DAY)
        mountain(26, 14, 30, 44, C(0xFF9AA6B4), P.white)
        hills(44, 4, 0.4, C(0xFF8FB07A))
        ground(48, C(0xFF9FCF7F), C(0xFF6F9A55))
        at(22, 54, 1.3) { cedar() }
        at(80, 50, 0.9) { palm() }
        vine(58, 96, 56)
        at(56, 40, 1.1) { scroll() }
        // The prophets.
        case "ISA":
        rect(0, 0, 100, h, d(lerp(C(0xFF7A1E2C), C(0xFFE0904A), 0.35)))
        for i in cfRange(0, 4) { cloud(10 + i * 22, 50 + (i % 2) * 4, 5, C(0xFFF0E0D0)) }
        at(50, 40, 1.2) {
            at(0, -8, 1) { wings(C(0xFFFF9A6A), 0.9) }
            at(0, -16, 0.6, 180) { wings(C(0xFFFFC27A), 0.9) }
            at(0, 2, 0.55) { wings(C(0xFFFFC27A), 0.8) }
            circle(0, -14, 4, g(P.flameCore)); circle(0, -14, 2.4, g(C(0xFFFFDDB0)))
        }
        at(78, 30, 0.9, 20) { line(0, 0, -10, 10, d(P.iron), 0.6); line(1, 1, -9, 12, d(P.iron), 0.6); circle(1, -1, 2, g(P.fire)) }
        at(22, 62, 0.9) { scroll() }
        case "JER":
        sky(Sky.DAWN)
        hills(46, 4, 0.6, C(0xFFA09A7A))
        ground(52, C(0xFFD8B88A), C(0xFFB0905A))
        stroke(path { pb in pb.m(0, 30); pb.c(20, 26, 30, 14, 50, 12); pb.c(64, 11, 74, 6, 82, 2) }, d(P.woodDark), 1.4)
        stroke(path { pb in pb.m(30, 18); pb.c(32, 12, 38, 8, 42, 4) }, d(P.woodDark), 0.8)
        stroke(path { pb in pb.m(60, 10); pb.c(64, 14, 70, 16, 74, 20) }, d(P.woodDark), 0.8)
        let r = KRandom(41)
        for pt in ([(10, 28), (20, 26), (30, 18), (38, 8), (42, 4), (50, 12), (60, 10), (66, 15), (74, 20), (76, 5), (82, 2), (26, 22), (46, 13)] as [(CGFloat, CGFloat)]) {
            for j in cfRange(0, 4) { let a = j * 72 * CGFloat.pi / 180 + r.nextFloat(); circle(pt.0 + cos(a) * 1.4, pt.1 + sin(a) * 1.4, 1.1, g(C(0xFFFFE3EA))) }
            circle(pt.0, pt.1, 0.6, g(C(0xFFE88AA0)))
        }
        at(62, 64, 1.2) { oval(0, 0, 22, 4, d(P.woodDark)); jar(C(0xFFC07A4A)) }
        case "LAM":
        sky(Sky.STORM)
        at(76, 14) { circle(0, 0, 5, g(C(0xFFEDE3CF))); circle(2, -1, 4.6, d(Sky.STORM.top)) }
        for i in cfRange(0, 2) { stroke(path { pb in pb.m(20 + i * 18, 46); pb.c(18 + i * 18, 34, 26 + i * 18, 28, 22 + i * 18, 14) }, d(C(0xFF8A8270)).alpha(0.5), 2.4) }
        ground(54, C(0xFF9A8A6E), C(0xFF6E604A))
        wall(10, 40, 54, 36, P.stone, true)
        wall(54, 90, 54, 42, P.stone, true)
        fill(path { pb in pb.m(64, 54); pb.l(64, 46); pb.q(70, 38, 76, 46); pb.l(76, 54); pb.z() }, d(C(0xFF3A3028)))
        poly(d(P.stone), 40, 54, 42, 46, 46, 50, 50, 54)
        for (x, y) in ([(44, 56), (48, 58), (30, 60)] as [(CGFloat, CGFloat)]) { rect(x, y, 3, 2, d(P.stoneShade), 0.4) }
        at(92, 54, 0.8) { stroke(path { pb in pb.m(0, 0); pb.q(1, -12, -2, -22) }, d(P.woodDark), 1); for i in cfRange(0, 5) { stroke(path { pb in pb.m(-2 + i * 0.2, -20 + i * 2); pb.q(-6 + i, -14 + i * 2, -6 + i * 0.6, -6 + i * 2) }, d(P.leaf), 0.5) }}
        case "BAR":
        sky(Sky.SUNSET)
        sun(78, 26, 5, P.flameCore)
        at(70, 46, 1.2) { ziggurat() }
        hills(46, 1.5, 0.3, C(0xFFB08A5A))
        fill(path { pb in pb.m(0, 54); pb.c(30, 50, 70, 58, 100, 52); pb.l(100, 62); pb.c(60, 66, 30, 58, 0, 64); pb.z() }, d(C(0xFF4C8FB0)))
        ground(60, C(0xFFCDB58A), C(0xFFA58A5A))
        at(16, 58, 1) { stroke(path { pb in pb.m(0, 0); pb.q(1, -14, -2, -26) }, d(P.woodDark), 1); for i in cfRange(0, 6) { stroke(path { pb in pb.m(-2 + i * 0.5, -24 + i * 2); pb.q(-8 + i, -16 + i * 2, -7 + i * 0.8, -6 + i * 2) }, d(P.leaf), 0.5) }}
        at(40, 40, 1.2) { scroll() }
        at(50, 30, 0.8, 30) { fill(path { pb in pb.m(0, 0); pb.q(-2, -8, 0, -14); pb.q(2, -8, 0, 0); pb.z() }, d(P.white)); line(0, 0, 0, 3, d(P.ink), 0.4) }
        case "EZK":
        sky(Sky.EMBER)
        cloud(50, 54, 8, C(0xFFE8C8A0))
        arc(50, 40, 28, 200, 140, g(C(0xFFE85A5A)).alpha(0.6), 1.2)
        arc(50, 40, 26.5, 200, 140, g(P.gold).alpha(0.6), 1.2)
        arc(50, 40, 25, 200, 140, g(C(0xFF6ACB7A)).alpha(0.6), 1.2)
        arc(50, 40, 23.5, 200, 140, g(C(0xFF5A8AE8)).alpha(0.6), 1.2)
        at(50, 32) {
            wheel(11); at(0, 0, 1, 0) { scaled(0.45, 1) { ring(0, 0, 11, g(P.goldLight), 1) } }
            for i in cfUntil(0, 12) { let a = i * CGFloat.pi / 6; circle(cos(a) * 11, sin(a) * 11, 0.9, g(P.white)); circle(cos(a) * 11, sin(a) * 11, 0.4, g(P.lapis)) }
        }
        at(24, 40, 0.6) { wheel(8, P.goldDeep) }
        at(76, 40, 0.6) { wheel(8, P.goldDeep) }
        case "DAN":
        rect(0, 0, 100, h, d(lerp(C(0xFF5A4636), C(0xFF2E241C), 0.35)))
        fill(path { pb in pb.m(36, 0); pb.l(64, 0); pb.l(60, 8); pb.l(40, 8); pb.z() }, d(Sky.DAY.top))
        fill(path { pb in pb.m(40, 8); pb.l(60, 8); pb.l(84, h); pb.l(16, h); pb.z() }, g(P.goldLight).alpha(0.3))
        at(50, 40, 0.9) { angel(P.white, P.lapis) }
        at(50, 64, 0.9) { figure(P.white, P.crimson) }
        at(24, 66, 1) { lion() }
        at(78, 66, 1) { scaled(-1, 1) { lion() } }
        case "S3Y":
        rect(0, 0, 100, h, d(C(0xFF3A2620)))
        for row in cfRange(0, 8) { for i in cfRange(0, 7) { rect(i * 14 - (row % 2) * 7, row * 7, 13.4, 6.4, d(C(0xFF6E3A2A)), 0.4) } }
        fill(path { pb in pb.m(18, h); pb.l(18, 30); pb.q(50, 4, 82, 30); pb.l(82, h); pb.z() }, g(P.flame))
        for i in cfRange(0, 6) { at(22 + i * 9.5, 66, 1.3 + (i % 2) * 0.3) { flame() } }
        for i in cfRange(0, 2) { at(36 + i * 10, 54, 0.9) { figure(P.white, [P.lapis, P.crimson, C(0xFF3E8F7A)][i]) } }
        at(68, 56, 0.75) { angel(P.white, P.lapis) }
        for i in cfRange(0, 8) { circle(24 + i * 7, 18 + (i % 3) * 4, 0.7, g(C(0xFFBFE6FF)).alpha(0.8)) }
        case "SUS":
        sky(Sky.DAY)
        ground(40, C(0xFF9FCF7F), C(0xFF5E9A4E))
        at(24, 52, 1.1) { tree(C(0xFF6E9A4E)) }
        at(76, 52, 1.2) { tree(P.leafDark) }
        oval(50, 62, 44, 12, d(C(0xFF5FB2DE)))
        oval(50, 62, 40, 9, d(C(0xFF8ACBEA)))
        for i in cfRange(0, 3) { at(32 + i * 12, 52, 0.45) { lily() } }
        at(50, 48, 0.8) { figure(P.white, P.lapis) }
        case "BEL":
        sky(Sky.SUNSET)
        at(76, 50, 1.2) { ziggurat(C(0xFFB08A5A)) }
        ground(50, C(0xFFCDB58A), C(0xFFA58A5A))
        rect(0, 50, 100, 18, d(C(0xFFE6DCCB)).alpha(0.55))
        for i in cfRange(0, 4) { oval(20 + i * 8, 60 - (i % 2) * 3, 2.2, 3.8, d(P.stoneDark)); for t in cfRange(0, 2) { circle(19.3 + i * 8 + t * 0.7, 57.6 - (i % 2) * 3, 0.35, d(P.stoneDark)) }}
        at(34, 46, 1.1) { serpent() }
        at(58, 44, 0.7) { lamp() }
        case "HOS":
        sky(Sky.DAWN)
        sun(50, 46, 7, P.flameCore)
        hills(46, 3, 0.3, C(0xFF8FB07A))
        ground(50, C(0xFF9FCF7F), C(0xFF5E9A4E))
        at(50, 60, 1.4) { lily() }
        for (x, y) in ([(44, 26), (56, 22), (47, 34), (58, 32), (40, 36)] as [(CGFloat, CGFloat)]) { fill(path { pb in pb.m(x, y - 2); pb.q(x + 1.2, y, x, y + 1); pb.q(x - 1.2, y, x, y - 2); pb.z() }, g(C(0xFFCDEBFF))) }
        at(20, 64, 0.9) { sheaf() }
        vine(66, 100, 58)
        at(80, 60, 0.5) { grapes() }
        at(26, 18, 0.5) { dove() }
        case "JOL":
        sky(Sky.STORM)
        cloud(30, 10, 9, C(0xFF6E6A62)); cloud(70, 12, 10, C(0xFF7A766E))
        for i in cfRange(0, 14) { line(10 + i * 6, 20, 6 + i * 6, 40, d(C(0xFFB8D0E0)).alpha(0.55), 0.4) }
        fill(path { pb in pb.m(54, 0); pb.l(66, 0); pb.l(80, 46); pb.l(40, 46); pb.z() }, g(P.goldLight).alpha(0.25))
        hills(44, 3, 0.6, C(0xFF8A9A5A))
        ground(48, C(0xFFC8B060), C(0xFF8A7A3A))
        let r = KRandom(53)
        for _ in cfUntil(0, 26) { at(r.nextFloat() * 50, 22 + r.nextFloat() * 24, 0.8, -15 + r.nextFloat() * 30) { locust() } }
        for i in cfRange(0, 12) { let x = 54 + i * 3.6; line(x, 58, x + 0.6, 50, g(P.wheat), 0.5); oval(x + 0.6, 49, 1.2, 2.6, g(P.wheat)) }
        case "AMO":
        sky(Sky.DESERT)
        hills(40, 4, 0.4, C(0xFFC8A06A))
        ground(48, C(0xFFE2C78F), C(0xFFC9A466))
        wall(10, 56, 56, 22)
        line(60, 4, 60, 18, d(P.wood), 0.8); line(56, 4, 64, 4, d(P.wood), 0.8)
        at(60, 46, 1.2) { plumbLine() }
        at(80, 62, 1.2) { basket() }
        at(14, 6, 0.3) { sun(0, 0, 10, P.goldLight) }
        case "OBA":
        sky(Sky.NIGHT)
        stars(50, 61, 50)
        fill(path { pb in pb.m(0, h); pb.l(0, 30); pb.l(8, 22); pb.l(14, 26); pb.l(22, 10); pb.l(30, 14); pb.l(36, 30); pb.l(46, 40); pb.l(56, 50); pb.l(56, h); pb.z() }, d(C(0xFFB0644A)))
        fill(path { pb in pb.m(100, h); pb.l(100, 36); pb.l(90, 30); pb.l(80, 40); pb.l(72, 50); pb.l(66, h); pb.z() }, d(C(0xFF9A5440)))
        rect(18, 34, 6, 10, d(C(0xFF6E3A2A)), 1)
        poly(d(C(0xFFC8805E)), 15, 34, 21, 28, 27, 34)
        at(24, 10, 0.7) { oval(0, 0, 12, 3, d(P.woodDark)); for i in cfRange(0, 2) { circle(-2 + i * 2, -1.4, 1.2, d(P.parchment)) }}
        at(56, 22, 0.9) { eagle() }
        sparkle(70, 8, 3, g(P.goldLight))
        case "JON":
        sky(Sky.TEAL)
        city(70, 98, 40, C(0xFFCDB58A), false, 29)
        sea(40)
        at(80, 38, 0.6) { boat() }
        at(40, 60, 1.4) { whale() }
        at(26, 38, 0.6) { figure(P.parchment, C(0xFF6E8A4A)) }
        cloud(20, 12, 5); cloud(60, 8, 4)
        case "MIC":
        sky(Sky.DAY)
        hills(42, 4, 0.3, C(0xFF8FB07A))
        ground(48, C(0xFF9FCF7F), C(0xFF6F9A55))
        at(24, 54, 1.05) { tree(C(0xFF5E8A3E)); for (x, y) in ([(-6, -22), (5, -26), (2, -18), (-2, -30)] as [(CGFloat, CGFloat)]) { circle(x, y, 1.6, g(C(0xFF6E3A5A))) }}
        vine(52, 98, 40)
        for i in cfRange(0, 2) { at(60 + i * 13, 46, 0.6) { grapes() } }
        at(54, 66, 1.1, -10) {
            line(-16, -10, 4, -2, d(P.wood), 1.2)
            poly(g(C(0xFFCAD1D9)), 2, -4, 12, 0, 2, 2)
            line(-14, -10, -16, -16, d(P.wood), 0.8)
        }
        at(80, 62, 0.6) { sheep() }
        case "NAM":
        sky(Sky.STORM)
        stroke(path { pb in pb.m(70, 0); pb.l(64, 12); pb.l(70, 14); pb.l(62, 28) }, g(P.goldLight), 0.9)
        city(6, 92, 42, C(0xFFC0A47A), false, 37)
        wall(4, 96, 50, 40)
        fill(path { pb in pb.m(40, 50); pb.l(40, 44); pb.q(46, 36, 52, 44); pb.l(52, 50); pb.z() }, d(C(0xFF3A3028)))
        sea(50, C(0xFF4C8FB0), C(0xFF2A5F7A))
        fill(path { pb in pb.m(40, 50); pb.c(30, 58, 30, 66, 20, h); pb.l(70, h); pb.c(60, 66, 58, 58, 52, 50); pb.z() }, g(P.foam).alpha(0.35))
        case "HAB":
        sky(Sky.DAWN)
        hills(46, 3, 0.4, C(0xFFB6A27A))
        ground(50, C(0xFFD8C08E), C(0xFFB89A62))
        wall(30, 76, 54, 42)
        at(50, 42) { tower(P.stone, 12, 24) }
        at(50, 18, 0.55) { figure(P.parchment, P.lapis) }
        at(80, 34, 0.8) { tablets() }
        at(16, 56, 0.9) { stroke(path { pb in pb.m(0, 0); pb.q(-1, -8, 0, -14) }, d(P.woodDark), 1.2); stroke(path { pb in pb.m(0, -10); pb.q(-6, -16, -9, -18) }, d(P.woodDark), 0.8); stroke(path { pb in pb.m(0, -12); pb.q(6, -18, 8, -22) }, d(P.woodDark), 0.8) }
        case "ZEP":
        sky(Sky.NIGHT)
        stars(30, 67, 30)
        city(4, 96, 52, C(0xFF9A8A7A), true, 43)
        ground(52, C(0xFF5A4E44), C(0xFF3A322C))
        for (x, y) in ([(22, 48), (48, 42), (74, 46)] as [(CGFloat, CGFloat)]) { at(x, y, 0.8) { lamp() } }
        at(80, 14, 0.8, -30) { trumpet() }
        case "HAG":
        sky(Sky.DAY)
        hills(40, 4, 0.5, C(0xFFB6C48F))
        ground(46, C(0xFFE2C78F), C(0xFFC9A466))
        for row in cfRange(0, 1) { for i in cfRange(0, (5 - row)) { rect(26 + row * 4 + i * 8, 56 - row * 4, 7.6, 3.8, d((((i + row) % 2 == 0) ? P.stone : P.stoneShade)), 0.4) } }
        rect(46, 44, 10, 4.4, d(P.stone), 0.4)
        at(52, 32, 1.4) { signetRing() }
        at(80, 50, 1) { for i in cfRange(0, 2) { rect(-9 + i * 1.5, -3 - i * 3, 18 - i * 3, 3, d(((i % 2 == 0) ? P.wood : lerp(P.wood, P.woodDark, 0.4))), 1.4) }}
        at(20, 52, 0.8) { cedar() }
        case "ZEC":
        sky(Sky.DAWN)
        sun(50, 14, 5, P.white)
        hills(40, 4, 0.3, C(0xFF9DB08A))
        city(56, 96, 42, P.stone, false, 47)
        wall(50, 100, 48, 38)
        fill(path { pb in pb.m(68, 48); pb.l(68, 42); pb.q(73, 36, 78, 42); pb.l(78, 48); pb.z() }, d(P.woodDark))
        ground(48, C(0xFFE2C78F), C(0xFFC9A466))
        at(18, 54, 0.8) { palm() }
        for i in cfRange(0, 3) { at(30 + i * 8, 66, 0.5, (i - 2) * 25) { palmFrond() } }
        at(42, 60, 1.1) { donkey() }
        case "MAL":
        sky(Sky.DAWN)
        hills(54, 3, 0.6, C(0xFF8E8A6E))
        at(50, 36) {
            sun(0, 0, 7, P.flameCore)
            at(0, 4, 0.9) { wings(P.goldLight, 1.1) }
            circle(0, 0, 7, g(P.flameCore))
        }
        at(76, 68, 1) {
            fill(path { pb in pb.m(-6, -8); pb.l(6, -8); pb.q(5, 0, 0, 0); pb.q(-5, 0, -6, -8); pb.z() }, d(C(0xFF7A6A5A)))
            oval(0, -8, 11, 2.4, g(P.gold)); at(0, -8, 0.5) { flame() }
        }
        // The Gospels.
        case "MAT":
        sky(Sky.NIGHT)
        stars(44, 71, 44)
        fill(path { pb in pb.m(50, 10); pb.l(38, 52); pb.l(62, 52); pb.z() }, g(P.goldLight).alpha(0.22))
        star8(50, 12, 7, g(P.white))
        hills(52, 4, 0.7, C(0xFF3E4A3E))
        fill(path { pb in pb.m(36, 54); pb.l(36, 42); pb.l(50, 34); pb.l(64, 42); pb.l(64, 54); pb.z() }, d(C(0xFF7A5A3A)))
        rect(42, 44, 16, 10, g(C(0xFFFFD58A)))
        oval(50, 52, 6, 2, d(P.wood)); circle(50, 50.5, 1.4, g(P.white))
        at(16, 58, 0.6) { sheep() }
        at(82, 60, 0.65) { sheep() }
        city(70, 98, 52, C(0xFF8A7A6A), true, 53)
        case "MRK":
        sky(Sky.DESERT)
        sun(80, 16, 6, P.white)
        hills(42, 6, 0.4, C(0xFFD09A5E))
        ground(48, P.sand, P.sandDeep)
        fill(path { pb in pb.m(0, 60); pb.c(30, 56, 60, 64, 100, 58); pb.l(100, 64); pb.c(60, 70, 30, 62, 0, 66); pb.z() }, d(C(0xFF4C9FC8)))
        at(46, 50, 2) { lion() }
        at(46, 30, 0.9) { wings(P.goldLight, 0.7) }
        at(84, 54, 0.7) { palm() }
        case "LUK":
        rect(0, 0, 100, h, d(lerp(C(0xFF7A9AD0), C(0xFFFFE6C0), 0.35)))
        fill(path { pb in pb.m(66, 0); pb.l(78, 0); pb.l(46, 58); pb.l(38, 54); pb.z() }, g(P.goldLight).alpha(0.45))
        at(70, 12, 0.6, 30) { dove() }
        columns(2, 14, 86, 58, 20)
        stroke(path { pb in pb.m(11, 17); pb.q(50, 0, 89, 17) }, d(P.stone), 3)
        ground(58, C(0xFFCDB58A), C(0xFFA58A5A))
        at(40, 56, 1.3) { jar(C(0xFFDCC7A0)); at(0, -18, 0.8) { lily() } }
        at(70, 58, 1.1) { ox() }
        case "JHN":
        sky(Sky.DAWN)
        sun(50, 46, 8, P.white)
        hills(46, 5, 0.2, C(0xFF7A9A8A))
        sea(48, C(0xFF4CA0CF), C(0xFF2A5F96))
        fill(path { pb in pb.m(44, 48); pb.l(56, 48); pb.l(62, h); pb.l(38, h); pb.z() }, g(P.goldLight).alpha(0.35))
        at(26, 58, 0.7) { boat() }
        at(50, 24, 1.25) { eagle(C(0xFF8A5A2E)) }
        // The Church.
        case "ACT":
        rect(0, 0, 100, h, d(lerp(C(0xFFB2423A), C(0xFFFFD08A), 0.35)))
        sun(50, 0, 8, P.white)
        at(50, 12, 0.9) { dove() }
        for i in cfRange(0, 5) { let x = 16 + i * 13.6; let y: CGFloat = 34 + (((1 <= i && i <= 4) ? -4 : 0)); at(x, y + 4, 0.55) { flame() } }
        columns(5, 10, 90, 62, 44)
        ground(62, C(0xFFCDB58A), C(0xFFA58A5A))
        case "ROM":
        sky(Sky.SUNSET)
        sun(80, 30, 6, P.flameCore)
        for i in cfRange(0, 4) { fill(path { pb in pb.m(i * 22, 48); pb.l(i * 22, 30); pb.q(i * 22 + 11, 18, i * 22 + 22, 30); pb.l(i * 22 + 22, 48); pb.l(i * 22 + 18, 48); pb.l(i * 22 + 18, 32); pb.q(i * 22 + 11, 24, i * 22 + 4, 32); pb.l(i * 22 + 4, 48); pb.z() }, d(C(0xFFD09A6A))) }
        rect(0, 22, 100, 3, d(C(0xFFD09A6A)))
        ground(48, C(0xFFD8B88A), C(0xFFB0905A))
        at(50, 50, 1.6) { scroll(false) }
        at(76, 60, 0.7) { fill(path { pb in pb.m(0, 0); pb.q(-2, -8, 0, -14); pb.q(2, -8, 0, 0); pb.z() }, d(P.white)) }
        case "1CO":
        sky(Sky.GOLD)
        sun(50, 20, 6, P.white)
        vine(0, 100, 12)
        at(44, 48, 1.5) { chalice() }
        at(66, 50, 1.2) { bread() }
        rect(14, 50, 72, 2.4, d(P.crimson), 1)
        at(24, 50, 0.5) { grapes() }
        case "2CO":
        rect(0, 0, 100, h, d(lerp(C(0xFF3B3266), C(0xFF8E6A8E), 0.35)))
        stars(20, 79, 30)
        for i in cfRange(0, 8) { let a = (-160 + i * 17.5) * CGFloat.pi / 180; fill(path { pb in pb.m(50, 26); pb.l(50 + cos(a) * 60, 26 + sin(a) * 60); pb.l(50 + cos(a + 0.08) * 60, 26 + sin(a + 0.08) * 60); pb.z() }, g(P.goldLight).alpha(0.25)) }
        at(50, 52, 1.6) { jar(C(0xFFB0704A)) }
        fill(path { pb in pb.m(46, 23); pb.l(54, 23); pb.l(52, 28); pb.l(48, 28); pb.z() }, g(P.flameCore))
        ground(52, C(0xFF5A4636), C(0xFF3A2E24))
        case "GAL":
        sky(Sky.DAY)
        hills(46, 5, 0.3, C(0xFF8FB07A))
        ground(52, C(0xFF9FCF7F), C(0xFF6F9A55))
        stroke(path { pb in pb.m(50, h); pb.c(50, 60, 46, 40, 50, 22) }, d(P.woodDark), 2)
        vine(4, 50, 30); vine(50, 96, 30)
        vine(14, 86, 16)
        for (x, y) in ([(18, 38), (34, 36), (66, 36), (82, 38), (26, 24), (50, 22), (74, 24)] as [(CGFloat, CGFloat)]) { at(x, y, 0.65) { grapes(((x.cfInt % 3 == 0) ? C(0xFF7FA04A) : P.grape)) } }
        case "EPH":
        rect(0, 0, 100, h, d(lerp(C(0xFF2D4F9E), C(0xFFE6C78A), 0.35)))
        for i in cfRange(0, 5) { rect(-2 + i * 20, 8, 4, 50, d(C(0xFFE8DCC0)).alpha(0.5)) }
        at(50, 44, 1.5) { shield(P.crimson) }
        at(26, 44, 1.3) { helmet() }
        at(76, 50, 1.2, 15) { sword() }
        ground(56, C(0xFFCDB58A), C(0xFFA58A5A))
        at(50, 60, 0.5) { rect(-22, -2, 44, 3, d(P.wood), 1) }
        case "PHP":
        sky(Sky.DAWN)
        sun(74, 44, 6, P.flameCore)
        hills(44, 4, 0.2, C(0xFF9DB08A))
        ground(48, C(0xFFD8B88A), C(0xFFB0905A))
        fill(path { pb in pb.m(60, 48); pb.l(66, 48); pb.l(50, h); pb.l(20, h); pb.z() }, d(C(0xFFE8D2A6)))
        for i in cfRange(0, 3) { line(62 - i * 10, 48 + i * 10, 70 - i * 12, 48 + i * 10, d(P.white).alpha(0.5), 0.5) }
        at(40, 24, 1.3) { laurel() }
        at(84, 48, 0.8) { rect(-4, -6, 8, 6, d(P.stone)); line(0, -6, 0, -24, d(P.wood), 0.8); poly(d(P.crimson), 0, -24, 8, -21, 0, -18) }
        case "COL":
        rect(0, 0, 100, h, d(lerp(C(0xFF3A4A9E), C(0xFF10163A), 0.45)))
        stars(60, 83, h)
        at(50, 32) {
            scaled(1, 0.35) { ring(0, 0, 26, g(P.goldLight).alpha(0.6), 0.6); ring(0, 0, 34, g(P.goldLight).alpha(0.35), 0.4) }
            circle(0, 0, 9, d(C(0xFF4C8FC0)))
            fill(path { pb in pb.m(-6, -4); pb.q(-2, -7, 2, -4); pb.q(4, 0, 0, 2); pb.q(-5, 3, -6, -4); pb.z() }, d(C(0xFF6FAF55)))
            at(0, -9, 0.7) { cross() }
        }
        for i in cfRange(0, 3) { let a = i * CGFloat.pi / 2 + 0.4; sparkle(50 + cos(a) * 30, 32 + sin(a) * 18, 2.4, g(P.white)) }
        case "1TH":
        sky(Sky.DAWN)
        sun(50, 40, 9, P.white)
        cloud(20, 30, 7); cloud(80, 28, 8); cloud(50, 50, 9, C(0xFFFFEBD0))
        at(64, 18, 1.2, -25) { trumpet() }
        city(4, 96, 70, C(0xFFCDB58A), false, 59)
        ground(70, C(0xFFB6A27A), C(0xFF8E7A58))
        case "2TH":
        sky(Sky.GOLD)
        for i in cfRange(0, 3) { cloud(12 + i * 26, 12 + (i % 2) * 4, 4.5, C(0xFFFFF2D6)) }
        ground(58, C(0xFFD9C29A), C(0xFFB89A62))
        for x in ([30, 70] as [CGFloat]) { rect(x - 4, 18, 8, 40, d(P.stone)); rect(x - 6, 15, 12, 4, d(P.stoneShade)); rect(x - 6, 56, 12, 3, d(P.stoneShade)); for j in cfRange(0, 2) { line(x - 2 + j * 2, 20, x - 2 + j * 2, 55, d(P.stoneShade), 0.4) }}
        at(50, 40, 1.2) { scroll() }
        at(50, 54, 0.9) { scroll(false) }
        case "1TI":
        sky(Sky.DAY)
        hills(48, 4, 0.4, C(0xFF9DC08A))
        ground(54, C(0xFFA6D67E), C(0xFF6FAF55))
        at(50, 54, 1) {
            rect(-16, -16, 32, 16, d(P.stone))
            rect(-6, -28, 12, 12, d(P.stone))
            fill(path { pb in pb.m(-7, -28); pb.q(-7, -38, 0, -38); pb.q(7, -38, 7, -28); pb.z() }, g(P.gold))
            at(0, -38, 0.45) { cross() }
            fill(path { pb in pb.m(-3, 0); pb.l(-3, -7); pb.q(0, -11, 3, -7); pb.l(3, 0); pb.z() }, d(P.woodDark))
            for x in ([-11, 8] as [CGFloat]) { rect(x, -12, 3, 5, g(P.goldLight), 1.5) }
            poly(d(P.crimson), -18, -16, 0, -22, 18, -16)
        }
        at(80, 56, 1.1) { line(0, 0, 0, -26, g(P.gold), 1.2); arc(-3, -26, 3, 180, 200, g(P.gold), 1.2) }
        at(20, 62, 0.7) { sheep() }
        case "2TI":
        rect(0, 0, 100, h, d(lerp(C(0xFF3A2E3A), C(0xFF7A5A4A), 0.35)))
        rect(56, 6, 30, 22, d(C(0xFF6F8CC9)))
        sun(70, 26, 4, P.flameCore)
        rect(56, 16, 30, 1.2, d(P.woodDark)); rect(70.4, 6, 1.2, 22, d(P.woodDark))
        rect(0, 50, 100, 4, d(P.wood))
        at(30, 50, 1) { rect(-2.5, -14, 5, 14, d(P.parchment)); at(0, -14, 0.6) { flame() }; oval(0, 0, 12, 2.4, g(P.goldDeep)) }
        at(58, 46, 1.1) { crown() }
        at(80, 50, 0.8) { scroll(false) }
        at(80, 45, 0.7) { scroll(false) }
        case "TIT":
        sky(Sky.TEAL)
        sun(20, 22, 5, P.flameCore)
        sea(48)
        fill(path { pb in pb.m(44, 50); pb.c(52, 36, 70, 30, 100, 34); pb.l(100, 54); pb.c(80, 56, 60, 54, 44, 50); pb.z() }, d(C(0xFFC8A06A)))
        at(76, 36, 1.1) { lighthouse() }
        at(30, 62, 0.9) { ship() }
        cloud(46, 10, 4)
        case "PHM":
        sky(Sky.DAWN)
        ground(58, C(0xFFD9C29A), C(0xFFB89A62))
        rect(30, 10, 40, 48, d(P.stone))
        fill(path { pb in pb.m(38, 58); pb.l(38, 26); pb.q(50, 14, 62, 26); pb.l(62, 58); pb.z() }, g(P.flameCore))
        fill(path { pb in pb.m(62, 58); pb.l(62, 26); pb.l(70, 30); pb.l(70, 62); pb.z() }, d(P.wood))
        at(30, 66, 1, -6) { chain(4) }
        at(54, 68, 1, 8) { chain(4) }
        at(42, 30, 0.5) { heartShape(g(P.crimson)) }
        case "HEB":
        sky(Sky.NIGHT)
        stars(70, 89, h)
        fill(path { pb in pb.m(64, 0); pb.l(100, 0); pb.l(100, 46); pb.q(84, 30, 64, 0); pb.z() }, d(P.crimson).alpha(0.6))
        at(50, 50, 1.5) { anchor() }
        for i in cfRange(0, 5) { let a = CGFloat.pi * (1.1 + i * 0.16); circle(50 + cos(a) * 34, 30 + sin(a) * 24, 1.4, g(P.goldLight)) }
        case "JAS":
        sky(Sky.STORM)
        cloud(30, 12, 8, C(0xFF8A8A92)); cloud(72, 10, 9, C(0xFF9A9AA2))
        for i in cfRange(0, 16) { line(14 + i * 5, 20, 11 + i * 5, 40, d(C(0xFFCCE0F0)).alpha(0.6), 0.4) }
        sun(88, 30, 4, P.flameCore)
        arc(50, 58, 34, 200, 140, g(C(0xFFFFD08A)).alpha(0.5), 0.8)
        ground(46, C(0xFF8A6A4A), C(0xFF5A4636))
        for row in cfRange(0, 3) { for i in cfRange(0, 9) { let x = 6 + i * 10 + row * 2; let y = 50 + row * 8; line(x, y, x, y - 3 - row, d(P.leafLight), 0.5); oval(x - 1, y - 3 - row, 2, 1, d(P.leafLight)); oval(x + 1, y - 2.5 - row, 2, 1, d(P.leaf)) } }
        at(82, 54, 0.9) { figure(C(0xFF8E7A62), nil, true) }
        case "1PE":
        sky(Sky.DAY)
        hills(56, 3, 0.4, C(0xFF9DC08A))
        let stones = [P.stone, P.stoneShade, C(0xFFD6C49E)]
        for i in cfRange(0, 10) {
            let a = CGFloat.pi * (1 + i / 10)
            at(50 + cos(a) * 26, 50 + sin(a) * 26, 1, i * 18 - 90) { rect(-3, -4, 6, 8, d(stones[i % 3]), 0.6) }
        }
        rect(20, 50, 6, 10, d(P.stoneShade)); rect(74, 50, 6, 10, d(P.stoneShade))
        at(50, 24) { rect(-3.6, -4.6, 7.2, 9.2, g(P.gold), 0.8); at(0, 3, 0.4) { cross(P.white) } }
        ground(60, C(0xFFA6D67E), C(0xFF6FAF55))
        for i in cfRange(0, 2) { at(38 + i * 12, 66, 0.6) { sheep(i != 1) } }
        case "2PE":
        sky(Sky.NIGHT)
        stars(40, 97, 40)
        star8(64, 30, 6, g(P.white))
        hills(46, 6, 0.5, C(0xFF2E2A3E))
        at(24, 58, 1) { lamp() }
        case "1JN":
        sky(Sky.ROSE)
        for i in cfRange(0, 15) { let a = i * CGFloat.pi / 8; fill(path { pb in pb.m(50, 32); pb.l(50 + cos(a) * 70, 32 + sin(a) * 70); pb.l(50 + cos(a + 0.12) * 70, 32 + sin(a + 0.12) * 70); pb.z() }, g(P.goldLight).alpha(0.25)) }
        at(50, 42, 1.3) { heartShape(g(P.crimson)) }
        at(50, 40, 1.0) { heartShape(g(C(0xFFE0505A))) }
        at(50, 28, 0.5) { flame() }
        hills(58, 2, 0.3, C(0xFFD9A0A0))
        case "2JN":
        sky(Sky.SUNSET)
        sun(20, 40, 5, P.flameCore)
        hills(46, 4, 0.6, C(0xFF8E7A62))
        ground(52, C(0xFF9FAF6F), C(0xFF6F8A4E))
        at(54, 56, 1.6) { house() }
        fill(path { pb in pb.m(51, 56); pb.l(57, 56); pb.l(64, h); pb.l(44, h); pb.z() }, g(P.goldLight).alpha(0.3))
        at(84, 56, 0.9) { cypress() }
        at(26, 58, 0.8) { figure(P.parchment, P.lapis); at(5, 1, 0.7) { figure(P.white, P.crimson) } }
        case "3JN":
        sky(Sky.DAWN)
        hills(40, 6, 0.4, C(0xFF9DB08A))
        ground(46, C(0xFFA6C67E), C(0xFF6F9A55))
        fill(path { pb in pb.m(64, 46); pb.c(58, 54, 76, 60, 60, 70); pb.c(52, 76, 56, 80, 50, h); pb.l(70, h); pb.c(70, 80, 66, 76, 72, 70); pb.c(86, 60, 66, 54, 68, 46); pb.z() }, d(C(0xFFE8D2A6)))
        at(34, 48, 1) { house() }
        at(42, 30) { line(0, 0, 0, 6, d(P.woodDark), 0.4); rect(-1.5, 6, 3, 4, g(P.flame), 0.6) }
        at(64, 66, 1) { figure(P.parchment, C(0xFF6E4B2A), true) }
        at(74, 62, 0.9) { figure(P.white, P.lapis, true) }
        case "JUD":
        sky(Sky.NIGHT)
        stars(50, 101, 40)
        for i in cfRange(0, 4) { let x = 16 + i * 17; let y = 12 + (i % 3) * 7; stroke(path { pb in pb.m(x, y); pb.q(x - 6, y + 3, x - 12, y + 1) }, g(P.star).alpha(0.4), 0.6); circle(x, y, 1, g(P.star)) }
        star8(76, 10, 4, g(P.white))
        sea(44, C(0xFF2A3F6E), C(0xFF141E3E))
        fill(path { pb in pb.m(76, 44); pb.l(80, 44); pb.l(90, h); pb.l(66, h); pb.z() }, g(P.goldLight).alpha(0.2))
        at(36, 58, 0.9) { boat() }
        case "REV":
        sky(Sky.GOLD)
        sun(50, 14, 6, P.white)
        cloud(14, 46, 5, C(0xFFFFF2D6)); cloud(86, 46, 5, C(0xFFFFF2D6))
        at(50, 40) {
            wall(-30, 30, 0, -12, P.goldLight)
            for x in ([-24, -12, 0, 12, 24] as [CGFloat]) { fill(path { pb in pb.m(x - 2.4, 0); pb.l(x - 2.4, -5); pb.q(x, -9, x + 2.4, -5); pb.l(x + 2.4, 0); pb.z() }, g(C(0xFFFFF8E0))) }
            for (x, hh) in ([(-20, 22), (-8, 28), (8, 26), (20, 20)] as [(CGFloat, CGFloat)]) { rect(x - 3, -hh, 6, hh - 10, g(P.gold)); poly(g(P.goldLight), x - 3.6, -hh, x, -hh - 5, x + 3.6, -hh) }
        }
        for i in cfRange(0, 6) { let x = 14 + i * 12; at(x, 62, 0.42) { lampstand() } }
        ground(62, C(0xFFE6CF9A), C(0xFFC9A466))
        default: return false
        }
        return true
    }
}

/** The books that have their own scene: the whole canon of every tradition. */
let bookArtBooks: Set<String> = ["GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "1ES", "EZR", "NEH", "TOB", "JDT", "EST", "ESG", "1MA", "2MA", "3MA", "4MA", "PSA", "PS2", "MAN", "JOB", "PRO", "ECC", "SNG", "WIS", "SIR", "ISA", "JER", "LAM", "BAR", "EZK", "DAN", "S3Y", "SUS", "BEL", "HOS", "JOL", "AMO", "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL", "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH", "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS", "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV"]

/**
 * The painted scene of `book` behind its card on the Bible grid (BookCardArt.kt). It is decoration only: VoiceOver
 * skips it and reads the card's name. At night (a dark palette) the scene turns to dusk.
 */
struct BookArtView: View {
    @Environment(\.agape) private var theme
    let book: String

    var body: some View {
        let night = theme.colors.isDark
        Canvas(rendersAsynchronously: true) { ctx, size in BookArtPainter.paint(book, night: night, in: ctx, size: size) }
            .accessibilityHidden(true)
    }
}

/** The veil under a book card's name: one flat layer of the card's own colour, so the name always reads. */
enum BookCardVeil {
    /** How much of the card colour lies over the picture under the name, chapter count and progress bar. */
    static let alpha = 0.9

    static func color(_ surface: Color) -> Color { surface.opacity(alpha) }

    /** What the veil looks like over a `backdrop` pixel of the picture (source-over in sRGB, as Compose's compositeOver). */
    static func over(_ surface: Color, _ backdrop: Color) -> Color {
        let env = EnvironmentValues()
        let s = surface.resolve(in: env), b = backdrop.resolve(in: env)
        let a = alpha * Double(s.opacity)
        func mix(_ x: Float, _ y: Float) -> Double { Double(x) * a + Double(y) * (1 - a) }
        return Color(.sRGB, red: mix(s.red, b.red), green: mix(s.green, b.green), blue: mix(s.blue, b.blue), opacity: 1)
    }
}
