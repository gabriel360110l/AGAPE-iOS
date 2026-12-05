import Foundation

struct StaffFrame {
    var overlayAlpha, stageScale, staffY, staffAlpha: Double
    /** How far up the climb the serpents' heads are, in SVG units along SerpentSpline. */
    var headDist, swayPhase, swayAmp: Double
    /** 0 white engraving, 1 soft golden glow, 2 strong golden glow. */
    var gold: Double
    /** The cross's own blaze, the gems, the serpents' ruby eyes and how far the tongues are out, each 0 to 1. */
    var ignite, gems, eyes, tongues: Double
    var haloAlpha, haloScale, haloRotation, ambientAlpha, ambientScale: Double
    var crossPulse, crossPulseScale, sidePulse, sidePulseScale: Double
    var rays, flash, coreScale, veil: Double
}

/**
 * The choreography of the Staff of Moses, shown when someone switches to the Oriental Orthodox Church
 * (StaffTimeline.kt, the same scenes and times): engraved staff and Coptic cross appear, two serpents climb the staff
 * in a zigzag and arch toward the cross, the cross ignites, the serpents freeze with ruby eyes and tongues, the gems
 * light, golden bloom. Times in ms; offsets in the prototype's 360 × 480 SVG units.
 */
enum StaffTimeline {
    static let totalMs = 5400.0
    /**
     * The choreography is designed over `totalMs` but plays in `playMs` (1.5 s), `speed` times faster, so switching
     * Church never keeps anyone waiting long; a tap still skips it, and Reduce Motion replaces it with a fade.
     * (PLAY_MS and SPEED in StaffTimeline.kt)
     */
    static let playMs = 1500.0
    static var speed: Double { totalMs / playMs }
    /** How long a moment of the design really takes on screen. */
    static func realMs(_ designMs: Double) -> Double { designMs / speed }
    /** The app switches to the Oriental Orthodox tradition here, while the black overlay fully covers it. */
    static let swapMs = 700.0
    static let skipFadeMs = 360.0
    /** The serpents' heads come up into view at the foot of the staff: a light tick. */
    static let serpentsRiseMs = 900.0
    /** The cross ignites and the serpents freeze: a firmer click. */
    static let igniteMs = 2550.0
    static let freezeMs = 2620.0
    static let fadeOutMs = 4600.0
    /** The serpents' living sway while they climb, in SVG units. */
    static let sway = 4.2

