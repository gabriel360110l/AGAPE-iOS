import SwiftUI
import UIKit

/**
 * The AGAPE opening (AgapeOpening.kt): a page of warm parchment, the same colour as the launch screen, with a double
 * gold hairline and corner scrolls as in an illuminated manuscript, the brushed-gold cross of the reader's own Church (a
 * plain one before a Church is chosen), and below it the logo with AGAPE sliding out from behind it. Home loads
 * beneath: it waits for `ready` at most `EmblemTimeline.maxWaitMs`, and a tap anywhere skips it. With Reduce Motion the
 * finished page stands still.
 */
struct AgapeOpening: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var still
    let version: OpeningVersion
    let tradition: Tradition?
    let ready: Bool
    /** Called once the opening has faded away completely; the caller removes it. */
    let onDone: () -> Void

    @State private var start = Date()
    /** When the fade to Home began, in ms since `start`, and how long it lasts. */
    @State private var leaveAt: Double?
    @State private var leaveMs = 450.0
    /** `ready` as last seen, readable from the running task (which keeps the view value it started with). */
    @State private var isReady = false
    @State private var finished = false

    private typealias T = EmblemTimeline

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            TimelineView(.animation(paused: finished)) { context in
                let ms = LaunchArguments.holdOpeningMs ?? context.date.timeIntervalSince(start) * 1000
                let progress = T.progress(version, ms, still: still)
                ZStack(alignment: .bottom) {
                    Canvas { ctx, size in
                        ParchmentArt.draw(ctx, size, tradition: tradition, subtitle: subtitle, progress: progress,
                                          top: insets.top, bottom: insets.bottom)
                    }
                    BrandLockup(logo: T.logo(progress), word: T.word(progress))
                        .padding(.bottom, insets.bottom + 52)
                    hint(T.hint(version, ms, leaving: leaveAt != nil, still: still))
                        .padding(.bottom, insets.bottom + 22)
                }
                .opacity(T.overlayAlpha(ms, leaveAt: leaveAt, leaveMs: leaveMs))
            }
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture { leave(T.skipMs) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(subtitle.map { "AGAPE · \($0)" } ?? "AGAPE")
        .accessibilityHint(theme.t("opening_skip"))
        .accessibilityAddTraits(.isButton)
        .task { await run() }
        .onAppear { isReady = ready }
        .onChange(of: ready) { _, now in isReady = now }
    }

    private var subtitle: String? { tradition.map { theme.t($0.nameKey) } }

    private func hint(_ alpha: Double) -> some View {
        Text(theme.t("opening_skip"))
            .font(.system(size: 12))
            .kerning(1)
            .foregroundStyle(ParchmentArt.bronzeMuted.opacity(0.8))
            .opacity(alpha)
            .allowsHitTesting(false)
    }

    private var elapsed: Double { Date().timeIntervalSince(start) * 1000 }

    private func run() async {
        start = Date()
        var clicked = version != .long || still
        while !Task.isCancelled && leaveAt == nil {
            let ms = elapsed
            if !clicked && ms >= T.playMs(version, still: false) * 0.45 {
                // The cross has settled: one firm click.
                clicked = true
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            }
            if LaunchArguments.holdOpeningMs == nil, T.mayLeave(version, ms, homeReady: isReady, still: still) {
                leave(T.leaveMs(version, still: still))
                break
            }
            try? await Task.sleep(for: .milliseconds(30))
        }
    }

    /** Starts the fade to Home (once), and hands over when it has run. */
    private func leave(_ duration: Double) {
        guard leaveAt == nil else { return }
        leaveMs = duration
        leaveAt = elapsed
        Task {
            try? await Task.sleep(for: .milliseconds(Int(duration)))
            guard !finished else { return }
            finished = true
            onDone()
        }
    }
}

/** The logo on its dark badge, with AGAPE sliding out to the right from behind it, in a soft golden glow. */
private struct BrandLockup: View {
    /** 0 to 1. */
    let logo: Double
    let word: Double

