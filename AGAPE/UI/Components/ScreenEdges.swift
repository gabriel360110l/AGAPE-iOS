import SwiftUI
import UIKit

/**
 * The page fading out behind the bars at its foot, all the way down to the edge of the screen, so what scrolls there
 * does not show through their labels and does not come up again beneath them (BottomVeil in Bars.kt).
 */
struct BottomVeil: View {
    @Environment(\.agape) private var theme
    /** How far it reaches up into the page, above the safe area. */
    let reach: CGFloat
    /** How much of the page it hides halfway up, and from the safe area down. */
    let half: Double
    let foot: Double

    var body: some View {
        let ground = theme.colors.background
        GeometryReader { geo in
            let under = geo.safeAreaInsets.bottom
            let share = reach / max(reach + under, 1)
            let stops: [Gradient.Stop] = [
                .init(color: ground.opacity(0), location: 0), .init(color: ground.opacity(half), location: share / 2),
                .init(color: ground.opacity(foot), location: share), .init(color: ground.opacity(foot), location: 1),
            ]
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                .frame(height: reach + under)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .offset(y: under)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/**
 * The page's own background laid over what scrolls up behind the clock, so the two do not run through each other (the
 * veil under the status bar in MainShell.kt). While the page stands at its top there is nothing to see of it.
 */
struct ClockVeil: View {
    var body: some View {
        GeometryReader { geo in
            let clock = geo.safeAreaInsets.top
            let fade: CGFloat = 12
            let stops: [Gradient.Stop] = [
                .init(color: .black.opacity(0.94), location: 0), .init(color: .black.opacity(0.94), location: clock / (clock + fade)),
                .init(color: .clear, location: 1),
            ]
            AmbientBackground()
                .mask(alignment: .top) {
                    LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                        .frame(height: clock + fade)
                        .offset(y: -clock)
                }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/**
 * White digits for the clock while a dark picture stands behind it. SwiftUI has no say over their colour, and since iOS
 * 26 a toolbar's colour scheme no longer reaches them. The topmost window decides: so as long as the clock is to be
 * white, an empty one lies over the app that asks for just that and lets every touch through.
 */
struct LightClock: UIViewRepresentable {
    let on: Bool

    func makeUIView(context: Context) -> Holder { Holder() }
    func updateUIView(_ view: Holder, context: Context) { view.on = on }
    static func dismantleUIView(_ view: Holder, coordinator: ()) { view.on = false }

    final class Holder: UIView {
        var on = false { didSet { if on != oldValue { update() } } }
        private var pane: UIWindow?

        /** A page that is not on the screen has no window, and then no say over the clock either. */
        override func didMoveToWindow() {
            super.didMoveToWindow()
            update()
        }

        private func update() {
            guard on, let scene = window?.windowScene else {
                pane?.isHidden = true
                pane = nil
                return
            }
            guard pane == nil else { return }
            let pane = UIWindow(windowScene: scene)
            pane.windowLevel = UIWindow.Level.normal + 1
            pane.isUserInteractionEnabled = false
            pane.rootViewController = WhiteClock()
            pane.isHidden = false
            self.pane = pane
        }
    }

    private final class WhiteClock: UIViewController {
        override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    }
}
