import Foundation

/**
 * Where one key's collar is: offset from the door's centre (pt), its tilt while flying, its quarter turn in the lock
 * around the keyhole (degrees), size, alpha, and how far the blade is in the door (0 outside, 1 all the way in).
 */
struct KeyPose: Equatable {
    var x, y, rotation, turn, scale, alpha, insert: Double
}

struct PortaSantaFrame {
    var overlayAlpha: Double
    /** The door with its portal: settles from 0.96 to 1, then swells to 1.07 as the leaves open. */
    var doorScale: Double
    /** 0 white engraving, 1 soft golden glow, 2 strong golden glow. */
    var gold: Double
    /** How far the rubies and emeralds of tiara and keys have lit up. */
    var gems: Double
    var ambientAlpha, ambientScale: Double
    /** The dark round backing behind the emblem. */
    var backdrop: Double
    /** Opacity of the door leaves' panels and studs. */
    var panels: Double
    var tiaraY, tiaraAlpha, cordAlpha, cordScale: Double
    var silver, goldKey: KeyPose
    var lockRing, lockRingScale, lockGlow, lockGlowScale: Double
    var seam, seamWidth: Double
    /** The gilded catchlight on the leaves' inner edges. */
    var edges: Double
    var innerLight, innerRaysRotation, innerRaysScale: Double
    var motes: Double
    /** Per mote, how far it has risen (0 to 1). */
    var moteRise: [Double]
    var doorAngle, flash, coreScale, veil: Double
}

/**
 * The choreography of the Porta Santa, shown when someone switches to the Catholic Church (PortaSantaTimeline.kt,
 * the same scenes and times): the black engraved Holy Door in its portal, the crossed keys of Peter under the
 * jewelled tiara, the keys fly into the locks on an arc and turn with a detent, the lock rings spread, a golden seam
 * and gilded edges, the doors open on rays and rising motes, then a golden bloom. Times in ms, distances in pt.
 */
enum PortaSantaTimeline {
    static let totalMs = 6090.0
    /**
     * The choreography is designed over `totalMs` but plays in `playMs` (3.5 s), `speed` times faster: calm and
     * unhurried. A tap skips it, and Reduce Motion replaces it with a fade.
     * (PLAY_MS and SPEED in PortaSantaTimeline.kt)
     */
    static let playMs = 3500.0
    static var speed: Double { totalMs / playMs }
    /** How long a moment of the design really takes on screen. */
    static func realMs(_ designMs: Double) -> Double { designMs / speed }
    /** The app switches to the Catholic tradition here, while the black overlay fully covers it. */
    static let swapMs = 700.0
    static let skipFadeMs = 360.0
    /** The keys sit fully in the locks: a light tick. */
    static let keysSeatedMs = 2600.0
    /** The keys have turned over in the locks: a firmer click. */
    static let locksOpenMs = 3120.0
    static let doorsStartMs = 3540.0
    static let doorsEndMs = 4790.0
    static let fadeOutMs = 5290.0
    /** How far the leaves swing, in degrees. */
    static let doorSwing = 108.0
    /** Keyholes sit this far left and right of the door's centre line. */
    static let keyholeX = 26.0
    /** The round opening of the keyhole above the door's centre line (26 pt down a 64 pt plate). */
    static let keyholeY = -6.0
    /** Number of light motes rising behind the doors. */
    static let motes = 10

    /** Runs a touch past the end and settles back, like a lock's detent. */
    static func backOut(_ f: Double) -> Double {
        let s = 1.05, g = f - 1
        return 1 + (s + 1) * g * g * g + s * g * g
    }

