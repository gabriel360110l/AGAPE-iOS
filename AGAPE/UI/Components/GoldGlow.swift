import SwiftUI
import UIKit

/**
 * A soft gold light around a card, drawn outside its edge (GoldGlow.kt): twelve thin rings that fade outwards. The
 * rings are drawn once per corner radius, in a small picture whose corners stay as they are while its sides stretch
 * with the card, so a long page of cards costs next to nothing to scroll. Leave about 12 points around the card.
 */
struct GoldGlow: View {
    @Environment(\.agape) private var theme
    /** The corner radius of the card. */
    let radius: CGFloat

    static let width: CGFloat = 12
    static let rings = 12

    /** How strong a ring is, from the card's edge outwards: 1 at the edge, fading to nothing. */
    static func fade(_ ring: Int) -> CGFloat {
        let left = 1 - CGFloat(ring) / CGFloat(rings)
        return left * left
    }

    var body: some View {
        let cap = radius + Self.width + 1
        Image(uiImage: GlowPicture.image(radius: radius, dark: theme.colors.isDark))
            .resizable(capInsets: EdgeInsets(top: cap, leading: cap, bottom: cap, trailing: cap))
            .padding(-Self.width)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

@MainActor
private enum GlowPicture {
    private static var drawn: [String: UIImage] = [:]

    static func image(radius: CGFloat, dark: Bool) -> UIImage {
        let key = "\(radius) \(dark)"
        if let hit = drawn[key] { return hit }
        let step = GoldGlow.width / CGFloat(GoldGlow.rings)
        let strongest: CGFloat = dark ? 0.26 : 0.30
        let gold = UIColor(dark ? Gold.gold : Gold.deep)
        // The smallest card with these corners, one point wide and high between them.
        let side = (radius + GoldGlow.width + 1) * 2 + 1
        let card = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: GoldGlow.width, dy: GoldGlow.width)
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let ctx = context.cgContext
            ctx.setLineWidth(step * 1.05)
            for i in 0..<GoldGlow.rings {
                let out = step * (CGFloat(i) + 0.5)
                ctx.setStrokeColor(gold.withAlphaComponent(strongest * GoldGlow.fade(i)).cgColor)
                ctx.addPath(CGPath(roundedRect: card.insetBy(dx: -out, dy: -out), cornerWidth: radius + out,
                                   cornerHeight: radius + out, transform: nil))
                ctx.strokePath()
            }
        }
        drawn[key] = image
        return image
    }
}
