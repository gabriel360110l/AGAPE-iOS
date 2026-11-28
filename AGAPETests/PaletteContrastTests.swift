import SwiftUI
import XCTest
@testable import AGAPE

/** PaletteContrastTest.kt: WCAG AA for every style, light and dark, and dark on real black. */
final class PaletteContrastTests: XCTestCase {
    private func luminance(_ color: Color) -> Double {
        let r = color.resolve(in: EnvironmentValues())
        return 0.2126 * Double(r.linearRed) + 0.7152 * Double(r.linearGreen) + 0.0722 * Double(r.linearBlue)
    }

    private func ratio(_ a: Color, _ b: Color) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private var palettes: [(String, AgapeColors)] {
        VisualStyle.allCases.flatMap { s in
            [("\(s) light", Palettes.of(s, dark: false)),
             ("\(s) dark", Palettes.of(s, dark: true)),
             ("\(s) dark, real black", Palettes.of(s, dark: true).trueBlack())]
        }
    }

    func testEveryStyleMeetsAA() {
        var failures: [String] = []
        func check(_ name: String, _ role: String, _ fg: Color, _ bg: Color, _ minimum: Double) {
            let r = ratio(fg, bg)
            if r < minimum { failures.append("\(name): \(role) \(String(format: "%.2f", r)) < \(minimum)") }
        }
        for (name, p) in palettes {
            let grounds = [("background", p.background), ("surface", p.surface), ("surfaceRaised", p.surfaceRaised), ("surfaceSunken", p.surfaceSunken)]
            for (g, bg) in grounds {
                check(name, "ink/\(g)", p.ink, bg, 4.5)
                check(name, "inkMuted/\(g)", p.inkMuted, bg, 4.5)
                check(name, "inkFaint/\(g)", p.inkFaint, bg, 4.5)
                check(name, "accentText/\(g)", p.accentText, bg, 4.5)
                check(name, "primary/\(g)", p.primary, bg, 4.5)
                check(name, "accent/\(g)", p.accent, bg, 3.0)
            }
            check(name, "danger/background", p.danger, p.background, 4.5)
            check(name, "danger/surface", p.danger, p.surface, 4.5)
            check(name, "onPrimary/primary", p.onPrimary, p.primary, 4.5)
            check(name, "onAccent/accent", p.onAccent, p.accent, 3.0)
        }
        XCTAssert(failures.isEmpty, failures.joined(separator: "\n"))
    }

    func testRealBlackIsBlackOnlyInDark() {
        for s in VisualStyle.allCases {
            XCTAssertEqual(luminance(Palettes.of(s, dark: true).trueBlack().background), 0, accuracy: 0.0001)
            XCTAssertEqual(Palettes.of(s, dark: false).trueBlack(), Palettes.of(s, dark: false))
        }
    }
}