    static func frame(_ ms: Double, skippedAt: Double? = nil) -> PortaSantaFrame {
        let t = min(max(ms, 0), totalMs)
        let seg = Ease.seg, lerp = sacredLerp

        // 1 · Calm fade-in of the closed door and the crossed keys, then the gold and the jewels light up.
        let overlayIn = seg(t, 0, 500, Ease.outQuad)
        let doorIn = seg(t, 0, 750, Ease.outQuad)
        let goldSoft = seg(t, 700, 1300, Ease.inOutQuad)
        let gems = seg(t, 700, 1150, Ease.inOutQuad)
        let auraIn = seg(t, 700, 1400, Ease.outQuad)

        // 2 · Cord and tiara lift away, the backing fades, the panels brighten, the keys fly to the locks.
        let cord = seg(t, 1350, 1770, Ease.inOutQuad)
        let tiara = seg(t, 1350, 2000, Ease.inOutQuad)
        let backdrop = seg(t, 1350, 1950, Ease.outQuad)
        let panels = seg(t, 1350, 2100, Ease.outQuad)
        let fly = seg(t, 1400, 2180, Ease.inOutCubic)
        // 3 · Keys slide in, then make a quarter turn in the locks with a small detent.
        let insert = seg(t, 2180, keysSeatedMs, Ease.inOutQuad)
        let turn = seg(t, keysSeatedMs, locksOpenMs, backOut)
        // Unlock: full golden ignition, the lock rings spread and the locks flare.
        let goldStrong = seg(t, 2920, 3500, Ease.inOutQuad)
        let ringUp = seg(t, 2920, 3280, Ease.outQuad)
        let ringDown = seg(t, 3280, 3620, Ease.inQuad)
        let glowUp = seg(t, 2940, 3280, Ease.outQuad)
        let glowDown = seg(t, 3280, 3640, Ease.inOutQuad)
        // 4 · The seam cracks with light, the edges catch it, the sanctuary lights up and the doors swing open.
        let seam = seg(t, 3360, 3780, Ease.inQuad)
        let edges = seg(t, 3360, 3710, Ease.outQuad)
        let inner = seg(t, 3360, 3910, Ease.outQuad)
        let motesIn = seg(t, 3460, 4060, Ease.outQuad)
        let rays = seg(t, 3460, 5060, Ease.outQuad)
        let auraOpen = seg(t, 3460, 4360, Ease.outQuad)
        let doors = seg(t, doorsStartMs, doorsEndMs, Ease.inOutQuad)
        let out = seg(t, doorsStartMs, 4040, Ease.inQuad)

        // Everything is placed by the key's collar. Crossed (fly 0): both keys through the papal cord, gold 40° over
        // silver -40°. Arrived (fly 1): upright right under each keyhole. Seated (insert 1): the collar in the middle of
        // the keyhole, the blade inside the door.
        var x = lerp(-16.8, -keyholeX, fly)
        x = lerp(x, -keyholeX, insert)
        // A slight lift on the way, so the keys swoop rather than slide.
        var y = lerp(28.1, 71.5, fly) - 10 * sin(.pi * fly)
        y = lerp(y, keyholeY, insert)
        var scale = lerp(0.86, 0.42, fly)
        scale = lerp(scale, 0.40, insert)
        let tilt = lerp(40, 0, fly)
        // Gold opens the left lock and silver the right one; both bows swing outwards.
        let goldKey = KeyPose(x: x, y: y, rotation: tilt, turn: 90 * turn, scale: scale, alpha: 1 - out, insert: insert)
        let silver = KeyPose(x: -x, y: y, rotation: -tilt, turn: -90 * turn, scale: scale, alpha: 1 - out, insert: insert)

        // 5 · Warm golden bloom over the whole screen, then everything fades to reveal the app.
        let flash = seg(t, 4340, 5040, Ease.inOutQuad)
        let core = seg(t, 4340, 5190, Ease.outQuad)
        let veil = seg(t, 4790, 5240, Ease.inOutQuad)
        let fadeOut = seg(t, fadeOutMs, totalMs, Ease.inOutCubic)
        let skipFade = skippedAt.map { seg(ms, $0, $0 + skipFadeMs, Ease.outQuad) } ?? 0

        return PortaSantaFrame(
            overlayAlpha: overlayIn * (1 - fadeOut) * (1 - skipFade),
            doorScale: lerp(lerp(0.96, 1, doorIn), 1.07, doors),
            gold: goldSoft + goldStrong,
            gems: gems,
            ambientAlpha: lerp(lerp(0, 0.34, auraIn), 0.82, auraOpen),
            ambientScale: lerp(lerp(0.72, 0.9, auraIn), 1.2, auraOpen),
            backdrop: 0.92 * (1 - backdrop),
            panels: lerp(0.44, 0.88, panels),
            tiaraY: lerp(-112, -148, tiara),
            tiaraAlpha: 1 - tiara,
            cordAlpha: 1 - cord,
            cordScale: lerp(0.94, 0.9, cord),
            silver: silver,
            goldKey: goldKey,
            lockRing: ringUp * (1 - ringDown),
            lockRingScale: lerp(lerp(0.45, 1.55, ringUp), 2.1, ringDown),
            lockGlow: glowUp * (1 - glowDown),
            lockGlowScale: lerp(lerp(0.4, 1.45, glowUp), 1.8, glowDown),
            seam: seam,
            seamWidth: lerp(1, 4.5, seam),
            edges: edges,
            innerLight: inner,
            innerRaysRotation: 18 * rays,
            innerRaysScale: lerp(0.85, 1.15, rays),
            motes: 0.9 * motesIn,
            moteRise: (0..<motes).map { i in seg(t, 3460 + 40 * Double(i), 4960 + 40 * Double(i), Ease.outQuad) },
            doorAngle: doorSwing * doors,
            flash: flash,
            coreScale: lerp(0.45, 1.62, core),
            veil: 0.58 * veil
        )
    }

    static func isFinished(_ ms: Double, skippedAt: Double?) -> Bool {
        ms >= totalMs || (skippedAt.map { ms >= $0 + skipFadeMs } ?? false)
    }
}
