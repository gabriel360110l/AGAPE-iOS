import SwiftUI
import UIKit

/** A small uppercase label above a title. */
struct Kicker: View {
    @Environment(\.agape) private var theme
    let text: String
    var color: Color? = nil

    init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text).textRole(theme.type.kicker).foregroundStyle(color ?? theme.colors.accentText)
    }
}

/** A short gold rule under a title, as on Android. */
struct GoldRule: View {
    @Environment(\.agape) private var theme
    var body: some View {
        Rectangle().fill(theme.colors.accent).frame(width: 32, height: 2)
    }
}

/**
 * The style's decorative divider: a gold rule with a diamond, a Byzantine cross, three soft dots, an olive sprig, a
 * crowned rule, or a plain silver rule with a small ring.
 */
struct Ornament: View {
    @Environment(\.agape) private var theme
    var width: CGFloat = 120

    var body: some View {
        Canvas { ctx, size in
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            let gold = GraphicsContext.Shading.color(theme.colors.accent)
            func line(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat) {
                var p = Path(); p.move(to: CGPoint(x: x0, y: y)); p.addLine(to: CGPoint(x: x1, y: y))
                ctx.stroke(p, with: gold, lineWidth: 1)
            }
            switch theme.style {
            case .navyCream:
                line(0, mid.x - 10, mid.y); line(mid.x + 10, size.width, mid.y)
                var d = Path(); let r: CGFloat = 4
                d.move(to: CGPoint(x: mid.x, y: mid.y - r)); d.addLine(to: CGPoint(x: mid.x + r, y: mid.y))
                d.addLine(to: CGPoint(x: mid.x, y: mid.y + r)); d.addLine(to: CGPoint(x: mid.x - r, y: mid.y)); d.closeSubpath()
                ctx.fill(d, with: gold)
            case .classicSacred:
                for dy in [-2.0, 2.0] { line(0, mid.x - 12, mid.y + dy); line(mid.x + 12, size.width, mid.y + dy) }
                let arm: CGFloat = 6, w: CGFloat = 2
                ctx.fill(Path(CGRect(x: mid.x - w / 2, y: mid.y - arm, width: w, height: arm * 2)), with: gold)
                ctx.fill(Path(CGRect(x: mid.x - arm, y: mid.y - w / 2, width: arm * 2, height: w)), with: gold)
            case .warmTerracotta:
                for dx in [-10.0, 0, 10] {
                    let r: CGFloat = dx == 0 ? 2.5 : 1.8
                    ctx.fill(Path(ellipseIn: CGRect(x: mid.x + dx - r, y: mid.y - r, width: r * 2, height: r * 2)), with: gold)
                }
            case .oliveGold:
                // Two leaves on a short stem between thin gold rules.
                line(0, mid.x - 14, mid.y); line(mid.x + 14, size.width, mid.y)
                let leafW: CGFloat = 9, leafH: CGFloat = 4.5
                ctx.fill(Path(ellipseIn: CGRect(x: mid.x - leafW, y: mid.y - leafH - 0.5, width: leafW, height: leafH)),
                         with: .color(theme.colors.primary))
                ctx.fill(Path(ellipseIn: CGRect(x: mid.x, y: mid.y + 0.5, width: leafW, height: leafH)), with: gold)
            case .royalPlum:
                line(0, mid.x - 10, mid.y); line(mid.x + 10, size.width, mid.y)
                let r: CGFloat = 2
                for dx: CGFloat in [-5, 5] {
                    ctx.fill(Path(ellipseIn: CGRect(x: mid.x + dx - r, y: mid.y - r, width: r * 2, height: r * 2)), with: gold)
                }
                let big = r * 1.4
                ctx.fill(Path(ellipseIn: CGRect(x: mid.x - big, y: mid.y - big, width: big * 2, height: big * 2)),
                         with: .color(theme.colors.primary))
            case .cloisterSilver:
                line(0, mid.x - 8, mid.y); line(mid.x + 8, size.width, mid.y)
                ctx.stroke(Path(ellipseIn: CGRect(x: mid.x - 3, y: mid.y - 3, width: 6, height: 6)), with: gold, lineWidth: 1)
            }
        }
        .frame(width: width, height: 14)
        .accessibilityHidden(true)
    }
}

/**
 * A card of calm Liquid Glass with the style's corner radius and gold hairline. Tapping is optional.
 */
struct AgapeCard<Content: View>: View {
    @Environment(\.agape) private var theme
    var padding: CGFloat = 18
    var action: (() -> Void)? = nil
    /** A quieter card, sunk into the page: for notes and context rather than the main content. */
    var tonal = false
    /** A soft gold light around the card, for the pages that explain something. Tonal cards never glow. */
    var glow = false
    /** As tall as the room it is given, for cards of one height side by side. */
    var fillsHeight = false
    @ViewBuilder var content: Content

    var body: some View {
        let glows = glow && !tonal
        let card = VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
            .background(tonal ? theme.colors.surfaceSunken.opacity(0.85) : .clear, in: theme.cardShape)
            .contentShape(theme.cardShape)
            .agapeGlass(tonal ? .clear : .surface, in: theme.cardShape, interactive: action != nil)
            .overlay { if glows { theme.cardShape.strokeBorder(goldEdge, lineWidth: 0.9).allowsHitTesting(false) } }
            .background { if glows { GoldGlow(radius: theme.cardRadius) } }
        if let action {
            Button(action: action) { card }.buttonStyle(PressableStyle())
        } else {
            card
        }
    }

