import Foundation

/** Where a piece of regalia is, relative to its resting place in the eagle's claws or above its heads. */
struct Regalia: Equatable {
    var x, y, rotation, scale, alpha: Double
}

/** How far each toe and thumb is still open, in degrees around its ankle (0 = clamped shut). */
struct Claws: Equatable {
    var leftToes, leftThumb, rightToeTop, rightToesBottom, rightThumb: Double
}

struct EagleFrame {
    var overlayAlpha, stageScale: Double
    /** 0 white engraving, 1 soft golden glow, 2 strong golden glow. */
    var gold: Double
    var ambientAlpha, ambientScale: Double
    var sword, orb, crown: Regalia
    var claws: Claws
    /** The crown's own blaze, and its ruby lit red, 0 to 1. */
    var crownIgnite, crownRuby: Double
    var haloAlpha, haloScale, haloRotation: Double
    var sidePulse, sidePulseScale, crownPulse, crownPulseScale, shieldPulse, shieldPulseScale: Double
    var wingLift, rays, flash, coreScale, veil: Double
}

/**
 * The choreography of the double-headed eagle, shown when someone switches to the Eastern Orthodox Church
 * (EagleTimeline.kt, the same scenes and times): the engraved eagle with the IC XC NI KA medallion warms to gold,
 * sword and orb glide into the claws on a slight arc and the claws clamp shut, the Byzantine crown descends last and
 * blazes with its ruby, the wings lift a little, light rays, then a golden bloom. Times in ms; positions in the
 * prototype's 420 × 420 SVG units.
 */
enum EagleTimeline {
    static let totalMs = 5300.0
    /**
     * The choreography is designed over `totalMs` but plays in `playMs` (1.5 s), `speed` times faster, so switching
     * Church never keeps anyone waiting long; a tap still skips it, and Reduce Motion replaces it with a fade.
     * (PLAY_MS and SPEED in EagleTimeline.kt)
     */
    static let playMs = 1500.0
    static var speed: Double { totalMs / playMs }
    /** How long a moment of the design really takes on screen. */
    static func realMs(_ designMs: Double) -> Double { designMs / speed }
    /** The app switches to the Eastern Orthodox tradition here, while the black overlay fully covers it. */
    static let swapMs = 700.0
    static let skipFadeMs = 360.0
    /** Sword and orb lie in the claws and the claws have clamped shut: a light tick. */
    static let regaliaSetMs = 2170.0
    /** The crown has settled: a firmer click, and the gold flares. */
    static let crownSetMs = 3100.0
    /** The crown blazes and its ruby lights, just before it has fully settled. */
    static let crownIgniteMs = 3030.0
    static let fadeOutMs = 4500.0
    /** How far each wing lifts as the crown settles, in degrees. */
    static let wingLift = 5.0

