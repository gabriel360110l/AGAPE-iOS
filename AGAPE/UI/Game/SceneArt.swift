import SwiftUI

// A story of the Journey as a round picture, like a small painted roundel in the margin of a manuscript (SceneArt.kt).
// It is built only from the journey's own drawings (the landscape of its zone, its landmarks and its figures by their
// fixed ids), and it changes with the reader's stars: a sepia study at first, in colour once played, in gold at three.

/**
 * Sepia ink on parchment: the picture's colours become browns of one hue, warm and a little faded, as an unfinished
 * study. The same numbers as Android's ColorMatrix; its offsets (14, 8, 2 of 255) are written here as fractions.
 */
let sepiaMatrix: ColorMatrix = {
    var m = ColorMatrix()
    m.r1 = 0.36; m.r2 = 0.62; m.r3 = 0.15; m.r4 = 0; m.r5 = 14 / 255
    m.g1 = 0.31; m.g2 = 0.55; m.g3 = 0.13; m.g4 = 0; m.g5 = 8 / 255
    m.b1 = 0.24; m.b2 = 0.42; m.b3 = 0.10; m.b4 = 0; m.b5 = 2 / 255
    m.a1 = 0; m.a2 = 0; m.a3 = 0; m.a4 = 1; m.a5 = 0
    return m
}()

extension Prop {
    /** The landmark by its Android name ("BLOSSOM_TREE"), as the scenes file writes it. */
    static func named(_ name: String) -> Prop? {
        allCases.first { prop in
            let swiftName = String(describing: prop)
            let snake = swiftName.reduce(into: "") { out, ch in
                if ch.isUppercase { out += "_" }
                out += String(ch).uppercased()
            }
            return snake == name
        }
    }
}

extension AgapeTheme {
    /** What a screen reader hears about a scene: its title, what it shows, and how far the reader has come with it. */
    func sceneDescription(_ scene: JourneyScene, _ tone: SceneTone) -> String {
        let state: String
        switch tone {
        case .sepia: state = t("journey_scene_sepia")
        case .colour: state = t("journey_scene_colour")
        case .gold: state = t("journey_scene_gold")
        }
        return "\(scene.title[language]). \(scene.alt[language]) \(state)"
    }
}

/**
 * A scene in its roundel, `size` across, with its people on small discs at the foot of the frame. The frame follows
 * `tone`: a ruled line of sepia ink, a thin gold rule once in colour, a full gold rim with pearls at three stars. The
 * scene's words (`sceneDescription`) are read out in place of the drawing.
 */
struct SceneRoundel: View {
    @Environment(\.agape) private var theme
    let scene: JourneyScene
    let tone: SceneTone
    var size: CGFloat = 88
    /** When set, a figure that has a card opens it on a tap (Adam and Eve). */
    var cardsOpen = false

    var body: some View {
        let pal = zonePalette(scene.zone, dark: theme.colors.isDark)
        // Stars are not a landmark in a roundel: they turn its whole sky to night.
        let night = scene.props.contains("STARS")
        let props = scene.props.compactMap(Prop.named).filter { $0 != .stars }
        let figures = Array(scene.figures.compactMap(Figures.byId).filter { !Figures.isNeverPlayable($0.id) }.prefix(2))
        let sepia = tone == .sepia
        let inner = size * 0.84
        ZStack {
            ZStack {
                Canvas { ctx, s in
                    var g = ctx
                    if sepia { g.addFilter(.colorMatrix(sepiaMatrix)) }
                    drawRoundel(g, s, pal: pal, night: night, props: props)
                }
                .frame(width: inner, height: inner)
                .clipShape(Circle())
                Canvas { ctx, s in drawFrame(ctx, s) }
                    .frame(width: inner, height: inner)
            }
            .frame(width: size, height: size)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(theme.sceneDescription(scene, tone))
            .accessibilityAddTraits(.isImage)
            if !figures.isEmpty {
                HStack(spacing: 2) {
                    ForEach(figures, id: \.id) { f in
                        // The figures carry no description of their own here: the scene's words already name them. A
                        // figure with a card can be tapped to open it (it then speaks its own name).
                        if cardsOpen && FigureCards.of(f.id) != nil {
                            OpensCard(figure: f) { FigurePicture(figure: f, width: size * 0.38, sepia: sepia).accessibilityHidden(true) }
                        } else {
                            FigurePicture(figure: f, width: size * 0.38, sepia: sepia).accessibilityHidden(true)
                        }
                    }
                }
                .offset(y: size * 0.02)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .contain)
    }

    private func drawRoundel(_ ctx: GraphicsContext, _ s: CGSize, pal: ZonePalette, night: Bool, props: [Prop]) {
        // The zone's sky, hills and ground, then the story's landmarks placed for a round frame: the main one large on
        // the left, the second on the right, a small third one far behind.
        let sky = night ? ZonePalette(skyTop: GameColors.lapis, skyLow: GameColors.lapis, far: pal.far, ground: pal.ground, groundDeep: pal.groundDeep,
                                      water: pal.water, accent: pal.accent, path: pal.path, pathEdge: pal.pathEdge, mist: pal.mist, night: pal.night) : pal
        drawZoneScene(ctx, s, scene.zone, sky, props: [])
        let w = s.width, h = s.height
        if night {
            var r = SeededRandom(seed: QuizGenerator.seed(scene.id))
            for _ in 0..<28 {
                let big = Double.random(in: 0..<1, using: &r) < 0.2
                let alpha = 0.55 + Double.random(in: 0..<1, using: &r) * 0.45
                let radius = w * (big ? 0.014 : 0.007)
                let x = w * (0.12 + CGFloat.random(in: 0..<1, using: &r) * 0.76)
                let y = h * (0.08 + CGFloat.random(in: 0..<1, using: &r) * 0.42)
                ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                         with: .color(GameColors.goldLight.opacity(alpha)))
            }
        }
        if props.indices.contains(2) { drawProp(ctx, props[2], pal, at: CGPoint(x: w * 0.40, y: h * 0.34), side: w * 0.24) }
        if props.indices.contains(0) { drawProp(ctx, props[0], pal, at: CGPoint(x: w * 0.08, y: h * 0.28), side: w * 0.54) }
        if props.indices.contains(1) { drawProp(ctx, props[1], pal, at: CGPoint(x: w * 0.56, y: h * 0.42), side: w * 0.38) }
    }

    private func drawFrame(_ ctx: GraphicsContext, _ s: CGSize) {
        let r = min(s.width, s.height) / 2
        let c = CGPoint(x: s.width / 2, y: s.height / 2)
        func ring(_ radius: CGFloat, _ color: Color, _ w: CGFloat) {
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: 2 * radius, height: 2 * radius)), with: .color(color), lineWidth: w)
        }
        switch tone {
        case .sepia:
            ring(r, GameColors.sepia, GameBorders.frame)
            ring(r - 4, GameColors.sepia.opacity(0.5), GameBorders.hairline)
        case .colour:
            ring(r, GameColors.goldDeep, GameBorders.frame)
            ring(r - 4, GameColors.gold.opacity(0.7), GameBorders.hairline)
        case .gold:
            ring(r, GameColors.gold, GameBorders.rim * 1.4)
            // Pearls on the rim, as on the frame of an icon.
            let n = 20
            for i in 0..<n {
                let a = CGFloat(i) * 2 * .pi / CGFloat(n)
                let p = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1.4, y: p.y - 1.4, width: 2.8, height: 2.8)), with: .color(GameColors.goldLight))
            }
            ring(r - GameBorders.rim, GameColors.goldDeep, GameBorders.hairline)
        }
    }
}