    /** The gold edge of a card with a glow, a little stronger than the others; it catches the light at the top left. */
    private var goldEdge: LinearGradient {
        let strength = theme.goldEdge + 0.12
        return LinearGradient(colors: [Gold.pale.opacity(min(strength * 1.6, 0.8)), theme.colors.accent.opacity(strength),
                                       Gold.deep.opacity(strength * 0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/** A round initial or symbol in a soft golden ring, for the Fathers, the saints and the pages of the Church. */
struct Monogram: View {
    @Environment(\.agape) private var theme
    let name: String
    var size: CGFloat = 48

    var body: some View {
        let c = theme.colors
        Text(String(name.trimmingCharacters(in: .whitespaces).prefix(1)))
            .font(theme.type.headlineSmall.family.font(size: size * 0.46, weight: 600))
            .foregroundStyle(c.ink)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [c.accent.opacity(0.28), c.primary.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: Circle())
            .overlay(Circle().strokeBorder(LinearGradient(colors: [c.accent, c.accent.opacity(0.55), c.accent],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/** A gentle press: the card sinks a little, without the system highlight. */
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    /** Buttons of words alone: the label type in the style's primary colour, or in `tint` (QuietButton in Components.kt). */
    func quietButton(_ tint: Color? = nil) -> some View { modifier(QuietButton(tint: tint)) }
}

private struct QuietButton: ViewModifier {
    @Environment(\.agape) private var theme
    let tint: Color?

    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderless)
            .tint(tint ?? theme.colors.primary)
            .textRole(theme.type.labelLarge)
    }
}

/** A box to tick for what someone agrees to, as on Android: a switch would look like a setting of the app. */
struct TickBox: ToggleStyle {
    @Environment(\.agape) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let c = theme.colors
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 24))
                    .foregroundStyle(configuration.isOn ? c.primary : c.inkMuted)
                    .contentTransition(.symbolEffect(.replace))
                configuration.label.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
    }
}

/** A soft glow of the style's accent behind the top of a screen, so pages feel lit rather than flat. */
struct AmbientBackground: View {
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                c.background
                RadialGradient(colors: [c.accent.opacity(c.isDark ? 0.16 : 0.13), .clear],
                               center: UnitPoint(x: 0.85, y: -0.05 * w / max(geo.size.height, 1)),
                               startRadius: 0, endRadius: w * 1.1)
                RadialGradient(colors: [c.primary.opacity(c.isDark ? 0.10 : 0.05), .clear],
                               center: UnitPoint(x: -0.1, y: 0.35), startRadius: 0, endRadius: w * 0.9)
            }
        }
        .ignoresSafeArea()
    }
}

/** A thin line between rows. */
struct Hairline: View {
    @Environment(\.agape) private var theme
    var body: some View { Rectangle().fill(theme.colors.line).frame(height: 0.5) }
}

/** The AGAPE mark on a rounded black tile, as on the app's icon (AgapeLogoBadge). */
struct LogoBadge: View {
    var size: CGFloat = 64

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
        Image("AgapeLogo").resizable().scaledToFit()
            .frame(width: size * 0.72, height: size * 0.72)
            .frame(width: size, height: size)
            .background(.black, in: tile)
            .overlay(tile.strokeBorder(Gold.gold.opacity(0.45), lineWidth: 0.9))
            .accessibilityHidden(true)
    }
}

/** Images from the bundled Content folder (icons, backgrounds), decoded off the main thread and kept in memory. */
@MainActor
final class BundledImages {
    static let shared = BundledImages()
    private let cache = NSCache<NSString, UIImage>()

    func cached(_ path: String) -> UIImage? { cache.object(forKey: path as NSString) }

    func load(_ path: String) async -> UIImage? {
        if let hit = cached(path) { return hit }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let url = ContentFiles.url(path), let image = UIImage(contentsOfFile: url.path) else { return nil }
            return image.preparingForDisplay() ?? image
        }.value
        if let image { cache.setObject(image, forKey: path as NSString) }
        return image
    }
}

/**
 * A bundled image that fills the place it is given and no more: a tall photograph in a low card is cut off instead of
 * making the card higher than it is. There from the first frame when it is in memory already, otherwise it fades in once
 * decoded.
 */
struct BundledImage: View {
    let path: String?
    var alignment: Alignment = .center
    @State private var image: UIImage?

    var body: some View {
        let shown = path.flatMap { BundledImages.shared.cached($0) } ?? image
        Color.clear
            .overlay(alignment: alignment) {
                if let shown {
                    // The part that is cut off would still catch the taps meant for what lies there.
                    Image(uiImage: shown).resizable().aspectRatio(contentMode: .fill).allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .clipped()
            .animation(.easeInOut(duration: 0.6), value: shown != nil)
            .task(id: path) {
                guard let path else { image = nil; return }
                image = BundledImages.shared.cached(path)
                if image == nil { image = await BundledImages.shared.load(path) }
            }
    }
}

/** A thin progress line in the accent colour on the style's hairline. */
struct ProgressLine: View {
    @Environment(\.agape) private var theme
    let value: Double
    var animation: Animation? = .easeOut(duration: 0.4)

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.colors.line)
                Capsule().fill(theme.colors.accent).frame(width: g.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 4)
        .animation(animation, value: value)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((min(max(value, 0), 1) * 100).rounded())) %"))
    }
}

/** A small choice on glass, filled with the primary colour when selected: a filter, a count, a category. */
struct ChoicePill: View {
    @Environment(\.agape) private var theme
    let text: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            Text(text).textRole(theme.type.labelMedium)
                .foregroundStyle(selected ? c.onPrimary : c.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .agapeGlass(selected ? .prominent : .surface, in: Capsule(), interactive: true)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
