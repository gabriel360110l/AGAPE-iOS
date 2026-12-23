import SwiftUI

/**
 * Liquid Glass, kept calm: the system material on iOS 26, tinted faintly with the style's own colour, and a frosted
 * material with a gold hairline on earlier iOS versions. Every glass surface in the app goes through these helpers,
 * so the look can be tuned in one place, and switched off in Settings (`AgapeTheme.glass`): then every surface is a
 * calm, solid plane of the style's own colour with a hairline, as on Android.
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

    /** A card is tinted strongly: clearer glass mirrors what stands next to it, and that ran through its words. */
    private var tint: Color? {
        switch tone {
        case .clear: nil
        case .surface: theme.colors.surface.opacity(0.85)
        case .prominent: theme.colors.primary.opacity(0.85)
        }
    }

    /** The solid colour a surface takes with Liquid Glass switched off. */
    private var solid: Color {
        switch tone {
        case .clear: theme.colors.surface.opacity(0.94)
        case .surface: theme.colors.surface
        case .prominent: theme.colors.primary
        }
    }

    func body(content: Content) -> some View {
        if !theme.glass {
            content
                .background(shape.fill(solid))
                .overlay(shape.stroke(tone == .prominent ? .clear : theme.colors.line, lineWidth: 0.8))
        } else if #available(iOS 26.0, *) {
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
    @Environment(\.agape) private var theme
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        if !theme.glass {
            content
        } else if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    /** The app's glass button: a capsule of glass, prominent for the main action; a solid button with glass off. */
    func agapeGlassButton(prominent: Bool = false) -> some View {
        modifier(GlassButton(prominent: prominent))
    }
}

private struct GlassButton: ViewModifier {
    @Environment(\.agape) private var theme
    let prominent: Bool

    func body(content: Content) -> some View {
        if !theme.glass {
            if prominent {
                content.buttonStyle(.borderedProminent).tint(theme.colors.primary)
            } else {
                content.buttonStyle(OutlinedButton())
            }
        } else if #available(iOS 26.0, *) {
            if prominent { content.buttonStyle(.glassProminent) } else { content.buttonStyle(.glass) }
        } else if prominent {
            content.buttonStyle(.borderedProminent).tint(theme.colors.primary)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

/**
 * With glass off, a button that is not the main one: the page's surface with a hairline, where the system would make it
 * grey (SecondaryButton in Components.kt).
 */
private struct OutlinedButton: ButtonStyle {
    @Environment(\.agape) private var theme
    @Environment(\.controlSize) private var size

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(theme.colors.primary)
            .padding(.horizontal, 12).padding(.vertical, size == .large ? 15 : 7)
            .background(theme.colors.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.colors.line, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /** Sheets: the system's Liquid Glass on iOS 26; the style's surface, softly frosted, before that; solid with glass off. */
    func agapeSheetBackground() -> some View {
        modifier(SheetSurface()).softTopEdge()
    }
}

private struct SheetSurface: ViewModifier {
    @Environment(\.agape) private var theme
    func body(content: Content) -> some View {
        if !theme.glass {
            content.presentationBackground(theme.colors.surface)
        } else if #available(iOS 26.0, *) {
            content
        } else {
            content.presentationBackground(theme.colors.surface.opacity(0.94))
        }
    }
}
