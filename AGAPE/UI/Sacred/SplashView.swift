import SwiftUI
import UIKit

/**
 * The timing of the logo at the start of the app (splash_logo.xml and MainActivity.kt): the mark settles, the letters of
 * AGAPE follow one by one, and after half a second it all fades into the app, as soon as the first screen is whole.
 * Pure, so it is unit-tested. Times in ms.
 */
enum SplashTimeline {
    /** How long the logo plays; the app never opens before that. */
    static let playMs = 520.0
    static let fadeMs = 180.0
    /** The longest the logo waits for the first screen; then the app opens and fills in. */
    static let maxMs = 900.0
    /** How long the rest of the content waits once the app is on screen, so its first frames run undisturbed. */
    static let restDelayMs = 500

    /** The size the mark has on the launch screen, from which it settles. */
    static let smallMark = 0.88
    static let markMs = 320.0
    /** How far to the left a letter starts, how long it slides and how long it takes to show. */
    static let slide = 14.0
    static let slideMs = 240.0
    static let showMs = 200.0

    static func letterStart(_ i: Int) -> Double { 80 + 45 * Double(i) }

    /** Whether the logo may give way to the first screen. */
    static func mayLeave(_ ms: Double, ready: Bool) -> Bool { ms >= maxMs || (ready && ms >= playMs) }
}

/**
 * The first thing seen on opening the app: the AGAPE mark on parchment with the name under it. It starts exactly as the
 * launch screen (LaunchScreen.storyboard) stands, so the logo is there from the moment the icon is tapped, and it fades
 * into the app when `leaving`.
 */
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let leaving: Bool

    var body: some View {
        ZStack {
            ParchmentArt.base
            SplashLogo(still: still).frame(width: SplashLogoView.side, height: SplashLogoView.side)
        }
        .ignoresSafeArea()
        .opacity(leaving ? 0 : 1)
        .animation(.easeInOut(duration: SplashTimeline.fadeMs / 1000), value: leaving)
        .allowsHitTesting(!leaving)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AGAPE")
    }
}

private struct SplashLogo: UIViewRepresentable {
    let still: Bool
    func makeUIView(context: Context) -> SplashLogoView { SplashLogoView(still: still) }
    func updateUIView(_ view: SplashLogoView, context: Context) {}
}

/** The logo as layers with their own animations: the system plays them, so they stay smooth while Home is built beneath. */
private final class SplashLogoView: UIView {
    static let side: CGFloat = 288

    private typealias T = SplashTimeline
    private let still: Bool
    private let mark = CALayer()
    private let letters: [CAShapeLayer] = SplashLogoView.paths.map { d in
        let letter = CAShapeLayer()
        letter.path = SVGPath.parse(d).cgPath
        letter.fillColor = UIColor(red: 0x33 / 255, green: 0x29 / 255, blue: 0x1F / 255, alpha: 1).cgColor
        return letter
    }

