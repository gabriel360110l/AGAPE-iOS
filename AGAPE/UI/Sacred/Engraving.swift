import SwiftUI
import UIKit

/*
 * What the church transitions share (Engraving.kt and SacredLight.kt): the engraved line-art and its golden glow,
 * the clock that drives a transition (with the tradition swap, haptic cues and tap to skip), and the prototypes'
 * golden light (aura, vignette, rays, bloom).
 */

// MARK: - Colours that glide

/** An sRGB colour with alpha that can be mixed frame by frame, as Compose's lerp does. */
struct SacredColor: Equatable {
    var r, g, b, a: Double

    init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    init(argb: UInt32) {
        self.init(Double((argb >> 16) & 0xFF) / 255, Double((argb >> 8) & 0xFF) / 255, Double(argb & 0xFF) / 255,
                  Double((argb >> 24) & 0xFF) / 255)
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }

    func mix(_ other: SacredColor, _ f: Double) -> SacredColor {
        SacredColor(r + (other.r - r) * f, g + (other.g - g) * f, b + (other.b - b) * f, a + (other.a - a) * f)
    }

    func alpha(_ a: Double) -> SacredColor { SacredColor(r, g, b, a) }

    static let black = SacredColor(0, 0, 0)
    static let clear = SacredColor(0, 0, 0, 0)
}

@inline(__always) func sacredLerp(_ a: Double, _ b: Double, _ f: Double) -> Double { a + (b - a) * f }

// MARK: - Line art

/** Which colour a line or fill takes: the bright ink, the dimmed ink of inner mouldings, or pitch black. */
enum SacredInk { case ink, dim, black }

/** One engraved shape: an SVG path with its stroke and/or fill, as in the prototype. */
struct SacredMark {
    let path: Path
    let width: Double
    let alpha: Double
    let stroke: SacredInk?
    let fill: SacredInk?
    let dash: [CGFloat]?

    init(_ d: String, _ width: Double, _ alpha: Double, _ stroke: SacredInk?, _ fill: SacredInk?, _ dash: [CGFloat]?) {
        self.init(path: SVGPath.parse(d), width: width, alpha: alpha, stroke: stroke, fill: fill, dash: dash)
    }

    /** A shape built in code (the serpents' bodies) instead of parsed from SVG. */
    init(path: Path, width: Double, alpha: Double, stroke: SacredInk?, fill: SacredInk?, dash: [CGFloat]? = nil) {
        self.path = path; self.width = width; self.alpha = alpha; self.stroke = stroke; self.fill = fill; self.dash = dash
    }

    func style(_ width: Double) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash ?? [])
    }
}

/** An engraved inscription (PORTA SANTA, IC XC, MP ΘΥ…), drawn in Cinzel. `y` is the baseline, as in SVG. */
struct SacredLabel {
    let text: String
    let x, y, size, spacing, alpha: Double
    let center: Bool
    let bold: Bool

    init(_ text: String, x: Double, y: Double, size: Double, spacing: Double, alpha: Double, center: Bool, bold: Bool) {
        self.text = text; self.x = x; self.y = y; self.size = size; self.spacing = spacing; self.alpha = alpha
        self.center = center; self.bold = bold
    }
}

/** A piece of line-art in its own coordinate box (the SVG viewBox). */
struct SacredArt {
    let width: Double
    let height: Double
    let marks: [SacredMark]
    var labels: [SacredLabel] = []
}

/**
 * How the engraving looks at one moment: ink colours plus the two layers of golden glow around the lines (the
 * prototype's double drop-shadow). `glow` 0 means no glow at all. Radii are in points.
 */
struct Engraving {
    var ink: SacredColor
    var dim: SacredColor
    var glow: Double
    var near: SacredColor
    var nearRadius: Double
    var far: SacredColor
    var farRadius: Double

    func color(_ ink: SacredInk) -> SacredColor {
        switch ink {
        case .ink: self.ink
        case .dim: dim
        case .black: .black
        }
    }

    /** A blaze of its own (the prototypes' "cross-ignite" and "crown-ignite"), on top of the general glow. */
    func ignited(_ amount: Double, near: SacredColor = SacredColor(1, 240 / 255, 170 / 255), far: SacredColor = SacredColor(1, 168 / 255, 28 / 255, 0.95),
                 farRadius: Double = 24) -> Engraving {
        guard amount > 0 else { return self }
        var e = self
        e.glow = max(glow, amount)
        e.near = self.near.mix(near, amount)
        e.nearRadius = sacredLerp(nearRadius, 6, amount)
        e.far = self.far.mix(far, amount)
        e.farRadius = sacredLerp(self.farRadius, farRadius, amount)
        return e
    }

