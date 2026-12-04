import Foundation

/**
 * The choreography of the opening shown on every launch after the first (DailyOpeningTimeline.kt; the first launch has
 * the dove rising from the tomb, see AgapeOpening). It picks up from the launch screen (black, with the AGAPE logo)
 * and unfolds slowly, in about two seconds: the glow of the moment of the day comes up, golden rays open out behind
 * the Church's cross as it lights up with a soft halo and a few floating motes of light, a dove glides in one
 * unhurried arc over the cross, and the greeting of the moment of the day fades in underneath. Then it fades to Home:
 * after `playMs`, as soon as Home is ready (at most `maxWaitMs` later). Home loads beneath it all the while, and a tap
 * skips it at once. Pure, so it is unit-tested. Times in ms.
 */
enum DailyOpeningTimeline {
    /** The animation itself. */
    static let playMs = 1600.0
    /** The fade to Home after the animation: together about two seconds. */
    static let leaveMs = 380.0
    /** The fade after a tap. */
    static let skipMs = 180.0
    /** With Reduce Motion: the still picture only fades. */
    static let stillFadeMs = 300.0
    /** The longest wait for Home after the animation; after that Home shows and fills in by itself. */
    static let maxWaitMs = 1600.0

    /** The launch screen's logo giving way. */
    private static let logoOutMs = 380.0
    private static let doveFromMs = 300.0
    private static let doveToMs = 1450.0

    /**
     * The picture at `ms`; `leaveAt` is when the fade to Home began (nil while it has not), lasting `leaveMs`. With
     * `still` (Reduce Motion) it is the finished picture, and nothing drifts or shimmers.
     */
    static func frame(_ ms: Double, leaveAt: Double? = nil, leaveMs: Double = leaveMs, still: Bool = false) -> DailyFrame {
        let t = still ? playMs : ms
        let dove = inOutSine((t - doveFromMs) / (doveToMs - doveFromMs))
        // A few slow wing beats on the way up; the wings settle open, gliding, well before the dove arrives.
        let beat = 1 - smoothstep(0.5, 0.85, dove)
        let phase = 2 * Double.pi * 2.2 * (max(t - doveFromMs, 0) / 1000)
        let overlay: Double = leaveAt.map { 1 - smoothstep(0, 1, (ms - $0) / leaveMs) } ?? 1
        // After the animation, while Home is still being prepared, the light breathes gently.
        let breathe = t <= playMs ? 1 : 1 + 0.06 * (1 - cos((t - playMs) / 1000 * 2 * Double.pi)) / 2
        return DailyFrame(
            overlayAlpha: overlay,
            splashLogo: still ? 0 : 1 - smoothstep(0, logoOutMs, t),
            dawn: outCubic(t / 650),
            cross: outCubic((t - 220) / 620),
            ray: smoothstep(350, 1250, t),
            halo: smoothstep(600, 1350, t),
            motes: smoothstep(450, 1200, t),
            drift: still ? 0 : t / 1000,
            dove: dove,
            doveAlpha: smoothstep(doveFromMs, doveFromMs + 260, t),
            flap: beat * sin(phase) + (1 - beat) * 0.55,
            greeting: outCubic((t - 900) / 600),
            breathe: breathe
        )
    }

    /** When the fade to Home may begin: once the animation has played and Home is ready, or has been waited for long enough. */
    static func mayLeave(_ ms: Double, homeReady: Bool, still: Bool) -> Bool {
        let played = still ? 0 : playMs
        return ms >= played && (homeReady || ms >= played + maxWaitMs)
    }

    static func isFinished(_ ms: Double, leaveAt: Double?, leaveMs: Double) -> Bool {
        guard let leaveAt else { return false }
        return ms >= leaveAt + leaveMs
    }

    static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    static func outCubic(_ t: Double) -> Double { 1 - pow(1 - min(max(t, 0), 1), 3) }
    static func inOutSine(_ t: Double) -> Double { -(cos(Double.pi * min(max(t, 0), 1)) - 1) / 2 }
}

struct DailyFrame: Equatable {
    /** The whole opening over Home: 1 while it shows, 0 when Home is revealed. */
    var overlayAlpha: Double
    /** The launch screen's AGAPE logo, giving way to the cross. */
    var splashLogo: Double
    /** The light of the moment of the day coming up out of the launch screen's black. */
    var dawn: Double
    var cross: Double
    /** The golden rays opening out behind the cross. */
    var ray: Double
    /** The warm halo round the cross, which shimmers softly once it is lit. */
    var halo: Double
    /** The floating motes of light. */
    var motes: Double
    /** Seconds since the start (0 when still): drives the motes' drift and the shimmer. */
    var drift: Double
    /** How far along its arc the dove is, 0 to 1. */
    var dove: Double
    var doveAlpha: Double
    /** The wings: 1 raised, -1 lowered. */
    var flap: Double
    var greeting: Double
    var breathe: Double
}
