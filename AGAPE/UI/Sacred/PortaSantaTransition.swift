import SwiftUI

/**
 * The Holy Door transition for switching to the Catholic Church, drawn natively (PortaSantaTransition.kt): pitch
 * black, the engraved Holy Door in its classical portal, the jewelled tiara and the crossed keys of Peter, the keys
 * turning in the two locks, and the doors swinging open on golden rays and rising motes of light. `onSwap` is called
 * once while the screen is fully covered; `onDone` when the overlay has gone. A tap skips to a short fade-out.
 */
struct PortaSantaTransition: View {
    let onSwap: () -> Void
    let onDone: () -> Void
    @State private var clock = SacredClock()

    var body: some View {
        let f = PortaSantaTimeline.frame(clock.ms, skippedAt: clock.skippedAt)
        let look = Sacred.engraving(f.gold, baseInk: Sacred.whiteInk, baseDim: P.whiteDim, palette: P.gold)
        let silverLook = Sacred.engraving(f.gold, baseInk: P.silverInk, baseDim: P.silverDim, palette: P.gold)
        let goldLook = Sacred.engraving(f.gold, baseInk: P.goldInk, baseDim: P.goldDim, palette: P.gold)
        SacredOverlay(alpha: f.overlayAlpha, clock: clock) {
            GeometryReader { geo in
                let size = geo.size
                let doorW = min(size.width * 0.82, 316, size.height * 0.72 * (316 / 540))
                let doorH = doorW * (540 / 316)
                ZStack {
                    // Ambient golden backdrop and the dark vignette around it.
                    Canvas { ctx, size in
                        if f.ambientAlpha > 0 {
                            ctx.aura(CGPoint(x: size.width / 2, y: size.height / 2),
                                     size.width * 1.45 / 2 * Sacred.sqrt2 * f.ambientScale,
                                     size.height * 1.15 / 2 * Sacred.sqrt2 * f.ambientScale, f.ambientAlpha, stops: P.aura)
                        }
                        ctx.vignette(size, warmth: 0.04, darkAt: 0.74)
                    }

                    // The Holy Door in its engraved portal frame.
                    ZStack {
                        EngravedArt(art: PortaSantaArt.frame, look: look)
                            .frame(width: doorW * 1.12, height: doorH * 1.12)
                        ZStack {
                            if f.innerLight > 0 {
                                Canvas { ctx, size in Self.sanctuary(ctx, size, f) }.opacity(f.innerLight)
                            }
                            HStack(spacing: 0) {
                                leaf(left: true, f, look, width: doorW / 2, height: doorH)
                                leaf(left: false, f, look, width: doorW / 2, height: doorH)
                            }
                            if f.lockRing > 0 || f.lockGlow > 0 {
                                // The rings and the flare of both locks, over the whole door so they fade out freely.
                                Canvas { ctx, size in Self.lockLight(ctx, size, f) }
                            }
                            if f.seam > 0 {
                                Canvas { ctx, size in Self.seam(ctx, size, alpha: f.seam, widen: f.seamWidth) }
                            }
                        }
                        .frame(width: doorW, height: doorH)
                        .background(Color.black)
                        .clipped()
                        .overlay(Rectangle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    }
                    .frame(width: doorW, height: doorH)
                    .scaleEffect(f.doorScale)

                    // Papal emblem: dark backing, tiara, cord and the two keys of Peter.
                    if f.backdrop > 0 {
                        Canvas { ctx, size in Self.emblemBackdrop(ctx, size) }
                            .frame(width: 336, height: 336)
                            .opacity(f.backdrop)
                    }
                    if f.tiaraAlpha > 0 {
                        ZStack {
                            EngravedArt(art: PortaSantaArt.tiara, look: look)
                            EngravedArt(art: PortaSantaArt.tiaraRubies, look: look.jewel(P.ruby, P.rubyGlow, f.gems))
                            EngravedArt(art: PortaSantaArt.tiaraEmeralds, look: look.jewel(P.emerald, P.emeraldGlow, f.gems))
                        }
                        .frame(width: 128, height: 144)
                        .scaleEffect(0.96)
                        .opacity(f.tiaraAlpha)
                        .offset(y: f.tiaraY)
                    }
                    if f.cordAlpha > 0 {
                        EngravedArt(art: PortaSantaArt.cord, look: look)
                            .frame(width: 256, height: 256)
                            .scaleEffect(f.cordScale)
                            .opacity(f.cordAlpha)
                            .offset(y: 8)
                    }
                    if f.silver.alpha > 0 { key(PortaSantaArt.silverKey, PortaSantaArt.silverKeyRubies, f.silver, silverLook, f.gems, shaftX: 62.0 / 120) }
                    if f.goldKey.alpha > 0 { key(PortaSantaArt.goldKey, PortaSantaArt.goldKeyRubies, f.goldKey, goldLook, f.gems, shaftX: 58.0 / 120) }

                    // Full-screen golden bloom.
                    if f.flash > 0 {
                        Canvas { ctx, size in ctx.bloom(size, coreScale: f.coreScale, veil: f.veil, coreBox: 1.8, veilColor: P.veil, stops: P.aura) }
                            .opacity(f.flash)
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .task {
            await clock.run(
                swapMs: PortaSantaTimeline.swapMs, speed: PortaSantaTimeline.speed,
                cues: [SacredCue(atMs: PortaSantaTimeline.keysSeatedMs, firm: false), SacredCue(atMs: PortaSantaTimeline.locksOpenMs, firm: true)],
                finished: PortaSantaTimeline.isFinished, onSwap: onSwap, onDone: onDone
            )
        }
    }

    /** One leaf of the door, swinging towards the viewer on its outer hinge. */
    private func leaf(left: Bool, _ f: PortaSantaFrame, _ look: Engraving, width: Double, height: Double) -> some View {
        let angle = f.doorAngle
        let turned = angle / PortaSantaTimeline.doorSwing
        return ZStack(alignment: left ? .trailing : .leading) {
            EngravedArt(art: left ? PortaSantaArt.leftLeaf : PortaSantaArt.rightLeaf, look: look)
            EngravedArt(art: left ? PortaSantaArt.leftPanels : PortaSantaArt.rightPanels, look: look)
                .opacity(f.panels)
            if turned > 0 {
                // As a leaf turns away from the light behind it, its face darkens.
                Color.black.opacity(0.4 * turned)
            }
            ZStack {
                EngravedArt(art: PortaSantaArt.escutcheon, look: look)
                Canvas { ctx, size in Self.keyhole(ctx, size, ink: look.ink) }
            }
            .frame(width: 40, height: 64)
            .padding(.horizontal, 6)
            if f.edges > 0 {
                Canvas { ctx, size in Self.edgeGlow(ctx, size, innerEdgeRight: left, alpha: f.edges) }
            }
        }
        .frame(width: width, height: height)
        // The prototype's perspective of 1450 px; SwiftUI's perspective is relative to the larger side.
        .rotation3DEffect(.degrees(left ? angle : -angle), axis: (x: 0, y: 1, z: 0),
                          anchor: left ? .leading : .trailing, perspective: height / P.doorPerspective)
        // The prototype hides a leaf's back face; this lets it go smoothly as it turns edge-on.
        .opacity(1 - min(max((angle - 76) / 14, 0), 1))
    }

    /** One key, placed and turned by its collar (`shaftX` across the drawing, `P.collarY` down it). */
    private func key(_ art: SacredArt, _ rubies: SacredArt, _ pose: KeyPose, _ look: Engraving, _ gems: Double, shaftX: Double) -> some View {
        let w = 112.0, h = 240.0
        let collar = UnitPoint(x: shaftX, y: P.collarY)
        // As the blade slides up into the keyhole, everything above the keyhole's mouth is inside the door and out of
        // sight, so only the bow is left turning in the lock.
        let above = (pose.y - PortaSantaTimeline.keyholeY) / pose.scale
        let mouth = pose.insert > 0.01 ? min(max(P.collarY * h - above, 0), P.collarY * h) : -60
        let lean = pose.x <= 0 ? 20 * pose.insert : -20 * pose.insert
        return ZStack {
            EngravedArt(art: art, look: look)
            EngravedArt(art: rubies, look: look.jewel(P.ruby, P.rubyGlow, gems))
        }
        .frame(width: w, height: h)
        .clipShape(BelowLine(top: mouth))
        .rotation3DEffect(.degrees(lean), axis: (x: 0, y: 1, z: 0), perspective: h / P.keyPerspective)
        .scaleEffect(pose.scale, anchor: collar)
        .rotationEffect(.degrees(pose.rotation + pose.turn), anchor: collar)
        .offset(x: pose.x - (shaftX - 0.5) * w, y: pose.y - (P.collarY - 0.5) * h)
        .opacity(pose.alpha)
    }

    // MARK: - Drawing

    /** The keyhole in its 40 × 64 plate. */
    private static func keyhole(_ ctx: GraphicsContext, _ size: CGSize, ink: SacredColor) {
        let u = size.width / 40
        let cx = 20 * u, ringY = 26 * u
        func circle(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
        ctx.fill(circle(CGPoint(x: cx, y: ringY), 7 * u), with: .color(.black))
        ctx.stroke(circle(CGPoint(x: cx, y: ringY), 6.2 * u), with: .color(ink.color), lineWidth: 1.6 * u)
        let top = 31 * u, bottom = 45 * u
        ctx.fill(Path(CGRect(x: 17 * u, y: top, width: 6 * u, height: bottom - top)), with: .color(.black))
        var slot = Path()
        slot.move(to: CGPoint(x: 17.75 * u, y: top))
        slot.addLine(to: CGPoint(x: 17.75 * u, y: bottom - 2 * u))
        slot.addQuadCurve(to: CGPoint(x: 19.5 * u, y: bottom - 0.75 * u), control: CGPoint(x: 17.75 * u, y: bottom - 0.75 * u))
        slot.addLine(to: CGPoint(x: 20.5 * u, y: bottom - 0.75 * u))
        slot.addQuadCurve(to: CGPoint(x: 22.25 * u, y: bottom - 2 * u), control: CGPoint(x: 22.25 * u, y: bottom - 0.75 * u))
        slot.addLine(to: CGPoint(x: 22.25 * u, y: top))
        ctx.stroke(slot, with: .color(ink.color), lineWidth: 1.5 * u)

    }

    /** The ring of light that spreads from each keyhole as the lock turns, and its flare. */
    private static func lockLight(_ ctx: GraphicsContext, _ size: CGSize, _ f: PortaSantaFrame) {
        for side in [-1.0, 1.0] {
            lockLight(ctx, at: CGPoint(x: size.width / 2 + side * PortaSantaTimeline.keyholeX, y: size.height / 2 + PortaSantaTimeline.keyholeY), f)
        }
    }

    private static func lockLight(_ ctx: GraphicsContext, at c: CGPoint, _ f: PortaSantaFrame) {
        let u = 1.0
        func circle(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
        if f.lockRing > 0 {
            let r = 17.25 * u * f.lockRingScale
            // The ring's shadow, then the crisp ring.
            ctx.stroke(circle(c, r), with: .color(P.lockRingGlow.color.opacity(P.lockRingGlow.a * 0.3 * f.lockRing)), lineWidth: 9 * u * f.lockRingScale)
            ctx.stroke(circle(c, r), with: .color(P.lockRingGlow.color.opacity(P.lockRingGlow.a * 0.55 * f.lockRing)), lineWidth: 4 * u * f.lockRingScale)
            ctx.stroke(circle(c, r), with: .color(P.lockRing.color.opacity(P.lockRing.a * f.lockRing)), lineWidth: 1.5 * u * f.lockRingScale)
        }
        if f.lockGlow > 0 {
            ctx.aura(c, 31 * u * Sacred.sqrt2 * f.lockGlowScale, 37 * u * Sacred.sqrt2 * f.lockGlowScale, f.lockGlow, stops: P.aura)
        }
    }

    /** The light behind the doors: aura, slowly turning rays, a warm wash and rising motes. */
    private static func sanctuary(_ ctx: GraphicsContext, _ size: CGSize, _ f: PortaSantaFrame) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let all = Path(CGRect(origin: .zero, size: size))
        ctx.aura(center, size.width * 1.8 / 2 * Sacred.sqrt2, size.height * 1.6 / 2 * Sacred.sqrt2, 1, stops: P.aura)
        innerRays(ctx, size, rotation: f.innerRaysRotation, scale: f.innerRaysScale)
        let wash = Sacred.gradient([
            (0, SacredColor(1, 245 / 255, 204 / 255, 0.3)),
            (0.5, SacredColor(1, 216 / 255, 115 / 255, 0.55)),
            (1, SacredColor(1, 170 / 255, 40 / 255, 0.25)),
        ])
        ctx.fill(all, with: .linearGradient(wash, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        guard f.motes > 0 else { return }
        let u = size.width / 316
        for i in 0..<PortaSantaTimeline.motes {
            let rise = f.moteRise[i]
            let c = CGPoint(x: P.moteX[i] * u, y: (P.moteY[i] - 55 * rise) * u)
            let r = P.moteR[i] * (0.8 + 0.55 * rise) * u
            var m = ctx
            m.opacity = P.moteAlpha[i] * f.motes
            // A faint halo around each mote, then the mote itself.
            let halo = Gradient(colors: [P.mote.color.opacity(0.45), .clear])
            m.fill(Path(ellipseIn: CGRect(x: c.x - 4 * r, y: c.y - 4 * r, width: 8 * r, height: 8 * r)),
                   with: .radialGradient(halo, center: c, startRadius: 0, endRadius: 4 * r))
            m.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(P.mote.color))
        }
    }

    /**
     * The prototype's "sacred-rays": 6° of light every 18° over a box 220 % × 180 % of the doorway, masked by an
     * elliptical fade from 10 % to 72 %, turned by `rotation` degrees and scaled by `scale`.
     */
    private static func innerRays(_ ctx: GraphicsContext, _ size: CGSize, rotation: Double, scale: Double) {
        let rx = size.width * 2.2 / 2 * Sacred.sqrt2
        let ry = size.height * 1.8 / 2 * Sacred.sqrt2
        let k = ry / rx
        let fade = Sacred.gradient([(0, P.ray), (0.10, P.ray), (0.72, P.ray.alpha(0))])
        let reach = ry * 2
        var c = ctx
        c.opacity = 0.9
        c.translateBy(x: size.width / 2, y: size.height / 2)
        c.rotate(by: .degrees(rotation))
        c.scaleBy(x: scale, y: scale)
        // Drawn squashed so a circular fade becomes the elliptical mask; the beam ends are unsquashed to keep their angles.
        c.scaleBy(x: 1, y: k)
        var beams = Path()
        for i in 0..<20 {
            let a0 = Double(i * 18) * .pi / 180, a1 = Double(i * 18 + 6) * .pi / 180
            beams.move(to: .zero)
            beams.addLine(to: CGPoint(x: reach * sin(a0), y: -reach * cos(a0) / k))
            beams.addLine(to: CGPoint(x: reach * sin(a1), y: -reach * cos(a1) / k))
            beams.closeSubpath()
        }
        c.fill(beams, with: .radialGradient(fade, center: .zero, startRadius: 0, endRadius: rx))
    }

    /** The gilded catchlight on a leaf's inner edge: a 2 pt strip and its warm glow. */
    private static func edgeGlow(_ ctx: GraphicsContext, _ size: CGSize, innerEdgeRight: Bool, alpha: Double) {
        let strip = 2.0
        let x = innerEdgeRight ? size.width - strip : 0
        let mid = x + strip / 2
        let spread = 17.0
        var glow = ctx
        glow.opacity = 0.85 * alpha
        glow.fill(Path(CGRect(x: mid - spread, y: 0, width: spread * 2, height: size.height)),
                  with: .linearGradient(Gradient(colors: [.clear, P.edgeGlow.color, .clear]),
                                        startPoint: CGPoint(x: mid - spread, y: 0), endPoint: CGPoint(x: mid + spread, y: 0)))
        var core = ctx
        core.opacity = alpha
        let g = Sacred.gradient([
            (0, SacredColor(1, 196 / 255, 72 / 255, 0.15)),
            (0.5, SacredColor(1, 236 / 255, 168 / 255, 0.95)),
            (1, SacredColor(1, 196 / 255, 72 / 255, 0.15)),
        ])
        core.fill(Path(CGRect(x: x, y: 0, width: strip, height: size.height)),
                  with: .linearGradient(g, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    /** The golden seam between the closed leaves, with its warm halo; `widen` is the prototype's scaleX. */
    private static func seam(_ ctx: GraphicsContext, _ size: CGSize, alpha: Double, widen: Double) {
        let cx = size.width / 2
        func band(_ halfWidth: Double, _ color: SacredColor, _ a: Double) {
            var b = ctx
            b.opacity = a * alpha
            b.fill(Path(CGRect(x: cx - halfWidth, y: 0, width: halfWidth * 2, height: size.height)),
                   with: .linearGradient(Gradient(colors: [.clear, color.color, .clear]),
                                         startPoint: CGPoint(x: cx - halfWidth, y: 0), endPoint: CGPoint(x: cx + halfWidth, y: 0)))
        }
        band((1.5 + 14 + 50) * widen, SacredColor(235 / 255, 120 / 255, 0), 0.55)
        band((1.5 + 5 + 20) * widen, SacredColor(1, 184 / 255, 52 / 255), 0.9)
        let core = 1.5 * widen
        var c = ctx
        c.opacity = alpha
        let g = Sacred.gradient([
            (0, SacredColor(1, 180 / 255, 50 / 255, 0)),
            (0.18, SacredColor(1, 220 / 255, 125 / 255, 0.95)),
            (0.5, SacredColor(1, 250 / 255, 222 / 255, 1)),
            (0.82, SacredColor(1, 220 / 255, 125 / 255, 0.95)),
            (1, SacredColor(1, 180 / 255, 50 / 255, 0)),
        ])
        c.fill(Path(CGRect(x: cx - core, y: 0, width: core * 2, height: size.height)),
               with: .linearGradient(g, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    /** The prototype's 288 pt black/75 % disc with blur-xl behind the emblem, drawn as a soft-edged disc. */
    private static func emblemBackdrop(_ ctx: GraphicsContext, _ size: CGSize) {
        let r = min(size.width, size.height) / 2
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let black = SacredColor(0, 0, 0, 0.75)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                 with: .radialGradient(Sacred.gradient([(0, black), (120.0 / 168, black), (1, .clear)]), center: c, startRadius: 0, endRadius: r))
    }
}

/** Everything below `top`, with room at the sides and the foot for the glow of the engraving. */
private struct BelowLine: Shape {
    let top: Double
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 60, y: rect.minY + top, width: rect.width + 120, height: rect.height - top + 60))
    }
}

/** The colours and fixed numbers of the Holy Door (the private values of PortaSantaTransition.kt). */
private enum P {
    static let doorPerspective = 1450.0
    static let keyPerspective = 700.0
    /** How far down the key its collar is. */
    static let collarY = 163.0 / 260

    static let whiteDim = SacredColor(240 / 255, 235 / 255, 225 / 255, 0.34)
    static let silverInk = SacredColor(argb: 0xFFE8EEF5)
    static let silverDim = SacredColor(215 / 255, 226 / 255, 238 / 255, 0.45)
    static let goldInk = SacredColor(argb: 0xFFF7DF9C)
    static let goldDim = SacredColor(247 / 255, 226 / 255, 168 / 255, 0.48)

    static let gold = GoldPalette(
        softInk: SacredColor(argb: 0xFFFFB833), softDim: SacredColor(1, 168 / 255, 38 / 255, 0.45),
        strongInk: SacredColor(argb: 0xFFFFD66B), strongDim: SacredColor(1, 194 / 255, 74 / 255, 0.6),
        softNear: SacredColor(1, 186 / 255, 48 / 255, 0.72), softFar: SacredColor(1, 128 / 255, 0, 0.44),
        strongNear: SacredColor(1, 220 / 255, 110 / 255, 0.98), strongNearRadius: 5,
        strongFar: SacredColor(1, 142 / 255, 0, 0.85), strongFarRadius: 18
    )

    static let aura: [(Double, SacredColor)] = [
        (0, SacredColor(1, 242 / 255, 188 / 255, 0.98)),
        (0.26, SacredColor(1, 190 / 255, 62 / 255, 0.8)),
        (0.54, SacredColor(232 / 255, 118 / 255, 12 / 255, 0.38)),
        (0.74, SacredColor(140 / 255, 52 / 255, 0, 0.08)),
        (0.90, .clear),
    ]

    static let veil = SacredColor(argb: 0xFFFFBE42)
    static let ray = SacredColor(1, 232 / 255, 155 / 255, 0.22)
    static let edgeGlow = SacredColor(1, 184 / 255, 52 / 255)
    static let lockRing = SacredColor(1, 224 / 255, 128 / 255, 0.95)
    static let lockRingGlow = SacredColor(1, 178 / 255, 46 / 255, 0.85)
    static let ruby = SacredColor(argb: 0xFFE61E2A)
    static let rubyGlow = SacredColor(1, 45 / 255, 58 / 255, 0.92)
    static let emerald = SacredColor(argb: 0xFF00B87C)
    static let emeraldGlow = SacredColor(0, 210 / 255, 145 / 255, 0.85)
    static let mote = SacredColor(argb: 0xFFFFF2C2)

    // The prototype's light motes, in its 316 × 540 doorway box.
    static let moteX: [Double] = [158, 122, 196, 140, 180, 108, 212, 164, 134, 192]
    static let moteY: [Double] = [340, 290, 260, 210, 390, 370, 330, 170, 430, 195]
    static let moteR: [Double] = [1.8, 1.3, 1.6, 1.2, 1.5, 1.1, 1.4, 1.5, 1.2, 1.1]
    static let moteAlpha: [Double] = [0.85, 0.7, 0.8, 0.65, 0.75, 0.6, 0.72, 0.8, 0.6, 0.68]
}