    /** A gem (or a serpent's eye) taking its own colour and glow as it lights up. */
    func jewel(_ color: SacredColor, _ glowColor: SacredColor, _ lit: Double) -> Engraving {
        guard lit > 0 else { return self }
        var e = self
        e.ink = ink.mix(color, lit)
        e.glow = max(glow, lit)
        e.near = near.mix(glowColor, lit)
        e.nearRadius = sacredLerp(nearRadius, 3, lit)
        e.far = far.mix(glowColor.alpha(glowColor.a * 0.9), lit)
        e.farRadius = sacredLerp(farRadius, 9, lit)
        return e
    }
}

/** The colours of the prototypes' two golden states ("glow-gold-soft" and "glow-gold-strong"). */
struct GoldPalette {
    var softInk, softDim, strongInk, strongDim, softNear, softFar, strongNear: SacredColor
    var strongNearRadius: Double
    var strongFar: SacredColor
    var strongFarRadius: Double
}

enum Sacred {
    static let sqrt2 = 2.0.squareRoot()
    static let whiteInk = SacredColor(argb: 0xFFF0EBE1)
    static let whiteDim = SacredColor(240 / 255, 235 / 255, 225 / 255, 0.36)
    static let softInk = SacredColor(argb: 0xFFFFB62E)
    static let softDim = SacredColor(1, 166 / 255, 36 / 255, 0.45)
    static let strongInk = SacredColor(argb: 0xFFFFD466)
    static let strongDim = SacredColor(1, 190 / 255, 68 / 255, 0.58)
    static let veil = SacredColor(argb: 0xFFFFB838)

    static let goldPalette = GoldPalette(
        softInk: softInk, softDim: softDim, strongInk: strongInk, strongDim: strongDim,
        softNear: SacredColor(1, 186 / 255, 48 / 255, 0.72), softFar: SacredColor(1, 128 / 255, 0, 0.45),
        strongNear: SacredColor(1, 218 / 255, 102 / 255, 0.98), strongNearRadius: 5,
        strongFar: SacredColor(1, 140 / 255, 0, 0.82), strongFarRadius: 20
    )

    /** The prototypes' "golden-aura" gradient stops. */
    static let auraStops: [(Double, SacredColor)] = [
        (0, SacredColor(1, 236 / 255, 170 / 255, 0.98)),
        (0.26, SacredColor(1, 184 / 255, 56 / 255, 0.78)),
        (0.54, SacredColor(230 / 255, 118 / 255, 12 / 255, 0.38)),
        (0.74, SacredColor(140 / 255, 52 / 255, 0, 0.08)),
        (0.90, .clear),
    ]

    /**
     * Ink and glow for `gold` (0 white, 1 soft gold, 2 strong gold), gliding between the prototype's three states.
     * `baseInk`/`baseDim` give the keys their silver and gold tint while the rest is still white.
     */
    static func engraving(_ gold: Double, baseInk: SacredColor = whiteInk, baseDim: SacredColor = whiteDim,
                          palette: GoldPalette = goldPalette) -> Engraving {
        let soft = min(max(gold, 0), 1)
        let strong = min(max(gold - 1, 0), 1)
        return Engraving(
            ink: baseInk.mix(palette.softInk, soft).mix(palette.strongInk, strong),
            dim: baseDim.mix(palette.softDim, soft).mix(palette.strongDim, strong),
            glow: soft,
            near: palette.softNear.mix(palette.strongNear, strong),
            nearRadius: sacredLerp(3, palette.strongNearRadius, strong),
            far: palette.softFar.mix(palette.strongFar, strong),
            farRadius: sacredLerp(11, palette.strongFarRadius, strong)
        )
    }

    static func gradient(_ stops: [(Double, SacredColor)]) -> Gradient {
        Gradient(stops: stops.map { Gradient.Stop(color: $0.1.color, location: $0.0) })
    }
}

/**
 * Draws `art` fitted and centred into its frame (like SVG's default "meet"), with the two layers of golden glow as
 * real blurs that may spill outside the frame, like a CSS drop-shadow.
 */
struct EngravedArt: View {
    let art: SacredArt
    let look: Engraving

