import SwiftUI

/**
 * The double-headed eagle transition for switching to the Eastern Orthodox Church, drawn natively (EagleTransition.kt):
 * pitch black, the engraved eagle with IC XC NI KA on its breast turning to glowing amber-gold, sword and orb gliding
 * into its claws as they clamp shut, the Byzantine crown descending and blazing with its ruby, and a golden bloom that
 * fades to reveal the app. `onSwap` is called once while the screen is fully covered; `onDone` when the overlay has
 * gone. A tap skips to a short fade-out.
 */
struct EagleTransition: View {
    let onSwap: () -> Void
    let onDone: () -> Void
    @State private var clock = SacredClock()

    private static let box = 420.0
    private static let shoulderLeft = CGPoint(x: 174, y: 172)
    private static let shoulderRight = CGPoint(x: 246, y: 172)
    private static let ankleLeft = CGPoint(x: 114, y: 309)
    private static let ankleRight = CGPoint(x: 306, y: 309)
    private static let crownOrigin = CGPoint(x: 210, y: 65)
    private static let crownNear = SacredColor(1, 238 / 255, 165 / 255)
    private static let crownFar = SacredColor(1, 164 / 255, 24 / 255, 0.92)
    private static let ruby = SacredColor(argb: 0xFFE61E2A)
    private static let rubyGlow = SacredColor(1, 45 / 255, 58 / 255, 0.95)

    var body: some View {
        let f = EagleTimeline.frame(clock.ms, skippedAt: clock.skippedAt)
        let look = Sacred.engraving(f.gold)
        let crownLook = look.ignited(f.crownIgnite, near: Self.crownNear, far: Self.crownFar, farRadius: 22)
        let rubyLook = crownLook.jewel(Self.ruby, Self.rubyGlow, f.crownRuby)
        SacredOverlay(alpha: f.overlayAlpha, clock: clock) {
            GeometryReader { geo in
                let size = geo.size
                let stage = min(size.width * 0.88, 380, size.height * 0.62)
                ZStack {
                    Canvas { ctx, size in
                        if f.ambientAlpha > 0 {
                            ctx.aura(CGPoint(x: size.width / 2, y: size.height / 2),
                                     size.width * 1.40 / 2 * Sacred.sqrt2 * f.ambientScale,
                                     size.height * 1.10 / 2 * Sacred.sqrt2 * f.ambientScale, f.ambientAlpha)
                        }
                        ctx.vignette(size)
                        ctx.rays(size, alpha: f.rays, ms: clock.ms)
                    }
                    ZStack {
                        Canvas { ctx, size in pulses(ctx, size, f) }
                        if f.haloAlpha > 0 {
                            EngravedArt(art: EagleArt.haloRays, look: look)
                                .scaleEffect(f.haloScale, anchor: anchor(CGPoint(x: 210, y: 56)))
                                .rotationEffect(.degrees(f.haloRotation), anchor: anchor(CGPoint(x: 210, y: 56)))
                                .opacity(f.haloAlpha)
                        }
                        piece(EagleArt.leftWing, look, origin: Self.shoulderLeft, rotation: f.wingLift, stage: stage)
                        piece(EagleArt.rightWing, look, origin: Self.shoulderRight, rotation: -f.wingLift, stage: stage)
                        EngravedArt(art: EagleArt.tailAndLegs, look: look)
                        // The rear thumbs sit behind sword and orb; toes in front of them. All turn shut around the ankles.
                        piece(EagleArt.leftThumb, look, origin: Self.ankleLeft, rotation: f.claws.leftThumb, stage: stage)
                        piece(EagleArt.rightThumb, look, origin: Self.ankleRight, rotation: f.claws.rightThumb, stage: stage)
                        EngravedArt(art: EagleArt.body, look: look)
                        piece(EagleArt.sword, look, origin: CGPoint(x: 108, y: 312), pose: f.sword, stage: stage)
                        piece(EagleArt.leftToes, look, origin: Self.ankleLeft, rotation: f.claws.leftToes, stage: stage)
                        EngravedArt(art: EagleArt.leftAnkle, look: look)
                        piece(EagleArt.orb, look, origin: CGPoint(x: 328, y: 306), pose: f.orb, stage: stage)
                        piece(EagleArt.rightToeTop, look, origin: Self.ankleRight, rotation: f.claws.rightToeTop, stage: stage)
                        piece(EagleArt.rightToesBottom, look, origin: Self.ankleRight, rotation: f.claws.rightToesBottom, stage: stage)
                        EngravedArt(art: EagleArt.rightAnkle, look: look)
                        piece(EagleArt.crown, crownLook, origin: Self.crownOrigin, pose: f.crown, stage: stage)
                        piece(EagleArt.crownRuby, rubyLook, origin: Self.crownOrigin, pose: f.crown, stage: stage)
                    }
                    .frame(width: stage, height: stage)
                    .scaleEffect(f.stageScale)

                    if f.flash > 0 {
                        Canvas { ctx, size in ctx.bloom(size, coreScale: f.coreScale, veil: f.veil) }
                            .opacity(f.flash)
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .task {
            await clock.run(
                swapMs: EagleTimeline.swapMs, speed: EagleTimeline.speed,
                cues: [SacredCue(atMs: EagleTimeline.regaliaSetMs, firm: false), SacredCue(atMs: EagleTimeline.crownSetMs, firm: true)],
                finished: EagleTimeline.isFinished, onSwap: onSwap, onDone: onDone
            )
        }
    }

    private func anchor(_ p: CGPoint) -> UnitPoint { UnitPoint(x: p.x / Self.box, y: p.y / Self.box) }

    /** One movable piece of the 420 × 420 emblem, turned and moved around `origin` (in SVG units). */
    @ViewBuilder
    private func piece(_ art: SacredArt, _ look: Engraving, origin: CGPoint, rotation: Double = 0, pose: Regalia? = nil, stage: Double) -> some View {
        if pose.map({ $0.alpha > 0 }) ?? true {
            let unit = stage / Self.box
            EngravedArt(art: art, look: look)
                .scaleEffect(pose?.scale ?? 1, anchor: anchor(origin))
                .rotationEffect(.degrees(rotation + (pose?.rotation ?? 0)), anchor: anchor(origin))
                .offset(x: (pose?.x ?? 0) * unit, y: (pose?.y ?? 0) * unit)
                .opacity(pose?.alpha ?? 1)
        }
    }

    /** The small golden flares where sword and orb settle, above the crown and behind the breast medallion. */
    private func pulses(_ ctx: GraphicsContext, _ size: CGSize, _ f: EagleFrame) {
        let s = size.width
        func pulse(_ cx: Double, _ cy: Double, _ box: Double, _ alpha: Double, _ scale: Double) {
            guard alpha > 0 else { return }
            let r = box / 2 * Sacred.sqrt2 * scale
            ctx.aura(CGPoint(x: cx, y: cy), r, r, alpha)
        }
        let side = 48.0
        pulse(0.14 * s + side, 0.64 * s + side, 96, f.sidePulse, f.sidePulseScale)
        pulse(s - 0.12 * s - side, 0.64 * s + side, 96, f.sidePulse, f.sidePulseScale)
        pulse(s / 2, 0.02 * s + 56, 112, f.crownPulse, f.crownPulseScale)
        pulse(s / 2, 0.51 * s, 176, f.shieldPulse, f.shieldPulseScale)
    }
}
