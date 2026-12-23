import SwiftUI

/** An arch, like an icon in its niche: round at the top, softly cornered at the foot. */
struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2
        let foot: CGFloat = 10
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - foot))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - foot, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + foot, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - foot), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/**
 * An icon in an arched frame. Without a bundled icon it shows a quiet halo and cross in the colours of the current
 * style, so a missing image never looks like an error.
 */
struct SaintIcon: View {
    @Environment(\.agape) private var theme
    let icon: IconEntry?
    let name: String
    var width: CGFloat = 104

    var body: some View {
        let c = theme.colors
        ZStack {
            LinearGradient(colors: [c.accent.opacity(0.22), c.surfaceSunken], startPoint: .top, endPoint: .bottom)
            if let icon {
                BundledImage(path: icon.file, alignment: .top)
            } else {
                Canvas { ctx, size in
                    let inset = width / 5
                    let area = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
                    let r = min(area.width, area.height) / 2.6
                    let centre = CGPoint(x: area.midX, y: area.minY + area.height * 0.36)
                    ctx.stroke(Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2)),
                               with: .color(c.accent.opacity(0.8)), lineWidth: 2)
                    var cross = Path()
                    cross.move(to: CGPoint(x: centre.x, y: centre.y - r * 0.55)); cross.addLine(to: CGPoint(x: centre.x, y: area.minY + area.height * 0.95))
                    cross.move(to: CGPoint(x: centre.x - r * 0.5, y: centre.y)); cross.addLine(to: CGPoint(x: centre.x + r * 0.5, y: centre.y))
                    ctx.stroke(cross, with: .color(c.accent), style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                }
            }
        }
        .frame(width: width, height: width / 0.76)
        .clipShape(ArchShape())
        .overlay(ArchShape().stroke(c.accent.opacity(0.75), lineWidth: 1.5))
        .shadow(color: c.primary.opacity(0.25), radius: 8, y: 4)
        .accessibilityLabel(name)
    }
}