    static func frame(_ ms: Double, skippedAt: Double? = nil) -> StaffFrame {
        let t = min(max(ms, 0), totalMs)
        let seg = Ease.seg, lerp = sacredLerp

        // 1 · Staff and cross rise into view in white line-art.
        let overlayIn = seg(t, 0, 450, Ease.outQuad)
        let staffIn = seg(t, 0, 850, Ease.outCubic)
        // 2 · The serpents climb, zigzagging up the shaft, and arch toward the cross.
        let climb = seg(t, 650, igniteMs, Ease.inOutQuad)
        let auraIn = seg(t, 1500, 2600, Ease.outQuad)
        // 3 · The cross ignites; the serpents freeze, eyes turn ruby, tongues flick out; gems light up.
        let ignite = seg(t, igniteMs, igniteMs + 300, Ease.outQuad)
        let goldSoft = seg(t, igniteMs - 50, igniteMs + 450, Ease.inOutQuad)
        let gems = seg(t, igniteMs, igniteMs + 450, Ease.inOutQuad)
        let crossPulseUp = seg(t, igniteMs, igniteMs + 450, Ease.outQuad)
        let halo = seg(t, igniteMs, igniteMs + 650, Ease.outCubic)
        let settle = seg(t, freezeMs, freezeMs + 180, Ease.outCubic)
        let eyes = seg(t, freezeMs, freezeMs + 350, Ease.inOutQuad)
        let tongues = seg(t, freezeMs + 40, freezeMs + 460, Ease.outQuad)
        let sidesUp = seg(t, freezeMs + 40, freezeMs + 360, Ease.outQuad)
        let sidesDown = seg(t, freezeMs + 360, freezeMs + 780, Ease.inOutQuad)
        // 4 · The whole staff shines in strong gold, then blooms and fades to reveal the app.
        let goldStrong = seg(t, 3100, 3700, Ease.inOutQuad)
        let auraOpen = seg(t, 3100, 3900, Ease.outQuad)
        let swell = seg(t, 3100, 4000, Ease.inOutQuad)
        let crossPulseDown = seg(t, 3650, 4050, Ease.inOutQuad)
        let rays = seg(t, 3100, 3900, Ease.outQuad)
        let flash = seg(t, 3800, 4500, Ease.inOutQuad)
        let core = seg(t, 3800, 4600, Ease.outQuad)
        let veil = seg(t, 4100, 4550, Ease.inOutQuad)
        let fadeOut = seg(t, fadeOutMs, totalMs, Ease.outQuad)
        let skipFade = skippedAt.map { seg(ms, $0, $0 + skipFadeMs, Ease.outQuad) } ?? 0

        return StaffFrame(
            overlayAlpha: overlayIn * (1 - fadeOut) * (1 - skipFade),
            stageScale: lerp(lerp(0.95, 1, staffIn), 1.05, swell),
            staffY: lerp(18, 0, staffIn),
            staffAlpha: staffIn,
            headDist: SerpentSpline.totalLength * climb,
            swayPhase: .pi * 5.5 * climb,
            swayAmp: sway * (1 - settle),
            gold: goldSoft + goldStrong,
            ignite: ignite, gems: gems, eyes: eyes, tongues: tongues,
            haloAlpha: 0.9 * halo,
            haloScale: lerp(0.72, 1, halo),
            haloRotation: lerp(-12, 0, halo) + (halo > 0 ? (t - igniteMs) * 0.0025 : 0),
            ambientAlpha: lerp(lerp(0, 0.28, auraIn), 0.82, auraOpen),
            ambientScale: lerp(lerp(0.72, 0.88, auraIn), 1.22, auraOpen),
            crossPulse: crossPulseUp * (1 - crossPulseDown),
            crossPulseScale: lerp(0.45, 1.55, crossPulseUp),
            sidePulse: 0.85 * sidesUp * (1 - sidesDown),
            sidePulseScale: lerp(lerp(0.45, 1.3, sidesUp), 1.55, sidesDown),
            rays: rays, flash: flash,
            coreScale: lerp(0.45, 1.62, core),
            veil: 0.58 * veil
        )
    }

    static func isFinished(_ ms: Double, _ skippedAt: Double?) -> Bool {
        ms >= totalMs || (skippedAt.map { ms >= $0 + skipFadeMs } ?? false)
    }
}

struct SpinePoint { var x, y, tx, ty, nx, ny, width: Double }
struct HeadPose { var x, y, angle: Double }

/**
 * The path the serpents climb on the Staff of Moses, from the prototype: a Catmull-Rom spline that zigzags up the
 * shaft from below, then sweeps out into the arch with the head facing the cross; sampled by arc length, so the
 * serpent moves at an even speed (SerpentSpline.kt). The right serpent is the mirror image (x → 360 − x).
 */
enum SerpentSpline {
    static let boxWidth = 360.0
    static let segments = 34

    private static let points: [Double] = [
        180, 518, // Off-bottom entry
        146, 462, // Zig left
        212, 410, // Zag right across the staff
        146, 358,
        210, 308,
        150, 262, // Round the knop
        174, 218, // Into the lotus calyx: where the tail finally rests
        124, 218, // Sweeps outward
        74, 192,
        68, 144, // High outer bend
        98, 112, // Hood crest
        132, 124, // Neck curving toward the cross
        145, 132, // Head facing the cross
    ]
    private static let tailRestIndex = 6.0
    private static let steps = 280

