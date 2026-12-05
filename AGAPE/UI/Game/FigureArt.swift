import SwiftUI

// How each figure of the Journey is drawn, looked up by its fixed id (FigureArt.kt). Today every figure is a vector
// drawing; a figure that is still waiting for its real picture is a deliberately unfinished sketch. Later a painted
// portrait or an animation can take the place of a drawing for the same id, without touching the screens or the
// saved game.

/** The kind of picture behind a figure id. */
enum FigurePortrait: Equatable {
    /** Tobias, the guide, drawn standing (taller than wide). */
    case tobias
    /** A saint or a symbol in its round medallion. */
    case medallion
    /** A placeholder sketch that waits for the real picture (Adam and Eve). */
    case sketch

    /** True while this is a placeholder sketch that waits for the real picture. */
    var isSketch: Bool { self == .sketch }

    /** Height over width of the picture's box, so screens can make room before it is drawn. */
    var aspect: CGFloat { self == .tobias ? 1.16 : 1 }
}

enum FigureArt {
    static func portrait(_ figure: JourneyFigure) -> FigurePortrait {
        if figure.id == Figures.tobias.id { return .tobias }
        if figure.role == .portrait || figure.role == .symbol { return .medallion }
        return .sketch
    }
}

/**
 * The string key of the figure with `id`. An unknown id is a mistake in the code: a debug build stops on it, a
 * release build shows the neutral name "Pilgrim".
 */
func figureNameKey(_ id: String) -> String {
    switch id {
    case Figures.adam.id: return "journey_fig_adam"
    case Figures.eve.id: return "journey_fig_eve"
    case Figures.tobias.id: return "journey_fig_tobias"
    case Figures.noah.id: return "journey_fig_noah"
    case Figures.abraham.id: return "journey_fig_abraham"
    case Figures.joseph.id: return "journey_fig_joseph"
    case Figures.moses.id: return "journey_fig_moses"
    case Figures.david.id: return "journey_fig_david"
    case Figures.solomon.id: return "journey_fig_solomon"
    case Figures.elijah.id: return "journey_fig_elijah"
    case Figures.isaiah.id: return "journey_fig_isaiah"
    case Figures.peter.id: return "journey_fig_peter"
    case Figures.paul.id: return "journey_fig_paul"
    case Figures.treeOfLife.id: return "journey_fig_tree"
    default:
        assertionFailure("Unknown Journey figure id: \(id)")
        return "journey_fig_pilgrim"
    }
}

extension AgapeTheme {
    /** The reader-facing name of a figure, looked up by its fixed id. */
    func figureName(_ figure: JourneyFigure) -> String { t(figureNameKey(figure.id)) }
}

/** A figure's picture `width` wide, without a name of its own for screen readers (see `FigureView`). */
struct FigurePicture: View {
    let figure: JourneyFigure
    var width: CGFloat = 76
    var sepia = false

    var body: some View {
        switch FigureArt.portrait(figure) {
        case .tobias: Tobias(size: width, sepia: sepia)
        case .medallion: FigureMedallion(figure: figure, zone: figure.zone ?? .eden, size: width, sepia: sepia)
        case .sketch: FigureSketch(id: figure.id, sepia: sepia).frame(width: width, height: width)
        }
    }
}

/** A figure at `width`, with its name for screen readers. */
struct FigureView: View {
    @Environment(\.agape) private var theme
    let figure: JourneyFigure
    var width: CGFloat = 76

    var body: some View {
        FigurePicture(figure: figure, width: width)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(theme.figureName(figure))
    }
}

/**
 * A figure that still waits for its real picture, drawn as an unfinished study in sepia on parchment: the outline is
 * there, the construction lines still show, and nothing is gilded or coloured in. It is meant to look unfinished, not
 * cartoonish, so the real art can replace it without the game changing its tone.
 */
private struct FigureSketch: View {
    let id: String
    var sepia = false

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            if sepia { g.addFilter(.colorMatrix(sepiaMatrix)) }
            drawSketch(g, size, id)
        }
        .accessibilityHidden(true)
    }
}

