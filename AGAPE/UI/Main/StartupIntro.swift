import SwiftUI

/** The fixed colours of the opening, the same in every style and mode (Fixed in Tokens.kt). */
private enum IntroColor {
    static let paleGold = Color(red: 0xF3 / 255, green: 0xD9 / 255, blue: 0x8B / 255)
    static let gold = Color(red: 0xD4 / 255, green: 0xAF / 255, blue: 0x37 / 255)
    static let deepGold = Color(red: 0xA6 / 255, green: 0x7C / 255, blue: 0x2E / 255)
}

/** Material's FastOutSlowIn. */
private func fastOutSlowIn(_ milliseconds: Double) -> Animation {
    .timingCurve(0.4, 0, 0.2, 1, duration: milliseconds / 1000)
}

/**
 * The single opening screen at launch, continuing from the black launch screen: the AGAPE logo in a soft golden
 * glow, "AGAPE" and "God is love" (~1 s, AgapeIntro in Intro.kt). A tap skips it; with Reduce Motion it shows still
 * for a moment.
 */
struct StartupIntro: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onFinished: () -> Void

    @State private var glow: Double = 0.35
    @State private var text: Double = 0
    @State private var finished = false

    var body: some View {
        let subtitle = L("intro_subtitle", theme.language)
        GeometryReader { geo in
            let middle = geo.size.height * 0.44
            let reach = min(geo.size.width, geo.size.height) * 0.56
            let logo: CGFloat = 152
            ZStack(alignment: .top) {
                Color.black
                RadialGradient(
                    stops: [
                        .init(color: IntroColor.gold.opacity(0.24 * glow), location: 0),
                        .init(color: IntroColor.deepGold.opacity(0.08 * glow), location: 0.5),
                        .init(color: .clear, location: 1),
                    ],
                    center: UnitPoint(x: 0.5, y: 0.44),
                    startRadius: 0,
                    endRadius: reach
                )
                Image("AgapeLogo")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: logo, height: logo)
                    .offset(y: middle - logo / 2)
                VStack(spacing: 8) {
                    Text("AGAPE")
                        .font(AgapeFont.cinzel.font(size: 36, weight: 600))
                        .kerning(36 * 0.22)
                        .foregroundStyle(LinearGradient(
                            colors: [IntroColor.paleGold, IntroColor.gold, IntroColor.deepGold],
                            startPoint: .top, endPoint: .bottom
                        ))
                    Text(subtitle)
                        .font(AgapeFont.cinzel.font(size: 16, weight: 400))
                        .kerning(16 * 0.14)
                        .foregroundStyle(IntroColor.paleGold.opacity(0.92))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .opacity(text)
                .offset(y: middle + logo / 2 + 24 + (1 - text) * 8)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AGAPE · \(subtitle)")
        .accessibilityAddTraits(.isButton)
        .task {
            if reduceMotion {
                glow = 1
                text = 1
                try? await Task.sleep(for: .milliseconds(700))
            } else {
                withAnimation(fastOutSlowIn(350)) {
                    glow = 1
                    text = 1
                }
                try? await Task.sleep(for: .milliseconds(750))
            }
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinished()
    }
}
