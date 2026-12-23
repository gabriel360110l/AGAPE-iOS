import SwiftUI

/**
 * The text size as a slider between a small and a large A, with a line of Scripture that grows along (FontSizeControl.kt):
 * in Settings, and in the reader under the button for it.
 */
struct TextSizeControl: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    /** Its name above it, where no heading says so already. */
    var titled = true

    /** On whole steps of 5%, and only what is new: every step sets the whole app in other letters. */
    private var size: Binding<Double> {
        Binding(get: { model.settings.fontScale }, set: { new in
            let step = (new * 20).rounded() / 20
            if step != model.settings.fontScale { model.settings.fontScale = step }
        })
    }

    var body: some View {
        let c = theme.colors
        let percent = "\(Int((model.settings.fontScale * 100).rounded()))%"
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if titled { Text(theme.t("settings_font_size")).textRole(theme.type.titleSmall).foregroundStyle(c.ink) }
                Spacer(minLength: 0)
                Text(percent).textRole(theme.type.labelLarge).foregroundStyle(c.accentText).monospacedDigit()
            }
            Text(theme.t("settings_font_preview")).textRole(theme.type.scripture).foregroundStyle(c.ink).lineLimit(3)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
                .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Slider(value: size, in: SettingsStore.fontScales, step: 0.05) {
                Text(theme.t("settings_font_size"))
            } minimumValueLabel: {
                letter(14)
            } maximumValueLabel: {
                letter(28)
            }
            .tint(c.accent)
            .accessibilityValue(percent)
        }
    }

    private func letter(_ size: CGFloat) -> some View {
        Text("A").font(AgapeFont.sourceSans.font(size: size, weight: 500)).foregroundStyle(theme.colors.inkMuted).accessibilityHidden(true)
    }
}