    var body: some View {
        let badge = RoundedRectangle(cornerRadius: 11, style: .continuous)
        HStack(spacing: 12) {
            Image("AgapeLogo").resizable().scaledToFit().padding(3)
                .frame(width: 40, height: 40)
                .background(Color(argb: 0xFF1F1A14), in: badge)
                .overlay(badge.strokeBorder(Color(argb: 0xFFB89652), lineWidth: 1))
                .scaleEffect(0.88 + 0.12 * logo)
                .opacity(logo)
            Text("AGAPE")
                .font(AgapeFont.cinzel.font(size: 24, weight: 500)).kerning(6)
                .foregroundStyle(Color(argb: 0xFF33291F))
                .shadow(color: Color(argb: 0xFFDFB65C).opacity(0.67), radius: 5)
                .offset(x: -(1 - word) * 48)
                .opacity(word)
                // Room for the glow, which would otherwise be cut off with the word.
                .padding(8).clipped().padding(-8)
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background {
            EllipticalGradient(colors: [Color(argb: 0xFFDFB968).opacity(0.28), Color(argb: 0xFFDFB968).opacity(0)])
                .opacity(logo)
        }
    }
}

/** The parchment page of the opening (SacredEmblemOpening.kt), drawn from `progress`, 0 to 1. */
enum ParchmentArt {
    static let bronzeMuted = Color(argb: 0xFF7B6441)
    private static let centre = Color(argb: 0xFFF6EFE2)
    /** The colour of the launch screen (LaunchBackground), so the page is there from the first moment. */
    static let base = Color(argb: 0xFFF3EBDD)
    private static let edge = Color(argb: 0xFFE7DBC5)
    private static let grain = Color(argb: 0xFF9C896B)
    private static let border = Color(argb: 0xFFB39457)
    private static let borderSoft = Color(argb: 0xFFC5AA73)
    private static let goldPale = Color(argb: 0xFFF5E3B3)
    private static let goldHighlight = Color(argb: 0xFFE1C584)
    private static let goldMid = Color(argb: 0xFFC5A154)
    private static let goldDeep = Color(argb: 0xFF9C7932)
    private static let bronzeEdge = Color(argb: 0xFF83632A)
    private static let shadowSoft = Color(argb: 0xFF4A3B28)
    private static let shadowDeep = Color(argb: 0xFF2B2116)

    /** Where `p` is in the stretch that starts at `from` and lasts `length`, eased out. */
    private static func part(_ p: Double, _ from: Double, _ length: Double) -> Double {
        Ease.outCubic(min(max((p - from) / length, 0), 1))
    }

    /** `top` and `bottom` are the safe areas, which the border keeps clear of. */
    static func draw(_ ctx: GraphicsContext, _ size: CGSize, tradition: Tradition?, subtitle: String?, progress p: Double,
                     top: Double, bottom: Double) {
        page(ctx, size, lit: part(p, 0, 0.2))
        frame(ctx, size, top: top, bottom: bottom, alpha: part(p, 0.02, 0.36))
        let box = crossBox(tradition, size)
        cross(ctx, box, tradition, shown: part(p, 0.08, 0.40), sheen: (p - 0.38) / 0.42)
        if let subtitle { name(ctx, subtitle, x: size.width / 2, top: box.maxY + 22, shown: part(p, 0.26, 0.34)) }
    }

    /** Where the cross stands; capped, so it stays a sign and not a wall on an iPad. */
    static func crossBox(_ tradition: Tradition?, _ size: CGSize) -> CGRect {
        let side = min(size.width, size.height, 560)
        let share: Double = switch tradition {
        case .orientalOrthodox: 0.36
        case .easternOrthodox: 0.31
        case .catholic: 0.28
        case nil: 0.29
        }
        let w = side * share
        let h = tradition == .orientalOrthodox ? w : w * 1.38
        return CGRect(x: size.width / 2 - w / 2, y: size.height * 0.42 - h / 2, width: w, height: h)
    }

    /** Linen parchment: the launch screen's plain colour, on which the light and the weave come up. */
    private static func page(_ ctx: GraphicsContext, _ size: CGSize, lit: Double) {
        let all = Path(CGRect(origin: .zero, size: size))
        ctx.fill(all, with: .color(base))
        guard lit > 0 else { return }
        var g = ctx
        g.opacity = lit
        let light = Gradient(stops: [.init(color: centre, location: 0), .init(color: base, location: 0.70), .init(color: edge, location: 1)])
        g.fill(all, with: .radialGradient(light, center: CGPoint(x: size.width / 2, y: size.height * 0.44),
                                          startRadius: 0, endRadius: max(size.width, size.height) * 0.78))
        weave(g, size.width, step: 7, strong: 0.055, faint: 0.030) { x in (CGPoint(x: x, y: 0), CGPoint(x: x, y: size.height)) }
        weave(g, size.height, step: 8.05, strong: 0.045, faint: 0.025) { y in (CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y)) }
    }

    private static func weave(_ ctx: GraphicsContext, _ length: Double, step: Double, strong: Double, faint: Double,
                              _ line: (Double) -> (CGPoint, CGPoint)) {
        var every = Path(), third = Path()
        for (i, at) in stride(from: 0, to: length, by: step).enumerated() {
            let (a, b) = line(at)
            if i % 3 == 0 { third.move(to: a); third.addLine(to: b) } else { every.move(to: a); every.addLine(to: b) }
        }
        ctx.stroke(third, with: .color(grain.opacity(strong)), lineWidth: 0.6)
        ctx.stroke(every, with: .color(grain.opacity(faint)), lineWidth: 0.6)
    }