    static func frame(_ ms: Double, skippedAt: Double? = nil) -> EagleFrame {
        let t = min(max(ms, 0), totalMs)
        let seg = Ease.seg, lerp = sacredLerp

        // 1 · Calm fade-in of the engraved eagle, then the gold ignites in the lines.
        let overlayIn = seg(t, 0, 500, Ease.outQuad)
        let stageIn = seg(t, 0, 800, Ease.outQuad)
        let goldSoft = seg(t, 600, 1300, Ease.inOutQuad)
        let auraIn = seg(t, 600, 1300, Ease.outQuad)

        // 2 · Sword and orb glide into the claws, the orb a beat after the sword; the claws clamp shut around them.
        let sword = seg(t, 1150, 1950, Ease.outCubic)
        let orb = seg(t, 1230, 2030, Ease.outCubic)
        let leftClaw = seg(t, 1730, 2110, Ease.outCubic)
        let rightClaw = seg(t, 1790, regaliaSetMs, Ease.outCubic)
        let sidesUp = seg(t, 1790, 2140, Ease.outQuad)
        let sidesDown = seg(t, 2140, 2590, Ease.inOutQuad)

        // 3 · The crown descends last; the whole emblem flares to strong gold and the wings lift.
        let crown = seg(t, 2350, crownSetMs + 50, Ease.outCubic)
        let goldStrong = seg(t, 3000, 3600, Ease.inOutQuad)
        let ignite = seg(t, crownIgniteMs, crownIgniteMs + 450, Ease.outQuad)
        let halo = seg(t, crownIgniteMs, crownIgniteMs + 650, Ease.outCubic)
        let crownPulse = seg(t, 3050, 3450, Ease.outQuad)
        let shieldPulse = seg(t, 3120, 3650, Ease.outQuad)
        let pulsesOut = seg(t, 3600, 4000, Ease.inOutQuad)
        let auraOpen = seg(t, 3120, 3900, Ease.outQuad)
        let swell = seg(t, 3120, 4000, Ease.inOutQuad)
        let lift = seg(t, 3050, 3700, Ease.outCubic)
        let rays = seg(t, 3150, 3900, Ease.outQuad)

        // 4 · Golden bloom, then everything fades to reveal the app.
        let flash = seg(t, 3700, 4400, Ease.inOutQuad)
        let core = seg(t, 3700, 4500, Ease.outQuad)
        let veil = seg(t, 4000, 4450, Ease.inOutQuad)
        let fadeOut = seg(t, fadeOutMs, totalMs, Ease.outQuad)
        let skipFade = skippedAt.map { seg(ms, $0, $0 + skipFadeMs, Ease.outQuad) } ?? 0

        return EagleFrame(
            overlayAlpha: overlayIn * (1 - fadeOut) * (1 - skipFade),
            stageScale: lerp(lerp(0.94, 1, stageIn), 1.05, swell),
            gold: goldSoft + goldStrong,
            ambientAlpha: lerp(lerp(0, 0.34, auraIn), 0.78, auraOpen),
            ambientScale: lerp(lerp(0.72, 0.9, auraIn), 1.18, auraOpen),
            sword: Regalia(x: lerp(-74, 0, sword), y: lerp(38, 0, sword) - 16 * sin(.pi * sword),
                           rotation: lerp(-18, 0, sword), scale: lerp(0.88, 1, sword), alpha: sword),
            orb: Regalia(x: lerp(74, 0, orb), y: lerp(34, 0, orb) - 16 * sin(.pi * orb),
                         rotation: lerp(16, 0, orb), scale: lerp(0.85, 1, orb), alpha: orb),
            crown: Regalia(x: 0, y: lerp(-76, 0, crown), rotation: 0, scale: lerp(0.88, 1, crown), alpha: crown),
            claws: Claws(leftToes: lerp(38, 0, leftClaw), leftThumb: lerp(-28, 0, leftClaw), rightToeTop: lerp(-36, 0, rightClaw),
                         rightToesBottom: lerp(32, 0, rightClaw), rightThumb: lerp(24, 0, rightClaw)),
            crownIgnite: ignite,
            crownRuby: ignite,
            haloAlpha: 0.88 * halo,
            haloScale: lerp(0.7, 1, halo),
            haloRotation: lerp(-12, 0, halo) + (halo > 0 ? (t - crownIgniteMs) * 0.0025 : 0),
            sidePulse: 0.85 * sidesUp * (1 - sidesDown),
            sidePulseScale: lerp(lerp(0.45, 1.25, sidesUp), 1.5, sidesDown),
            crownPulse: 0.95 * crownPulse * (1 - pulsesOut),
            crownPulseScale: lerp(0.45, 1.38, crownPulse),
            shieldPulse: 0.9 * shieldPulse * (1 - pulsesOut),
            shieldPulseScale: lerp(0.45, 1.4, shieldPulse),
            wingLift: wingLift * lift,
            rays: rays,
            flash: flash,
            coreScale: lerp(0.45, 1.6, core),
            veil: 0.58 * veil
        )
    }

    static func isFinished(_ ms: Double, _ skippedAt: Double?) -> Bool {
        ms >= totalMs || (skippedAt.map { ms >= $0 + skipFadeMs } ?? false)
    }
}
