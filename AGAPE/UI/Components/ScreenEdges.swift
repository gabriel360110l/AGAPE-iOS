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
    /** The point where it hides `half` of the page, as a share of that reach from its top; from the safe area down it hides all. */
    var knee: CGFloat = 0.5
    var half: Double = 1

    var body: some View {
        let ground = theme.colors.background
        GeometryReader { geo in
            let under = geo.safeAreaInsets.bottom
            let share = reach / max(reach + under, 1)
            let stops: [Gradient.Stop] = [
                .init(color: ground.opacity(0), location: 0), .init(color: ground.opacity(half), location: share * knee),
                .init(color: ground, location: share), .init(color: ground, location: 1),
            ]
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                .frame(height: reach + under)
                // Measured from the foot, also behind a bar that is lower than the veil is high (`footBar`).
                .frame(height: geo.size.height, alignment: .bottom)
                .offset(y: under)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /** The soft glow every page lies on, and nothing that runs on behind the title in its bar. */
    func glowGround() -> some View { modifier(PageGround(kind: .glow)) }

    /** The same for a page on one plain colour: a chapter, its meaning, a prayer. */
    func plainGround() -> some View { modifier(PageGround(kind: .plain)) }

    /**
     * What scrolls up behind the bar at the top fades away there. iOS 27 by itself lays a grey band with a hard edge under
     * a bar that has a title. Its soft edge shows only since iOS 27.2: before that there was nothing behind the bar at all.
     */
    func softTopEdge() -> some View { modifier(SoftTopEdge()) }

    /**
     * Nothing of the system's at the top of this page. It takes the light page for what lies there, and laid a pale haze
     * over the dark photograph on Home, or a solid strip with "Reduce Transparency" on: the white clock was lost in it.
     */
    func noTopEdge() -> some View { modifier(NoTopEdge()) }

    /**
     * For a page with dark cards above the tab bar. iOS 26 turns its glass bar dark as soon as something dark scrolls
     * beneath it, and knows nothing of the veil that lies over that: on Home a long verse of the day left a murky bar on a
     * light page. So there the page ends just above the bar, where the veil already hides all of it. The system's own hard
     * edge keeps the bar light too, but lies as a strip over the foot of every page without tabs. iOS 27 goes by what is
     * really to be seen behind the bar.
     */
    func endsAboveTabBar() -> some View { modifier(EndsAboveTabBar()) }

    /**
     * The page's main buttons, fixed at its foot. What scrolls down to them fades into the page just above them, so no text
     * runs on beside or behind their words, and the page does not stop at an edge either.
     */
    func footBar<Bar: View>(side: CGFloat = 16, shown: Bool = true, @ViewBuilder _ bar: () -> Bar) -> some View {
        let bar = bar()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            if shown {
                bar
                    .padding(.horizontal, side).padding(.vertical, 10)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                    .background {
                        GeometryReader { geo in
                            let fade: CGFloat = 28
                            let reach = geo.size.height + fade
                            BottomVeil(reach: reach, knee: fade / reach)
                        }
                    }
            }
        }
    }
}

private struct SoftTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27.2, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}

private struct NoTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
        }
    }
}

private struct EndsAboveTabBar: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content
        } else if #available(iOS 26.0, *) {
            // Only what reaches the edge of the safe area runs on beneath the bar.
            content.padding(.bottom, 1)
        } else {
            content
        }
    }
}

/** What a page lies on, out to the edges of the screen: the glow, one plain colour, or the dark photograph on Home. */
struct Ground: View {
    enum Kind { case glow, plain, photograph }

    @Environment(\.agape) private var theme
    let kind: Kind

    var body: some View {
        switch kind {
        case .glow: AmbientBackground()
        case .plain: theme.colors.background.ignoresSafeArea()
        case .photograph: Color.black.opacity(0.94).ignoresSafeArea()
        }
    }
}

private struct PageGround: ViewModifier {
    let kind: Ground.Kind

    func body(content: Content) -> some View {
        content
            .background { Ground(kind: kind) }
            // A page may lie on a ground of its own over that of its tab: the one that is seen is also laid over its top.
            .overlayPreferenceValue(VeiledKey.self) { veiled in if !veiled { TopVeil(ground: kind) } }
            .preference(key: VeiledKey.self, value: true)
    }
}

/** Set by a page that already has a veil at its top. */
private struct VeiledKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/**
 * The page's own ground laid over what scrolls up behind the clock and the bar, so it does not run through them or through
 * the page's title (on Android the bar has the page's own colour, and MainShell.kt a veil under the status bar). While the
 * page stands at its top there is nothing to see of it.
 */
struct TopVeil: View {
    var ground = Ground.Kind.glow
    /** Where it begins to clear and where it is gone, from the foot of the bar, or of the clock on a page without a bar. */
    var from: CGFloat = -18
    var to: CGFloat = 0

    /** For a page without a bar, where only the clock is to stay legible. */
    static var clock: TopVeil { TopVeil(from: 0, to: 12) }
    /** The same while the photograph on Home moves past: the verse and its buttons darken behind the white clock. */
    static var photograph: TopVeil { TopVeil(ground: .photograph, from: 0, to: 28) }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let reach = max(top + to, 1)
            let stops: [Gradient.Stop] = [
                .init(color: .black, location: 0), .init(color: .black.opacity(0.96), location: max(top + from, 0) / reach),
                .init(color: .clear, location: 1),
            ]
            Ground(kind: ground)
                .mask(alignment: .top) {
                    LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                        .frame(height: reach)
                        .offset(y: -top)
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
            pane.accessibilityElementsHidden = true
            pane.rootViewController = WhiteClock()
            pane.isHidden = false
            self.pane = pane
        }
    }

    private final class WhiteClock: UIViewController {
        override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    }
}
