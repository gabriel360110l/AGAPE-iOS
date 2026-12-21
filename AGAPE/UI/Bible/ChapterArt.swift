import SwiftUI

/** A thin gold rule with the tradition's cross in the middle, between the parts of the chapter page. */
struct CrossDivider: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    var width: CGFloat = 140

    var body: some View {
        let color = theme.colors.accent
        let tradition = model.tradition
        Canvas { ctx, size in
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            let gap: CGFloat = 13
            var left = Path(); left.move(to: CGPoint(x: 0, y: mid.y)); left.addLine(to: CGPoint(x: mid.x - gap, y: mid.y))
            var right = Path(); right.move(to: CGPoint(x: mid.x + gap, y: mid.y)); right.addLine(to: CGPoint(x: size.width, y: mid.y))
            ctx.stroke(left, with: .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: .zero, endPoint: CGPoint(x: mid.x - gap, y: 0)), lineWidth: 1)
            ctx.stroke(right, with: .linearGradient(Gradient(colors: [color, color.opacity(0)]), startPoint: CGPoint(x: mid.x + gap, y: 0), endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 1)
            let s = size.height
            ctx.fill(CrossShape(tradition: tradition).path(in: CGRect(x: mid.x - s / 2, y: mid.y - s / 2, width: s, height: s)), with: .color(color))
        }
        .frame(width: width, height: 22)
        .accessibilityHidden(true)
    }
}