    private struct Table { var s: [Double] = [], x: [Double] = [], y: [Double] = [], total = 0.0, arch = 0.0 }

    private static let table: Table = {
        var table = Table()
        let maxT = Double(points.count / 2 - 1)
        var length = 0.0, calyx = 0.0, px = 0.0, py = 0.0
        for k in 0...steps {
            let t = Double(k) / Double(steps) * maxT
            let (x, y) = pointAt(t)
            if k > 0 { length += hypot(x - px, y - py) }
            if t <= tailRestIndex + 0.02 { calyx = length }
            table.s.append(length); table.x.append(x); table.y.append(y)
            px = x; py = y
        }
        table.total = length
        table.arch = length - calyx
        return table
    }()

    /** Length of the whole climb, and of the arched body that stays visible once the serpent is up. */
    static var totalLength: Double { table.total }
    static var archLength: Double { table.arch }

    private static func pointAt(_ t: Double) -> (Double, Double) {
        let maxIdx = points.count / 2 - 1
        let c = min(max(t, 0), Double(maxIdx) - 0.0001)
        let i = Int(c)
        let u = c - Double(i)
        func px(_ k: Int) -> Double { points[2 * min(max(k, 0), maxIdx)] }
        func py(_ k: Int) -> Double { points[2 * min(max(k, 0), maxIdx) + 1] }
        func cr(_ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double) -> Double {
            0.5 * (2 * p1 + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u * u * u)
        }
        return (cr(px(i - 1), px(i), px(i + 1), px(i + 2)), cr(py(i - 1), py(i), py(i + 1), py(i + 2)))
    }

    /** Point, unit tangent and unit normal at arc length `s`. */
    static func sample(_ s: Double) -> SpinePoint {
        let tb = table
        let c = min(max(s, 0), tb.total)
        var lo = 0, hi = steps
        while lo < hi - 1 {
            let mid = (lo + hi) / 2
            if tb.s[mid] < c { lo = mid } else { hi = mid }
        }
        let spanRaw = tb.s[hi] - tb.s[lo]
        let span = spanRaw > 0 ? spanRaw : 1
        let f = (c - tb.s[lo]) / span
        let dx = tb.x[hi] - tb.x[lo], dy = tb.y[hi] - tb.y[lo]
        let lenRaw = hypot(dx, dy)
        let len = lenRaw > 0 ? lenRaw : 1
        return SpinePoint(x: tb.x[lo] + dx * f, y: tb.y[lo] + dy * f, tx: dx / len, ty: dy / len, nx: -dy / len, ny: dx / len, width: 0)
    }

    /** The left serpent's spine when its head is `headDist` along the climb; empty while too little has come up. */
    static func spine(_ headDist: Double, swayPhase: Double, swayAmp: Double) -> [SpinePoint] {
        let tail = max(0, headDist - archLength)
        let visible = headDist - tail
        if visible < 6 { return [] }
        return (0...segments).map { i in
            let u = Double(i) / Double(segments) // 0 tail, 1 neck
            let p = sample(tail + u * visible)
            let wave = sin(u * .pi * 2.4 - swayPhase) * swayAmp * sin(u * .pi)
            // Tapered tail, full arched body, sculpted neck.
            let width = 3.2 + pow(max(sin(min(1, u * 1.06) * .pi * 0.88), 0), 0.72) * 11.2
            return SpinePoint(x: p.x + p.nx * wave, y: p.y + p.ny * wave, tx: p.tx, ty: p.ty, nx: p.nx, ny: p.ny, width: width)
        }
    }

    /** Where the left head sits and which way it points (degrees), taken from the end of the spine. */
    static func headPose(_ spine: [SpinePoint]) -> HeadPose? {
        guard spine.count >= 3 else { return nil }
        let head = spine[spine.count - 1], before = spine[spine.count - 3]
        return HeadPose(x: head.x, y: head.y, angle: atan2(head.y - before.y, head.x - before.x) * 180 / .pi)
    }
}
