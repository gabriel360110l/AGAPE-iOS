import SwiftUI

/**
 * The cross of each Church, drawn rather than typed: "☦" and "✝" render as colour emoji on iOS. Eastern Orthodox has
 * the three-bar cross with the slanted footrest (raised on the side of the good thief), Oriental Orthodox the Coptic
 * cross with a bar at each end, Catholic the Latin cross. Also shared with the widgets.
 */
struct CrossShape: Shape {
    let tradition: Tradition

    func path(in rect: CGRect) -> Path {
        // Drawn in a unit square, then scaled into `rect` (kept square and centred).
        let side = min(rect.width, rect.height)
        let ox = rect.midX - side / 2, oy = rect.midY - side / 2
        func r(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
            CGRect(x: ox + x0 * side, y: oy + y0 * side, width: (x1 - x0) * side, height: (y1 - y0) * side)
        }
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * side, y: oy + y * side) }

        var path = Path()
        switch tradition {
        case .easternOrthodox:
            let t: CGFloat = 0.085
            path.addRect(r(0.5 - t / 2, 0.02, 0.5 + t / 2, 0.98))
            path.addRect(r(0.36, 0.13, 0.64, 0.13 + t))
            path.addRect(r(0.2, 0.31, 0.8, 0.31 + t))
            path.addLines([p(0.3, 0.64), p(0.7, 0.76), p(0.7, 0.76 + t), p(0.3, 0.64 + t)])
            path.closeSubpath()
        case .orientalOrthodox:
            let t: CGFloat = 0.075, end: CGFloat = 0.1, serif: CGFloat = 0.15
            path.addRect(r(0.5 - t / 2, end, 0.5 + t / 2, 1 - end))
            path.addRect(r(end, 0.5 - t / 2, 1 - end, 0.5 + t / 2))
            path.addRect(r(0.5 - serif, end, 0.5 + serif, end + t))
            path.addRect(r(0.5 - serif, 1 - end - t, 0.5 + serif, 1 - end))
            path.addRect(r(end, 0.5 - serif, end + t, 0.5 + serif))
            path.addRect(r(1 - end - t, 0.5 - serif, 1 - end, 0.5 + serif))
        case .catholic:
            let t: CGFloat = 0.11
            path.addRect(r(0.5 - t / 2, 0.02, 0.5 + t / 2, 0.98))
            path.addRect(r(0.24, 0.27, 0.76, 0.27 + t))
        }
        return path
    }
}

/** The Church's cross in a colour, at a size; the accent colour by default. */
struct CrossMark: View {
    let tradition: Tradition
    var size: CGFloat = 20
    var color: Color? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        CrossShape(tradition: tradition)
            .fill(color ?? Palettes.of(.navyCream, dark: scheme == .dark).accent)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/** The mark of a day, for the pill on Home and its sheet: a star for a feast, a flame for a fast, the cross when fast-free. */
struct DayStatusMark: View {
    let kind: DayObservanceKind
    let tradition: Tradition
    var size: CGFloat = 16
    let color: Color

    var body: some View {
        switch kind {
        case .feast:
            Image(systemName: "sparkle").font(.system(size: size * 0.9, weight: .semibold)).foregroundStyle(color)
                .frame(width: size, height: size).accessibilityHidden(true)
        case .fast:
            Image(systemName: "flame").font(.system(size: size * 0.9, weight: .semibold)).foregroundStyle(color)
                .frame(width: size, height: size).accessibilityHidden(true)
        case .fastFree:
            CrossMark(tradition: tradition, size: size, color: color)
        case .ordinary:
            Circle().fill(color).frame(width: size * 0.35, height: size * 0.35)
                .frame(width: size, height: size).accessibilityHidden(true)
        }
    }
}