    init(still: Bool) {
        self.still = still
        super.init(frame: CGRect(x: 0, y: 0, width: Self.side, height: Self.side))
        isUserInteractionEnabled = false
        // The middle of the mark is 17 points above the middle of the logo, as on the launch screen.
        mark.frame = CGRect(x: 80, y: 63, width: 128, height: 128)
        mark.contents = UIImage(named: "SplashMark")?.cgImage
        mark.contentsGravity = .resizeAspect
        // With Reduce Motion the mark stays as it stands on the launch screen, and the letters only come up.
        if still { mark.setAffineTransform(CGAffineTransform(scaleX: T.smallMark, y: T.smallMark)) }
        layer.addSublayer(mark)
        letters.forEach(layer.addSublayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        letters.forEach { $0.contentsScale = window.traitCollection.displayScale }
        play()
    }

    private func play() {
        if let held = LaunchArguments.holdSplashMs {
            layer.speed = 0
            layer.timeOffset = held / 1000
        }
        if !still { animate(mark, "transform.scale", from: T.smallMark, to: 1, start: 0, lasting: T.markMs) }
        for (i, letter) in letters.enumerated() {
            animate(letter, "opacity", from: 0, to: 1, start: T.letterStart(i), lasting: T.showMs)
            if !still { animate(letter, "transform.translation.x", from: -T.slide, to: 0, start: T.letterStart(i), lasting: T.slideMs) }
        }
    }

    /** Every animation lasts as long as the whole logo and moves only in its own stretch, so all start together. */
    private func animate(_ target: CALayer, _ key: String, from: Double, to: Double, start: Double, lasting: Double) {
        let animation = CAKeyframeAnimation(keyPath: key)
        animation.values = [from, from, to, to]
        animation.keyTimes = [0, start / T.playMs, (start + lasting) / T.playMs, 1].map { NSNumber(value: $0) }
        let linear = CAMediaTimingFunction(name: .linear)
        // Material's "fast out, slow in".
        animation.timingFunctions = [linear, CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1), linear]
        animation.duration = T.playMs / 1000
        if LaunchArguments.holdSplashMs != nil {
            // Zero would mean "from now"; a held logo counts from its own beginning.
            animation.beginTime = 1e-9
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
        }
        target.add(animation, forKey: key)
    }