    /** Two gold hairlines round the page, with a scroll in each corner. */
    private static func frame(_ ctx: GraphicsContext, _ size: CGSize, top: Double, bottom: Double, alpha: Double) {
        guard alpha > 0 else { return }
        let outer = CGRect(x: 16, y: top + 10, width: size.width - 32, height: size.height - top - bottom - 20)
        let inner = outer.insetBy(dx: 6, dy: 6)
        ctx.stroke(Path(outer), with: .color(border.opacity(0.80 * alpha)), lineWidth: 1.15)
        ctx.stroke(Path(inner), with: .color(borderSoft.opacity(0.65 * alpha)), lineWidth: 0.75)

        let ink = GraphicsContext.Shading.color(border.opacity(0.88 * alpha))
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: inner.minX, y: inner.minY), 1, 1), (CGPoint(x: inner.maxX, y: inner.minY), -1, 1),
            (CGPoint(x: inner.minX, y: inner.maxY), 1, -1), (CGPoint(x: inner.maxX, y: inner.maxY), -1, -1),
        ]
        for (corner, sx, sy) in corners {
            var g = ctx
            g.translateBy(x: corner.x, y: corner.y)
            g.scaleBy(x: sx, y: sy)
            g.stroke(scroll, with: ink, style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
            g.fill(Path(ellipseIn: CGRect(x: 17.2, y: 17.2, width: 3.6, height: 3.6)), with: ink)
        }
    }

    /** The scroll of the top left corner; the others are its mirror images. */
    private static let scroll: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 2, y: 2))
        p.addQuadCurve(to: CGPoint(x: 18, y: 18), control: CGPoint(x: 12, y: 12))
        p.move(to: CGPoint(x: 4, y: 8))
        p.addCurve(to: CGPoint(x: 36, y: 6), control1: CGPoint(x: 14, y: 2), control2: CGPoint(x: 26, y: 14))
        p.move(to: CGPoint(x: 8, y: 4))
        p.addCurve(to: CGPoint(x: 6, y: 36), control1: CGPoint(x: 2, y: 14), control2: CGPoint(x: 14, y: 26))
        return p
    }()

    /** The cross of brushed gold, pressed into the page, with one sheen of gold leaf passing over it (`sheen` 0 to 1). */
    private static func cross(_ ctx: GraphicsContext, _ box: CGRect, _ tradition: Tradition?, shown: Double, sheen: Double) {
        guard shown > 0 else { return }
        let w = box.width, h = box.height
        let path = EmblemCross.path(tradition, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        let grow = 0.94 + 0.06 * shown
        var g = ctx
        g.translateBy(x: box.midX, y: box.midY)
        g.scaleBy(x: grow, y: grow)

        g.fill(path.offsetBy(dx: 1.8, dy: 3.8), with: .color(shadowSoft.opacity(0.16 * shown)))
        g.fill(path.offsetBy(dx: 0.9, dy: 1.8), with: .color(shadowDeep.opacity(0.22 * shown)))

        let metal = Gradient(stops: [.init(color: goldHighlight, location: 0), .init(color: goldMid, location: 0.45), .init(color: goldDeep, location: 1)])
        var solid = g
        solid.opacity = shown
        solid.fill(path, with: .linearGradient(metal, startPoint: CGPoint(x: -w / 2, y: -h / 2), endPoint: CGPoint(x: w / 2, y: h / 2)))
        g.stroke(path, with: .color(bronzeEdge.opacity(0.68 * shown)), lineWidth: 1.25)

        var inside = g
        inside.clip(to: path)
        inside.stroke(path, with: .color(goldPale.opacity(0.45 * shown)), lineWidth: 3.6)
        if sheen > -0.2 && sheen < 1.25 {
            let x = sheen * (w + h) - h * 0.45 - w / 2
            let shine = Gradient(colors: [.white.opacity(0), .white.opacity(0.54 * shown), .white.opacity(0)])
            inside.blendMode = .plusLighter
            inside.fill(Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)),
                        with: .linearGradient(shine, startPoint: CGPoint(x: x - w * 0.35, y: -h / 2), endPoint: CGPoint(x: x + w * 0.35, y: h / 2)))
        }
    }

    /** The Church's name, quietly under the cross. */
    private static func name(_ ctx: GraphicsContext, _ text: String, x: Double, top: Double, shown: Double) {
        guard shown > 0 else { return }
        let label = Text(text.uppercased()).font(AgapeFont.cinzel.font(size: 11.5, weight: 400)).kerning(2.6).foregroundStyle(bronzeMuted)
        var g = ctx
        g.opacity = shown * 0.88
        // The kerning also follows the last letter; half of it back keeps the name truly centred.
        g.draw(g.resolve(label), at: CGPoint(x: x + 1.3, y: top + (1 - shown) * 6), anchor: .top)
    }
}

