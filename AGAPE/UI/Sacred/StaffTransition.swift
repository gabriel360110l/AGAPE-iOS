import SwiftUI

/**
 * The Staff of Moses transition for switching to the Oriental Orthodox Church, drawn natively (StaffTransition.kt):
 * pitch black, the engraved staff with its Coptic trefoil cross, two serpents climbing the shaft and arching toward the
 * cross, the cross igniting, the serpents freezing with ruby eyes, the gems lighting up, and a golden bloom that fades
 * to reveal the app. `onSwap` is called once while the screen is fully covered; `onDone` when the overlay has gone.
 */
struct StaffTransition: View {
    let onSwap: () -> Void
    let onDone: () -> Void
    @State private var clock = SacredClock()

    private static let boxH = 480.0
    private static let crossY = 88.0 / boxH
    private static let headX = 180.0
    private static let headY = 240.0
    private static let ruby = SacredColor(argb: 0xFFE61E2A)
    private static let rubyGlow = SacredColor(1, 45 / 255, 58 / 255, 0.9)
    private static let emerald = SacredColor(argb: 0xFF00B87C)
    private static let emeraldGlow = SacredColor(0, 210 / 255, 145 / 255, 0.85)
    private static let eye = SacredColor(argb: 0xFFFF2436)
    private static let eyeGlow = SacredColor(1, 36 / 255, 54 / 255, 1)