    var body: some View {
        ZStack {
            if look.glow > 0.01 {
                glowPass(look.far, radius: look.farRadius)
                glowPass(look.near, radius: look.nearRadius)
            }
            Canvas { ctx, size in
                ctx.inArt(art, size) { ctx, _ in
                    for mark in art.marks {
                        if let fill = mark.fill { ctx.fill(mark.path, with: .color(look.color(fill).color.opacity(mark.alpha))) }
                        if let stroke = mark.stroke {
                            ctx.stroke(mark.path, with: .color(look.color(stroke).color.opacity(mark.alpha)), style: mark.style(mark.width))
                        }
                    }
                    for label in art.labels {
                        let base = AgapeFont.cinzel.font(size: label.size, weight: label.bold ? 700 : 400)
                        let text = Text(label.text).font(base).tracking(label.spacing)
                            .foregroundStyle(look.ink.color.opacity(label.alpha * look.ink.a))
                        // The y of an SVG text is its baseline; Cinzel's baseline sits about 0.8 of its height down.
                        ctx.draw(text, at: CGPoint(x: label.x, y: label.y), anchor: UnitPoint(x: label.center ? 0.5 : 0, y: 0.8))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func glowPass(_ color: SacredColor, radius: Double) -> some View {
        Canvas { ctx, size in
            ctx.inArt(art, size) { ctx, unit in
                // The line only needs a little body under the blur.
                let extra = 1.2 / unit
                for mark in art.marks {
                    if let stroke = mark.stroke, stroke != .black {
                        ctx.stroke(mark.path, with: .color(color.color.opacity(mark.alpha)), style: mark.style(mark.width + extra))
                    }
                    if mark.fill == .ink { ctx.fill(mark.path, with: .color(color.color.opacity(mark.alpha))) }
                }
            }
        }
        .blur(radius: radius)
        .opacity(min(max(look.glow, 0), 1))
    }
}

extension GraphicsContext {
    /** Runs `body` in the art's own coordinates, fitted and centred into `size`, with the scale of a unit in points. */
    func inArt(_ art: SacredArt, _ size: CGSize, _ body: (inout GraphicsContext, Double) -> Void) {
        let unit = min(size.width / art.width, size.height / art.height)
        var ctx = self
        ctx.translateBy(x: (size.width - art.width * unit) / 2, y: (size.height - art.height * unit) / 2)
        ctx.scaleBy(x: unit, y: unit)
        body(&ctx, unit)
    }
}

// MARK: - Light

extension GraphicsContext {
    /** The prototype's "golden-aura": a warm elliptical radial bloom with radii `rx` × `ry` around `c`. */
    func aura(_ c: CGPoint, _ rx: Double, _ ry: Double, _ alpha: Double, stops: [(Double, SacredColor)] = Sacred.auraStops) {
        guard rx > 0, ry > 0, alpha > 0 else { return }
        var ctx = self
        ctx.opacity = min(alpha, 1)
        ctx.translateBy(x: c.x, y: c.y)
        ctx.scaleBy(x: 1, y: ry / rx)
        let circle = Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2))
        ctx.fill(circle, with: .radialGradient(Sacred.gradient(stops), center: .zero, startRadius: 0, endRadius: rx))
    }

    /** The prototypes' "sacred-vignette": a faint warm centre darkening to black at the edges. */
    func vignette(_ size: CGSize, warmth: Double = 0.05, darkAt: Double = 0.72) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = hypot(size.width, size.height) / 2
        let g = Sacred.gradient([(0, SacredColor(1, 165 / 255, 20 / 255, warmth)), (darkAt, SacredColor(0, 0, 0, 0.92)), (1, .black)])
        fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(g, center: center, startRadius: 0, endRadius: radius))
    }

    /** The closing full-screen bloom: a golden core `coreBox` times the screen, scaled by `coreScale`, then the veil. */
    func bloom(_ size: CGSize, coreScale: Double, veil: Double, coreBox: Double = 1.75, veilColor: SacredColor = Sacred.veil,
               stops: [(Double, SacredColor)] = Sacred.auraStops) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        aura(center, size.width * coreBox / 2 * Sacred.sqrt2 * coreScale, size.height * coreBox / 2 * Sacred.sqrt2 * coreScale, 1, stops: stops)
        if veil > 0 { fill(Path(CGRect(origin: .zero, size: size)), with: .color(veilColor.color.opacity(veil))) }
    }

