import SwiftUI
import UIKit

/** The colours of quiet mode: near black, the text dimmed; a little lighter after the light theme (Quiet in Tokens.kt). */
private struct QuietColors {
    let background, ink, faint, accent: Color

    static func of(dark: Bool) -> QuietColors {
        dark
            ? QuietColors(background: Color(argb: 0xFF040404), ink: Color(argb: 0xFFE9E1D2).opacity(0.34),
                          faint: Color(argb: 0xFFE9E1D2).opacity(0.20), accent: Color(argb: 0xFFC9A55A).opacity(0.40))
            : QuietColors(background: Color(argb: 0xFF14110E), ink: Color(argb: 0xFFF1E9DA).opacity(0.46),
                          faint: Color(argb: 0xFFF1E9DA).opacity(0.26), accent: Color(argb: 0xFFD4B26A).opacity(0.50))
    }
}

/** The feel of counting: a light tick, or a marked double pulse (CounterHaptics in PrayerCounter.kt). */
enum CounterHaptics {
    static func buzz(_ buzz: Buzz) {
        switch buzz {
        case .none: break
        case .tick: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .mark:
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            generator.impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { generator.impactOccurred(intensity: 0.8) }
        }
    }
}

/**
 * Quiet mode for the prayer rope: a near-black screen with dimmed text, the whole screen one tap target, the screen
 * kept on and the status bar hidden while it is shown, and a small control to leave it (QuietCounter.kt). The pulse
 * on markers can be switched off here. iOS gives apps no way to turn on Do Not Disturb, so this mode is the app's
 * own quiet: Focus stays with the person (IOS_PORT.md 5.12).
 */
struct QuietCounter: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let headline: String
    let detail: String
    let text: String?
    let description: String
    let onTap: () -> Void
    let onBack: () -> Void
    let onExit: () -> Void
    @State private var shown = false

    var body: some View {
        let colors = QuietColors.of(dark: theme.colors.isDark)
        let settings = model.settings
        ZStack {
            colors.background.ignoresSafeArea()
            VStack(spacing: 4) {
                // A count is shown large; a longer headline a size smaller.
                Text(headline)
                    .textRole(headline.count <= 4 ? theme.type.displayLarge : theme.type.headlineLarge)
                    .foregroundStyle(colors.ink)
                    .contentTransition(.numericText())
                Text(detail).textRole(theme.type.labelLarge).foregroundStyle(colors.faint)
                if let text, !text.isEmpty {
                    Text(text).textRole(theme.type.scripture).foregroundStyle(colors.ink).padding(.top, 24)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .opacity(shown ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(description)
            .accessibilityAddTraits([.isButton, .updatesFrequently])
            .accessibilityAction(named: theme.t("counter_tap"), onTap)
            .accessibilityAction(named: theme.t("counter_back"), onBack)
            .accessibilityAction(.default, onTap)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .overlay(alignment: .topTrailing) {
            Button(action: onExit) {
                Text("✕").textRole(theme.type.titleMedium).foregroundStyle(colors.faint)
                    .frame(width: 48, height: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(theme.t("quiet_exit"))
            .padding(8)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                Text(theme.t("quiet_hint")).textRole(theme.type.bodySmall).foregroundStyle(colors.faint)
                Button { settings.quietMarkers.toggle() } label: {
                    Text(theme.t(settings.quietMarkers ? "quiet_markers_on" : "quiet_markers_off"))
                        .textRole(theme.type.labelMedium).foregroundStyle(colors.accent)
                        .padding(.horizontal, 24).frame(minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isToggle)
            }
            .padding(.bottom, 16)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if reduceMotion { shown = true } else { withAnimation(.easeOut(duration: 0.45)) { shown = true } }
        }
    }
}
