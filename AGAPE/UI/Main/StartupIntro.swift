import SwiftUI

/** Material's FastOutSlowIn, the curve of every step of the Android intro. */
private func fastOutSlowIn(_ milliseconds: Double) -> Animation {
    .timingCurve(0.4, 0, 0.2, 1, duration: milliseconds / 1000)
}

/**
 * The opening: the church's cross fades in, A G A P E rises letter by letter, then the tradition and "God is love".
 * Shown at launch and again whenever the tradition changes; a tap skips it (AgapeStartupIntroOverlay in AgapeRoot.kt).
 */
struct StartupIntro: View {
    @Environment(\.agape) private var theme
    let tradition: Tradition?
    let onFinished: () -> Void

    private static let letters = ["A", "G", "A", "P", "E"]
    /** 0 nothing yet, 1 the cross, 2…6 the letters, 7 the subtitle. */
    @State private var step = 0

    var body: some View {
        let c = theme.colors
        ZStack {
            c.background
            RadialGradient(colors: [c.accent.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: 420)
            VStack(spacing: 0) {
                Text(tradition?.cross ?? "☩")
                    .font(.system(size: 32))
                    .foregroundStyle(c.accent)
                    .opacity(step >= 1 ? 1 : 0)
                    .animation(fastOutSlowIn(320), value: step >= 1)
                    .scaleEffect(step >= 1 ? 1 : 0.82)
                    .animation(fastOutSlowIn(360), value: step >= 1)

                HStack(spacing: 12) {
                    ForEach(Self.letters.indices, id: \.self) { i in
                        let revealed = step >= i + 2
                        Text(Self.letters[i])
                            .font(theme.type.display.font(size: 38, weight: 600))
                            .kerning(2)
                            .foregroundStyle(c.ink)
                            .opacity(revealed ? 1 : 0)
                            .animation(fastOutSlowIn(280), value: revealed)
                            .offset(y: revealed ? 0 : 18)
                            .animation(fastOutSlowIn(300), value: revealed)
                    }
                }
                .padding(.top, 14)

                Rectangle().fill(c.accent).frame(width: 48, height: 1)
                    .opacity(step >= 7 ? 0.6 : 0)
                    .padding(.top, 14)
                Text(subtitle)
                    .font(theme.type.labelSmall.family.font(size: theme.type.labelSmall.size, weight: 500))
                    .kerning(2.2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(c.inkMuted)
                    .opacity(step >= 7 ? 1 : 0)
                    .padding(.top, 10)
            }
            .animation(fastOutSlowIn(320), value: step >= 7)
            .padding(32)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("AGAPE · \(subtitle)")
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onFinished)
        .task {
            func wait(_ ms: Int) async -> Bool {
                try? await Task.sleep(for: .milliseconds(ms))
                return !Task.isCancelled
            }
            guard await wait(80) else { return }
            step = 1
            for i in Self.letters.indices {
                guard await wait(115) else { return }
                step = i + 2
            }
            guard await wait(120) else { return }
            step = 7
            guard await wait(520) else { return }
            onFinished()
        }
    }

    private var subtitle: String {
        let dutch = theme.language == .dutch
        return switch tradition {
        case .easternOrthodox: dutch ? "OOSTERS-ORTHODOX · GOD IS LIEFDE" : "EASTERN ORTHODOX · GOD IS LOVE"
        case .orientalOrthodox: dutch ? "ORIËNTAALS-ORTHODOX · GOD IS LIEFDE" : "ORIENTAL ORTHODOX · GOD IS LOVE"
        case .catholic: dutch ? "ROOMS-KATHOLIEK · GOD IS LIEFDE" : "ROMAN CATHOLIC · GOD IS LOVE"
        case nil: dutch ? "GOD IS LIEFDE · 1 JOHANNES 4:16" : "GOD IS LOVE · 1 JOHN 4:16"
        }
    }
}