    /** Soft beams of light fanning out from the opening, turning very slowly. */
    func rays(_ size: CGSize, alpha: Double, ms: Double, origin: CGPoint? = nil, reach: Double? = nil) {
        guard alpha > 0 else { return }
        let o = origin ?? CGPoint(x: size.width / 2, y: size.height / 2)
        let r = reach ?? hypot(size.width, size.height) * 0.62
        let g = Sacred.gradient([(0, SacredColor(1, 236 / 255, 170 / 255, 0.55)), (0.5, SacredColor(1, 184 / 255, 56 / 255, 0.18)), (1, .clear)])
        var ctx = self
        ctx.opacity = alpha * 0.55
        ctx.translateBy(x: o.x, y: o.y)
        ctx.rotate(by: .degrees(ms * 0.004))
        let beams = 14
        let half = 2.4 * Double.pi / 180
        for i in 0..<beams {
            let a = 2 * Double.pi * Double(i) / Double(beams) + (i % 2 == 0 ? 0 : 0.11)
            let w = i % 3 == 0 ? half * 1.6 : half
            var beam = Path()
            beam.move(to: .zero)
            beam.addLine(to: CGPoint(x: r * cos(a - w), y: r * sin(a - w)))
            beam.addLine(to: CGPoint(x: r * cos(a + w), y: r * sin(a + w)))
            beam.closeSubpath()
            ctx.fill(beam, with: .radialGradient(g, center: .zero, startRadius: 0, endRadius: r))
        }
    }
}

// MARK: - The clock

/** A light tick, or the firmer confirm click, at a moment in a transition. */
struct SacredCue {
    let atMs: Double
    let firm: Bool
}

/**
 * Runs a transition frame by frame: `ms` since it started (in the design's time: `speed` design ms pass per real ms),
 * and `skippedAt` once the person tapped to skip. The swap is
 * called once at `swapMs` (or at once on a skip), `onDone` when `finished` says so. Cues only play while the
 * transition runs unskipped (rememberSacredClock in SacredLight.kt).
 */
@MainActor
@Observable
final class SacredClock {
    private(set) var ms: Double = 0
    private(set) var skippedAt: Double?

    func skip() { if skippedAt == nil { skippedAt = ms } }

    func run(swapMs: Double, speed: Double = 1, cues: [SacredCue], finished: (Double, Double?) -> Bool, onSwap: () -> Void,
             onDone: () -> Void) async {
        let start = Date()
        var swapped = false
        var pending = cues.sorted { $0.atMs < $1.atMs }
        while !Task.isCancelled {
            ms = Date().timeIntervalSince(start) * 1000 * speed
            if let held = LaunchArguments.holdChurchMs { ms = min(ms, held) }
            if !swapped && (ms >= swapMs || skippedAt != nil) {
                swapped = true
                onSwap()
            }
            while let cue = pending.first, ms >= cue.atMs {
                pending.removeFirst()
                if skippedAt == nil {
                    if cue.firm { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() } else { UISelectionFeedbackGenerator().selectionChanged() }
                }
            }
            if finished(ms, skippedAt) { break }
            try? await Task.sleep(for: .milliseconds(8))
        }
        if !swapped { onSwap() }
        onDone()
    }
}

/** The full-screen black overlay at `alpha`; a tap skips. Hidden from VoiceOver, which keeps reading the app. */
struct SacredOverlay<Content: View>: View {
    let alpha: Double
    let clock: SacredClock
    @ViewBuilder var content: Content

    var body: some View {
        ZStack { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .opacity(alpha)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { clock.skip() }
            .accessibilityHidden(true)
    }
}

/** The easings of the prototypes' timelines. */
enum Ease {
    static func outQuad(_ f: Double) -> Double { 1 - (1 - f) * (1 - f) }
    static func outCubic(_ f: Double) -> Double { 1 - pow(1 - f, 3) }
    static func inOutQuad(_ f: Double) -> Double { f < 0.5 ? 2 * f * f : 1 - pow(-2 * f + 2, 2) / 2 }
    static func inOutCubic(_ f: Double) -> Double { f < 0.5 ? 4 * f * f * f : 1 - pow(-2 * f + 2, 3) / 2 }
    static func inQuad(_ f: Double) -> Double { f * f }
    static func linear(_ f: Double) -> Double { f }

    /** Where `t` is between `start` and `end`, eased; 0 before, 1 after. */
    static func seg(_ t: Double, _ start: Double, _ end: Double, _ ease: (Double) -> Double) -> Double {
        ease(min(max((t - start) / (end - start), 0), 1))
    }
}
