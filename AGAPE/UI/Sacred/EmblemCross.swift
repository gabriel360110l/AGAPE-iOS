import SwiftUI

/**
 * The gilded crosses of the opening and the prayer rope (Crosses.kt), as one outline in a unit box: finer than
 * `CrossShape`, with the trefoil ends of the Coptic cross.
 */
enum EmblemCross {
    /** In a box from (0, 0) to (1, 1). */
    static func outline(_ tradition: Tradition?) -> Path {
        switch tradition {
        case .easternOrthodox: eastern
        case .orientalOrthodox: coptic
        case .catholic: latin
        case nil: plain
        }
    }

    static func path(_ tradition: Tradition?, in rect: CGRect) -> Path {
        outline(tradition).applying(CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY))
    }

    private static let latin = build([rect(0.43, 0, 0.57, 1), rect(0.14, 0.24, 0.86, 0.35)])
    private static let plain = build([rect(0.42, 0.06, 0.58, 0.94), rect(0.06, 0.42, 0.94, 0.58)])
    private static let eastern: Path = {
        // The footrest: a slanted bar, higher on the viewer's left.
        var foot = Path()
        foot.addLines([CGPoint(x: 0.24, y: 0.70), CGPoint(x: 0.76, y: 0.79), CGPoint(x: 0.76, y: 0.865), CGPoint(x: 0.24, y: 0.775)])
        foot.closeSubpath()
        return build([rect(0.445, 0, 0.555, 1), rect(0.32, 0.11, 0.68, 0.18), rect(0.12, 0.29, 0.88, 0.38), foot])
    }()
    private static let coptic: Path = {
        var parts = [rect(0.43, 0.10, 0.57, 0.90), rect(0.10, 0.43, 0.90, 0.57)]
        // Each arm ends in three knobs: the tip at (x, y), pointing inwards along (dx, dy).
        let ends: [(x: Double, y: Double, dx: Double, dy: Double)] = [(0.5, 0.08, 0, 1), (0.5, 0.92, 0, -1), (0.08, 0.5, 1, 0), (0.92, 0.5, -1, 0)]
        for e in ends {
            let bx = e.x + e.dx * 0.085, by = e.y + e.dy * 0.085
            parts.append(dot(e.x, e.y, 0.075))
            parts.append(dot(bx + e.dy * 0.095, by + e.dx * 0.095, 0.065))
            parts.append(dot(bx - e.dy * 0.095, by - e.dx * 0.095, 0.065))
        }
        return build(parts)
    }()

    private static func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Path {
        Path(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
    }

    private static func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    /** The parts joined into one outline, so no seams show inside the gold. */
    private static func build(_ parts: [Path]) -> Path {
        parts.dropFirst().reduce(parts[0]) { $0.union($1) }
    }
}
