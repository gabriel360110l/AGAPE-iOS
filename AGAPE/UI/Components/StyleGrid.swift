import SwiftUI

/**
 * The six styles as a two-column grid of tappable tiles (StyleGrid in Onboarding.kt). Each tile is drawn in its own
 * style (its page colour, ink, heading face and corner) in the current light or dark mode, so it shows the look
 * without separate swatches; the chosen one gets a thick edge in its own primary colour and a check. [onSelect]
 * applies the style at once.
 */
struct StyleGrid: View {
    @Environment(\.agape) private var theme
    let selected: VisualStyle?
    var showDescriptions = false
    let onSelect: (VisualStyle) -> Void

    var body: some View {
        let styles = VisualStyle.allCases
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: styles.count, by: 2)), id: \.self) { i in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(styles[i..<min(i + 2, styles.count)]) { style in
                        StyleTile(style: style, dark: theme.colors.isDark, selected: selected == style,
                                  showDescription: showDescriptions) { onSelect(style) }
                    }
                }
                // Both of a row as high as the taller one.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct StyleTile: View {
    @Environment(\.agape) private var theme
    let style: VisualStyle
    let dark: Bool
    let selected: Bool
    let showDescription: Bool
    let onTap: () -> Void

    var body: some View {
        let p = Palettes.of(style, dark: dark)
        let size = 16.5 * theme.phoneScale
        let name = TextRole(family: AgapeType(style: style, scale: 1).display, size: size, weight: 600, lineHeight: size * 1.2)
        let shape = RoundedRectangle(cornerRadius: Self.radius(style), style: .continuous)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 4) {
                    TitleText(theme.t(style.nameKey), name, column: 80)
                        .foregroundStyle(p.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ZStack {
                        Circle().fill(selected ? p.primary : p.background)
                        Circle().stroke(selected ? p.primary : p.line, lineWidth: 1.5)
                        if selected {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(p.onPrimary)
                        }
                    }
                    .frame(width: 20, height: 20)
                }
                if showDescription {
                    Text(theme.t(style.descriptionKey))
                        .font(AgapeFont.sourceSans.font(size: 13 * theme.phoneScale, weight: 400))
                        .foregroundStyle(p.inkMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity, alignment: .topLeading)
            .background(selected ? p.surfaceRaised : p.background, in: shape)
            .overlay(shape.strokeBorder(selected ? p.primary : p.line, lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(theme.t(style.nameKey))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /** The style's own card corner (AgapeTheme.cardRadius), so each tile shows its shape too. */
    static func radius(_ style: VisualStyle) -> CGFloat {
        AgapeTheme(style: style, dark: false, fontScale: 1, language: .english).cardRadius
    }
}