    /** A G A P E in Cinzel, in the 288-point square of the logo. */
    private static let paths = [
        "M104.96 195.2 111.92 210.87H108.67L103.92 198.73ZM100.23 209.39Q100.06 209.83 100.17 210.14Q100.28 210.45 100.54 210.62Q100.8 210.78 101.07 210.78H101.26V211H96.65V210.78Q96.65 210.78 96.74 210.78Q96.84 210.78 96.84 210.78Q97.35 210.78 97.89 210.46Q98.43 210.14 98.78 209.39ZM104.96 195.2 105.08 197.51 99.6 210.93H98.09L103.77 197.88Q103.81 197.8 103.96 197.46Q104.11 197.12 104.29 196.68Q104.48 196.24 104.61 195.83Q104.75 195.42 104.76 195.2ZM107.54 205.5V206.34H100.92V205.5ZM108.08 209.39H111.26Q111.6 210.14 112.15 210.46Q112.69 210.78 113.19 210.78Q113.19 210.78 113.28 210.78Q113.37 210.78 113.37 210.78V211H107.05V210.78H107.25Q107.67 210.78 108.01 210.42Q108.34 210.05 108.08 209.39Z",
        "M133.33 204.84V208.47Q132.81 209.13 131.83 209.79Q130.85 210.45 129.46 210.88Q128.08 211.31 126.33 211.31Q123.9 211.29 122.06 210.31Q120.22 209.33 119.19 207.53Q118.16 205.73 118.16 203.28Q118.16 200.85 119.18 199.05Q120.2 197.26 122.06 196.28Q123.92 195.29 126.42 195.29Q127.63 195.29 128.72 195.47Q129.81 195.64 130.72 195.94Q131.62 196.23 132.26 196.59L132.43 200.14H132.23Q131.85 198.71 131.07 197.83Q130.29 196.96 129.21 196.54Q128.13 196.13 126.87 196.13Q125.06 196.13 123.76 197.02Q122.47 197.91 121.79 199.53Q121.1 201.14 121.1 203.37Q121.1 205.52 121.76 207.11Q122.41 208.71 123.63 209.58Q124.84 210.46 126.53 210.47Q127.4 210.47 128.2 210.23Q129 209.98 129.64 209.51Q130.29 209.04 130.65 208.38L130.67 204.84Q130.67 203.85 129.55 203.85H129.2V203.63H134.76V203.85H134.43Q133.28 203.85 133.33 204.84Z",
        "M147.22 195.2 154.18 210.87H150.92L146.18 198.73ZM142.49 209.39Q142.32 209.83 142.43 210.14Q142.54 210.45 142.8 210.62Q143.06 210.78 143.32 210.78H143.52V211H138.9V210.78Q138.9 210.78 139 210.78Q139.1 210.78 139.1 210.78Q139.61 210.78 140.15 210.46Q140.69 210.14 141.04 209.39ZM147.22 195.2 147.34 197.51 141.86 210.93H140.35L146.03 197.88Q146.07 197.8 146.22 197.46Q146.37 197.12 146.55 196.68Q146.73 196.24 146.87 195.83Q147.01 195.42 147.02 195.2ZM149.79 205.5V206.34H143.18V205.5ZM150.34 209.39H153.51Q153.86 210.14 154.4 210.46Q154.94 210.78 155.45 210.78Q155.45 210.78 155.54 210.78Q155.63 210.78 155.63 210.78V211H149.31V210.78H149.5Q149.93 210.78 150.26 210.42Q150.6 210.05 150.34 209.39Z",
        "M164.5 195.6H167.23Q168.96 195.6 170.09 196.14Q171.21 196.67 171.79 197.63Q172.36 198.58 172.38 199.83Q172.41 200.92 172 201.8Q171.59 202.68 170.88 203.27Q170.17 203.87 169.28 204.14Q168.38 204.42 167.41 204.3Q166.44 204.19 165.54 203.63V203.41Q165.54 203.41 165.84 203.43Q166.15 203.45 166.63 203.38Q167.11 203.3 167.65 203.07Q168.18 202.84 168.65 202.33Q169.11 201.81 169.36 200.95Q169.43 200.67 169.47 200.31Q169.51 199.95 169.49 199.63Q169.46 198.18 168.71 197.31Q167.96 196.44 166.61 196.44H164.72Q164.72 196.44 164.67 196.23Q164.61 196.02 164.56 195.81Q164.5 195.6 164.5 195.6ZM164.79 195.6V211H162.11V195.6ZM162.18 209.39V211H160.42V210.78Q160.44 210.78 160.57 210.78Q160.7 210.78 160.7 210.78Q161.28 210.78 161.68 210.37Q162.09 209.97 162.11 209.39ZM162.18 197.21H162.11Q162.11 196.63 161.69 196.23Q161.28 195.82 160.7 195.82Q160.7 195.82 160.58 195.82Q160.46 195.82 160.44 195.82L160.42 195.6H162.18ZM164.72 209.39H164.79Q164.81 209.97 165.22 210.37Q165.63 210.78 166.2 210.78Q166.21 210.78 166.34 210.78Q166.47 210.78 166.48 210.78V211H164.72Z",
        "M182.8 195.6V211H180.13V195.6ZM188.66 210.14 189.01 211H182.74V210.14ZM187.8 202.99V203.83H182.74V202.99ZM188.83 195.6V196.46H182.74V195.6ZM190.18 206.81 189.08 211H184.98L185.77 210.14Q186.89 210.14 187.7 209.73Q188.51 209.32 189.06 208.57Q189.61 207.82 189.96 206.81ZM187.8 203.79V205.68H187.58V205.44Q187.58 204.76 187.12 204.3Q186.67 203.84 185.99 203.83V203.79ZM187.8 201.14V203.03H185.99V202.99Q186.67 202.97 187.13 202.5Q187.59 202.04 187.58 201.36V201.14ZM188.83 196.39V198.69H188.61V198.38Q188.61 197.53 188.09 197Q187.56 196.46 186.69 196.44V196.39ZM188.83 195.2V195.84L186.15 195.6Q186.63 195.6 187.17 195.53Q187.71 195.47 188.17 195.38Q188.64 195.29 188.83 195.2ZM180.19 209.39V211H178.43V210.78Q178.43 210.78 178.58 210.78Q178.72 210.78 178.72 210.78Q179.29 210.78 179.7 210.37Q180.11 209.97 180.13 209.39ZM180.19 197.21H180.13Q180.12 196.63 179.7 196.23Q179.29 195.82 178.72 195.82Q178.72 195.82 178.58 195.82Q178.45 195.82 178.45 195.82L178.43 195.6H180.19Z",
    ]
}
