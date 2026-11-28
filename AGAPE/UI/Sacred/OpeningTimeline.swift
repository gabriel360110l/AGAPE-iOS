import Foundation

struct OpeningLayout {
    var w, h, sceneW, cx, midX, midY, rightX, rightY, leftX, leftY, tombW, tombH, tombBottom: Double
}

struct OpeningFrame {
    var overlayAlpha: Double
    /** Black fading away at the very start. */
    var fadeIn: Double
    var title, titleIntro: Double
    /** The tomb opening: warmer light everywhere, 0 to 1. */
    var open: Double
    var midRiver, sideRiver: Double
    /** The red glow on the threshold where the rivers reach the tomb. */
    var blood: Double
    /** How far the stone has rolled, 0 to 1. */
    var stone: Double
    var tombLight, rumble, zoom, sceneDim: Double
    var dove: Bool
    var doveAlpha, climb, approach, glory, flap, hand, fold, tailSpread: Double
    /** The body rising on each downstroke, in wing lengths. */
    var bob: Double
    var pitch, roll, yaw: Double
    /** Warm light filling the screen at the end. */
    var flash: Double
    /** Time in seconds, for twinkling and flowing. */
    var seconds: Double
}

/**
 * The choreography of the AGAPE opening, shown once on the very first launch (OpeningTimeline.kt, the same scenes and
 * times): starry sky, A G A P E, three mountains with glowing crosses, red rivers flowing down to the tomb, the stone
 * rolling away, light streaming out, and the dove rising out of the tomb beating its wings, opening them wide in a
 * glory of light above the cross and gliding toward the viewer while warm light fills the screen. Times in ms.
 */
enum OpeningTimeline {
    static let totalMs = 8600.0
    static let skipFadeMs = 450.0
    /** The stone starts to roll: a firm click. */
    static let stoneMs = 3250.0
    /** The dove comes out of the tomb: a light tick. */
    static let doveMs = 4550.0
    private static let climbEndMs = 6350.0
    private static let glideEndMs = 6950.0
    private static let approachEndMs = 7850.0
    private static let f0 = 2.4, f1 = 1.7

    static func frame(_ ms: Double, skippedAt: Double? = nil) -> OpeningFrame {
        let t = min(max(ms, 0), totalMs) / 1000
        let open = inOutSine((t - 3.25) / 1.55)

        // The dove: wing beats slow from 2.4 to 1.7 a second while it climbs (phase in closed form, so the beat is the
        // same at any frame rate), then the wings stop and open wide.
        let start = doveMs / 1000, climbEnd = climbEndMs / 1000, glideEnd = glideEndMs / 1000
        let span = climbEnd - start
        let tt = min(max(t - start, 0), 10)
        let ttc = min(tt, span)
        let phase = 2 * .pi * (f0 * ttc + (f1 - f0) * ttc * ttc / (2 * span) + f1 * max(0, tt - span))
        let beat = 1 - smoothstep(climbEnd - 0.35, climbEnd + 0.25, t)
        let opened = smoothstep(climbEnd - 0.4, climbEnd + 0.3, t)
        let climb = inOutSine((t - start) / span)
        let approach = inQuart((t - glideEnd) / ((approachEndMs - glideEndMs) / 1000))

        let overlay = 1 - smoothstep(7.95, totalMs / 1000, t)
        let skipFade = skippedAt.map { 1 - min(max((ms - $0) / skipFadeMs, 0), 1) } ?? 1

        return OpeningFrame(
            overlayAlpha: overlay * skipFade,
            fadeIn: 1 - outCubic(t / 0.75),
            title: outQuint((t - 0.15) / 1.55) * (1 - smoothstep(6.0, 6.8, t)),
            titleIntro: outQuint((t - 0.15) / 1.55),
            open: open,
            midRiver: inOutCubic((t - 0.85) / 2.35),
            sideRiver: inOutCubic((t - 1.3) / 1.95),
            blood: outCubic((t - 3.05) / 0.55),
            stone: inOutCubic((t - 3.25) / 1.5),
            tombLight: outQuint((t - 3.35) / 1.45),
            rumble: smoothstep(3.25, 3.55, t) * (1 - smoothstep(4.25, 4.75, t)),
            zoom: 1 + inOutSine(t / (totalMs / 1000)) * 0.045,
            sceneDim: smoothstep(6.1, 7.0, t) * 0.35,
            dove: t >= start,
            doveAlpha: smoothstep(start, start + 0.35, t),
            climb: climb,
            approach: approach,
            glory: smoothstep(climbEnd - 0.3, climbEnd + 0.5, t),
            flap: lerp(0.36, 0.14, beat) + 0.62 * beat * sin(phase) + (1 - beat) * 0.03 * sin(t * 2.2),
            hand: 0.42 * beat * sin(phase - 0.9) - (1 - beat) * 0.18,
            fold: 0.75 * beat * pow(max(0, cos(phase)), 1.5),
            tailSpread: lerp(0.35, 1, opened),
            bob: -sin(phase) * 0.06 * beat,
            pitch: lerp(0.55, -0.2, opened) + approach * 0.35,
            roll: 0.16 * sin((t - start) * 1.6) * beat,
            yaw: -0.22 * cos(climb * .pi) * beat * (1 - climb),
            flash: inQuart((t - 7.0) / 0.85),
            seconds: t
        )
    }