    var body: some View {
        let f = StaffTimeline.frame(clock.ms, skippedAt: clock.skippedAt)
        let look = Sacred.engraving(f.gold)
        let serpents = Self.serpentBodies(f.headDist, f.swayPhase, f.swayAmp)
        SacredOverlay(alpha: f.overlayAlpha, clock: clock) {
            GeometryReader { geo in
                let size = geo.size
                let stageW = min(size.width * 0.82, 330, size.height * 0.62 * 0.75)
                let stageH = stageW * 4 / 3
                let unit = stageW / SerpentSpline.boxWidth
                ZStack {
                    Canvas { ctx, size in
                        if f.ambientAlpha > 0 {
                            ctx.aura(CGPoint(x: size.width / 2, y: size.height / 2),
                                     size.width * 1.40 / 2 * Sacred.sqrt2 * f.ambientScale,
                                     size.height * 1.10 / 2 * Sacred.sqrt2 * f.ambientScale, f.ambientAlpha)
                        }
                        ctx.vignette(size)
                    }
                    ZStack {
                        Canvas { ctx, size in
                            ctx.rays(size, alpha: f.rays, ms: clock.ms, origin: CGPoint(x: size.width / 2, y: size.height * Self.crossY),
                                     reach: size.height * 1.1)
                            pulses(ctx, size, f)
                        }
                        if f.haloAlpha > 0 {
                            EngravedArt(art: StaffArt.haloRays, look: look)
                                .scaleEffect(f.haloScale, anchor: UnitPoint(x: 0.5, y: Self.crossY))
                                .rotationEffect(.degrees(f.haloRotation), anchor: UnitPoint(x: 0.5, y: Self.crossY))
                                .opacity(f.haloAlpha)
                        }
                        Group {
                            EngravedArt(art: StaffArt.shaft, look: look)
                            EngravedArt(art: StaffArt.cross, look: look.ignited(f.ignite))
                            EngravedArt(art: StaffArt.rubies, look: look.jewel(Self.ruby, Self.rubyGlow, f.gems))
                            EngravedArt(art: StaffArt.emeralds, look: look.jewel(Self.emerald, Self.emeraldGlow, f.gems))
                        }
                        .offset(y: f.staffY * unit)
                        .opacity(f.staffAlpha)
                        if f.tongues > 0 { EngravedArt(art: Self.tonguesArt(f.tongues), look: look) }
                        if let s = serpents {
                            EngravedArt(art: s.bodies, look: look)
                            head(StaffArt.leftHead, StaffArt.leftEye, look, f, x: s.leftX, y: s.y, angle: s.leftAngle, unit: unit)
                            head(StaffArt.rightHead, StaffArt.rightEye, look, f, x: s.rightX, y: s.y, angle: s.rightAngle, unit: unit)
                        }
                        EngravedArt(art: StaffArt.calyx, look: look)
                            .offset(y: f.staffY * unit)
                            .opacity(f.staffAlpha)
                    }
                    .frame(width: stageW, height: stageH)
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
                swapMs: StaffTimeline.swapMs, speed: StaffTimeline.speed,
                cues: [SacredCue(atMs: StaffTimeline.serpentsRiseMs, firm: false), SacredCue(atMs: StaffTimeline.freezeMs, firm: true)],
                finished: StaffTimeline.isFinished, onSwap: onSwap, onDone: onDone
            )
        }
    }

    /** A serpent's head (and its eye) moved from its drawing point to the end of the spine and turned along it. */
    private func head(_ art: SacredArt, _ eyeArt: SacredArt, _ look: Engraving, _ f: StaffFrame, x: Double, y: Double, angle: Double,
                      unit: Double) -> some View {
        let anchor = UnitPoint(x: Self.headX / SerpentSpline.boxWidth, y: Self.headY / Self.boxH)
        return ZStack {
            EngravedArt(art: art, look: look)
            EngravedArt(art: eyeArt, look: look.jewel(Self.eye, Self.eyeGlow, f.eyes))
        }
        .rotationEffect(.degrees(angle), anchor: anchor)
        .offset(x: (x - Self.headX) * unit, y: (y - Self.headY) * unit)
    }

    /** Both serpents' bodies for one moment, and where their heads go. */
    private struct Serpents {
        let bodies: SacredArt
        let leftX, rightX, y, leftAngle, rightAngle: Double
    }

    private static func serpentBodies(_ headDist: Double, _ swayPhase: Double, _ swayAmp: Double) -> Serpents? {
        let spine = SerpentSpline.spine(headDist, swayPhase: swayPhase, swayAmp: swayAmp)
        guard let pose = SerpentSpline.headPose(spine) else { return nil }
        var marks: [SacredMark] = []
        for mirror in [false, true] {
            func x(_ v: Double) -> Double { mirror ? SerpentSpline.boxWidth - v : v }
            var outline = Path(), ridge = Path(), scales = Path()
            for (i, p) in spine.enumerated() {
                let o = CGPoint(x: x(p.x + p.nx * p.width), y: p.y + p.ny * p.width)
                let r = CGPoint(x: x(p.x - p.nx * p.width * 0.35), y: p.y - p.ny * p.width * 0.35)
                if i == 0 { outline.move(to: o); ridge.move(to: r) } else { outline.addLine(to: o); ridge.addLine(to: r) }
                // Engraved curved scale chevrons every second segment.
                if (2...(SerpentSpline.segments - 2)).contains(i) && i % 2 == 0 {
                    scales.move(to: CGPoint(x: x(p.x + p.nx * p.width * 0.85), y: p.y + p.ny * p.width * 0.85))
                    scales.addQuadCurve(to: CGPoint(x: x(p.x - p.nx * p.width * 0.85), y: p.y - p.ny * p.width * 0.85),
                                        control: CGPoint(x: x(p.x - p.tx * p.width * 0.55), y: p.y - p.ty * p.width * 0.55))
                }
            }
            for p in spine.reversed() { outline.addLine(to: CGPoint(x: x(p.x - p.nx * p.width), y: p.y - p.ny * p.width)) }
            outline.closeSubpath()
            marks.append(SacredMark(path: outline, width: 2.1, alpha: 1, stroke: .ink, fill: .black))
            marks.append(SacredMark(path: ridge, width: 0.95, alpha: 0.68, stroke: .ink, fill: nil))
            marks.append(SacredMark(path: scales, width: 1.05, alpha: 0.84, stroke: .ink, fill: nil))
        }
        return Serpents(bodies: SacredArt(width: SerpentSpline.boxWidth, height: boxH, marks: marks),
                        leftX: pose.x, rightX: SerpentSpline.boxWidth - pose.x, y: pose.y,
                        leftAngle: pose.angle, rightAngle: 180 - pose.angle)
    }

    /** The forked tongues, drawn out from the mouth up to `reveal` of their length (the prototype's dash trick). */
    private static func tonguesArt(_ reveal: Double) -> SacredArt {
        if reveal >= 1 { return StaffArt.tongues }
        let marks = StaffArt.tongues.marks.map { m in
            SacredMark(path: m.path.trimmedPath(from: 0, to: reveal), width: m.width, alpha: m.alpha * 0.95 * min(1, reveal * 4),
                       stroke: m.stroke, fill: m.fill)
        }
        return SacredArt(width: StaffArt.tongues.width, height: StaffArt.tongues.height, marks: marks)
    }

    /** The golden flares beside the frozen serpents and around the igniting cross. */
    private func pulses(_ ctx: GraphicsContext, _ size: CGSize, _ f: StaffFrame) {
        let w = size.width, h = size.height
        func pulse(_ cx: Double, _ cy: Double, _ box: Double, _ alpha: Double, _ scale: Double) {
            guard alpha > 0 else { return }
            let r = box / 2 * Sacred.sqrt2 * scale
            ctx.aura(CGPoint(x: cx, y: cy), r, r, alpha)
        }
        let side = 64.0
        pulse(0.10 * w + side, 0.24 * h + side, 128, f.sidePulse, f.sidePulseScale)
        pulse(w - 0.10 * w - side, 0.24 * h + side, 128, f.sidePulse, f.sidePulseScale)
        pulse(w / 2, 0.03 * h + 96, 192, f.crossPulse, f.crossPulseScale)
    }
}
