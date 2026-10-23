import SwiftUI

/**
 * Liquid Glass, kept calm: the system material on iOS 26, tinted faintly with the style's own colour, and a frosted
 * material with a gold hairline on earlier iOS versions. Every glass surface in the app goes through these helpers,
 * so the look can be tuned in one place.
 */
enum GlassTone {
    /** Plain glass, for floating controls over pictures and text. */
    case clear
    /** Glass tinted with the page's surface colour, for cards that hold reading text. */
    case surface
    /** Glass tinted with the style's primary colour, for the main action. */
    case prominent
}

extension View {
    @ViewBuilder
    func agapeGlass<S: Shape>(_ tone: GlassTone = .surface, in shape: S, interactive: Bool = false) -> some View {
        modifier(GlassModifier(tone: tone, shape: shape, interactive: interactive))
    }
}

private struct GlassModifier<S: Shape>: ViewModifier {
    @Environment(\.agape) private var theme
    let tone: GlassTone
    let shape: S
    let interactive: Bool

    private var tint: Color? {
        switch tone {
        case .clear: nil
        case .surface: theme.colors.surface.opacity(theme.colors.isDark ? 0.35 : 0.55)
        case .prominent: theme.colors.primary.opacity(0.85)
        }
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(glass, in: shape)
                .overlay(shape.stroke(theme.colors.accent.opacity(tone == .surface ? theme.goldEdge * 0.6 : 0), lineWidth: 0.6))
        } else {
            content
                .background(shape.fill(tint ?? .clear))
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(theme.colors.accent.opacity(tone == .clear ? 0.18 : theme.goldEdge), lineWidth: 0.8))
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var g = Glass.regular
        if let tint { g = g.tint(tint) }
        if interactive { g = g.interactive() }
        return g
    }
}

/** A container that lets neighbouring glass shapes blend and morph into each other on iOS 26. */
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    /** The app's glass button: a capsule of glass, prominent for the main action. */
    @ViewBuilder
    func agapeGlassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else {
            buttonStyle(.bordered)
        }
    }
}

extension View {
    /** Sheets: the system's Liquid Glass on iOS 26; the style's surface, softly frosted, before that. */
    @ViewBuilder
    func agapeSheetBackground() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            modifier(SheetSurface())
        }
    }
}

private struct SheetSurface: ViewModifier {
    @Environment(\.agape) private var theme
    func body(content: Content) -> some View {
        content.presentationBackground(theme.colors.surface.opacity(0.94))
    }
}