    static func isFinished(_ ms: Double, skippedAt: Double?) -> Bool {
        ms >= totalMs || (skippedAt.map { ms >= $0 + skipFadeMs } ?? false)
    }

    /** Where the scene sits on a `w` × `h` screen (the prototype's getLayout). */
    static func layout(_ w: Double, _ h: Double) -> OpeningLayout {
        let sceneW = min(w, h * 0.56)
        let cx = w / 2
        return OpeningLayout(
            w: w, h: h, sceneW: sceneW, cx: cx,
            midX: cx, midY: h * 0.565,
            rightX: cx + sceneW * 0.39, rightY: h * 0.735,
            leftX: cx - sceneW * 0.39, leftY: h * 0.768,
            tombW: sceneW * 0.45, tombH: sceneW * 0.26, tombBottom: h * 0.918
        )
    }

    /** The dove's place on the screen and its size, in pt per wing length: from the tomb up to above the cross. */
    static func dovePose(_ f: OpeningFrame, _ l: OpeningLayout) -> DoveModel.Pose {
        let sx = l.cx - l.tombW * 0.04
        let sy = l.tombBottom - l.tombH * 0.42
        let ex = l.w / 2, ey = l.h * 0.37
        let c = f.climb
        let x = lerp(sx, ex, c) + sin(c * .pi) * l.sceneW * 0.10
        var y = lerp(sy, ey, 1 - pow(1 - c, 1.6))
        var scale = lerp(l.sceneW * 0.05, l.sceneW * 0.25, pow(c, 1.25))
        y = lerp(y, l.h * 0.44, f.approach)
        scale *= 1 + f.approach * 7
        y += f.bob * scale
        return DoveModel.Pose(flap: f.flap, hand: f.hand, fold: f.fold, spread: 1, tailSpread: f.tailSpread,
                              pitch: f.pitch, roll: f.roll, yaw: f.yaw, x: x, y: y, scale: scale)
    }

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    private static func clamp01(_ v: Double) -> Double { min(max(v, 0), 1) }
    static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = clamp01((x - e0) / (e1 - e0))
        return t * t * (3 - 2 * t)
    }
    static func outCubic(_ t: Double) -> Double { 1 - pow(1 - clamp01(t), 3) }
    static func outQuint(_ t: Double) -> Double { 1 - pow(1 - clamp01(t), 5) }
    static func inOutCubic(_ t: Double) -> Double {
        let x = clamp01(t)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }
    static func inOutSine(_ t: Double) -> Double { -(cos(.pi * clamp01(t)) - 1) / 2 }
    static func inQuart(_ t: Double) -> Double { pow(clamp01(t), 4) }
}