/** Draws a sketch in a box of 100 × 100 units, scaled to the canvas. */
private func drawSketch(_ ctx: GraphicsContext, _ size: CGSize, _ id: String) {
    let k = size.width / 100
    func o(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
    func path(_ build: (inout Path) -> Void) -> Path { var p = Path(); build(&p); return p }
    func m(_ p: inout Path, _ x: CGFloat, _ y: CGFloat) { p.move(to: o(x, y)) }
    func l(_ p: inout Path, _ x: CGFloat, _ y: CGFloat) { p.addLine(to: o(x, y)) }
    func c(_ p: inout Path, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        p.addCurve(to: o(x, y), control1: o(x1, y1), control2: o(x2, y2))
    }
    func line(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round) }
    func dashed(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w * k, lineCap: .round, dash: [3 * k, 3.5 * k]) }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k))
    }
    func segment(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ color: Color, _ w: CGFloat) {
        ctx.stroke(path { m(&$0, x1, y1); l(&$0, x2, y2) }, with: .color(color), style: line(w))
    }

    let longHair = id == Figures.eve.id
    let beard = id == Figures.adam.id
    let ink = GameColors.sepiaInk
    let soft = GameColors.sepia.opacity(0.55)

    // The parchment ground, with a frame ruled in gold as on a manuscript page (the frame, not the figure).
    ctx.fill(circle(50, 50, 48), with: .color(GameColors.parchment))
    ctx.stroke(circle(50, 50, 48), with: .color(GameColors.goldDeep), lineWidth: GameLines.line * k)
    ctx.stroke(circle(50, 50, 44.5), with: .color(GameColors.goldDeep.opacity(0.5)), lineWidth: GameLines.hatch * k)

    // Construction lines, left in on purpose: the axis of the face and the circle the head was built on.
    segment(50, 14, 50, 86, soft, GameLines.hatch)
    ctx.stroke(circle(50, 40, 13), with: .color(soft), style: dashed(GameLines.hatch))

    // Where a halo might later go, only a dotted guide circle, without gold: whether and how Adam and Eve are haloed
    // is left to the real art.
    ctx.stroke(circle(50, 38, 19), with: .color(soft), style: dashed(GameLines.hatch))

    // Hair behind the head: long for Eve, falling over the shoulders.
    if longHair {
        ctx.fill(path { m(&$0, 37, 38); c(&$0, 35, 24, 65, 24, 63, 38); l(&$0, 66, 62); c(&$0, 58, 66, 42, 66, 34, 62); $0.closeSubpath() },
                 with: .color(soft.opacity(0.35)))
        ctx.stroke(path { m(&$0, 37, 38); c(&$0, 35, 24, 65, 24, 63, 38); l(&$0, 66, 62); m(&$0, 37, 38); l(&$0, 34, 62) },
                   with: .color(ink), style: line(GameLines.line))
    }

    // Shoulders in the garment of skins (Genesis 3:21), only outlined, with a few strokes of hatching.
    ctx.stroke(path { m(&$0, 14, 92); c(&$0, 18, 74, 30, 64, 42, 61); l(&$0, 58, 61); c(&$0, 70, 64, 82, 74, 86, 92) },
               with: .color(ink), style: line(GameLines.outline))
    ctx.stroke(path { m(&$0, 42, 61); c(&$0, 45, 68, 55, 68, 58, 61) }, with: .color(ink), style: line(GameLines.line))
    for x: CGFloat in [24, 30, 36] { segment(x, 90, x + 6, 74, soft, GameLines.hatch) }
    for x: CGFloat in [66, 72] { segment(x, 74, x + 6, 90, soft, GameLines.hatch) }

    // Neck and head.
    segment(45.5, 52, 45, 61, ink, GameLines.line)
    segment(54.5, 52, 55, 61, ink, GameLines.line)
    ctx.stroke(Path(ellipseIn: CGRect(x: (50 - 11.5) * k, y: (40 - 14) * k, width: 23 * k, height: 28 * k)), with: .color(ink), style: line(GameLines.outline))

    // Hair on top: short for Adam, parted for Eve.
    if longHair {
        ctx.stroke(path { m(&$0, 39, 37); c(&$0, 40, 28, 48, 26, 50, 28); c(&$0, 52, 26, 60, 28, 61, 37) }, with: .color(ink), style: line(GameLines.line))
    } else {
        ctx.stroke(path { m(&$0, 38.6, 37); c(&$0, 38, 25, 62, 25, 61.4, 37) }, with: .color(ink), style: line(GameLines.line))
        ctx.stroke(path { m(&$0, 41, 31); c(&$0, 45, 28, 50, 29, 53, 28) }, with: .color(soft), style: line(GameLines.detail))
    }

    // A calm face: brows, eyes, the long nose of an icon, a small mouth.
    ctx.stroke(path { m(&$0, 42.5, 37.5); c(&$0, 44, 36.4, 46, 36.4, 47.5, 37.5) }, with: .color(ink), style: line(GameLines.detail))
    ctx.stroke(path { m(&$0, 52.5, 37.5); c(&$0, 54, 36.4, 56, 36.4, 57.5, 37.5) }, with: .color(ink), style: line(GameLines.detail))
    ctx.fill(Path(ellipseIn: CGRect(x: 43.6 * k, y: 39.6 * k, width: 2.8 * k, height: 1.8 * k)), with: .color(ink))
    ctx.fill(Path(ellipseIn: CGRect(x: 53.6 * k, y: 39.6 * k, width: 2.8 * k, height: 1.8 * k)), with: .color(ink))
    ctx.stroke(path { m(&$0, 50, 38); l(&$0, 49, 46); c(&$0, 49.6, 47, 51, 47, 51.6, 46.4) }, with: .color(ink), style: line(GameLines.detail))
    if beard {
        ctx.stroke(path { m(&$0, 39, 44); c(&$0, 39, 52, 44, 58, 50, 59); c(&$0, 56, 58, 61, 52, 61, 44) }, with: .color(ink), style: line(GameLines.line))
        for x: CGFloat in [44, 48, 52, 56] { segment(x, 52, x + 0.6, 57, soft, GameLines.hatch) }
    }
    ctx.stroke(path { m(&$0, 47.6, 50.4); c(&$0, 49, 51.2, 51, 51.2, 52.4, 50.4) }, with: .color(ink), style: line(GameLines.detail))
}
